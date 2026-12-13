import AppKit
import Observation

struct ProcessUsage: Identifiable {
    let id: pid_t
    let name: String
    let icon: NSImage
    let cpu: Double
}

struct MemoryUsage {
    var app: UInt64 = 0, wired: UInt64 = 0, compressed: UInt64 = 0, swap: UInt64 = 0
    var total = ProcessInfo.processInfo.physicalMemory
    var pressure: Int32 = 1 // kern.memorystatus_vm_pressure_level: 1 normal, 2 warning, 4 critical
    var used: UInt64 { app + wired + compressed }
}

/// Reads the system only between start() and stop(), i.e. while the panel is up, like Activity Monitor's window.
@Observable final class SystemMonitor {
    private(set) var user: Double?
    private(set) var system: Double?
    private(set) var load: [Double] = []
    private(set) var memory = MemoryUsage()
    private(set) var processes: [ProcessUsage] = []

    private struct Ticks { var user: UInt32, system: UInt32, idle: UInt32 }
    private static let host = mach_host_self()

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var ticks: Ticks?
    @ObservationIgnored private var identities: [pid_t: (String, NSImage)] = [:]

    // Everything but the CPU split is there at once; that needs a second tick count, a second later.
    func start() {
        ticks = Self.readTicks()
        refresh()
        timer = .scheduledTimer(withTimeInterval: 1, repeats: true) { [unowned self] _ in refresh() }
        timer?.tolerance = 0.1
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        ticks = nil
        user = nil
        system = nil
        processes = []
        identities = [:]
    }

    private func refresh() {
        var averages = [Double](repeating: 0, count: 3)
        getloadavg(&averages, 3)
        load = averages
        memory = Self.readMemory()
        if let old = ticks, let new = Self.readTicks() {
            let userTicks = Double(new.user &- old.user), systemTicks = Double(new.system &- old.system)
            let total = userTicks + systemTicks + Double(new.idle &- old.idle)
            if total > 0 { (user, system) = (userTicks / total * 100, systemTicks / total * 100) }
            ticks = new
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let rows = Self.topProcesses()
            DispatchQueue.main.async {
                guard self.timer != nil else { return }
                self.processes = rows.map { row in
                    let (name, icon) = self.identity(row)
                    return ProcessUsage(id: row.pid, name: name, icon: icon, cpu: row.cpu)
                }
            }
        }
    }

    private struct Row { let pid: pid_t, cpu: Double, command: String }

    /// The setuid `ps` sees root processes an app cannot, and its %CPU is the scheduler's recent average,
    /// so one run gives a reading at once (kernel_task, pid 0, is not among them). It costs about 18 ms of CPU;
    /// asking it for full paths (`comm`) nearly doubles that, so it gives short names and the top five get looked up.
    private static func topProcesses() -> [Row] {
        let ps = Process()
        ps.executableURL = URL(fileURLWithPath: "/bin/ps")
        ps.arguments = ["-A", "-r", "-o", "pid=,%cpu=,ucomm="]
        let pipe = Pipe()
        ps.standardOutput = pipe
        ps.standardError = FileHandle.nullDevice
        guard (try? ps.run()) != nil else { return [] }
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        ps.waitUntilExit()
        var rows: [Row] = []
        for line in output.split(separator: "\n") where rows.count < 5 {
            let fields = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            if fields.count == 3, let pid = pid_t(fields[0]), let cpu = Double(fields[1]), pid != ps.processIdentifier {
                rows.append(Row(pid: pid, cpu: cpu, command: fields[2].trimmingCharacters(in: .whitespaces)))
            }
        }
        return rows
    }

    private func identity(_ row: Row) -> (String, NSImage) {
        if let known = identities[row.pid] { return known }
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let path = proc_pidpath(row.pid, &buffer, UInt32(buffer.count)) > 0 ? String(cString: buffer) : nil
        // Root processes have no readable path; asking NSRunningApplication about them logs a task-port error.
        let app = path == nil ? nil : NSRunningApplication(processIdentifier: row.pid)
        let name = app?.localizedName ?? path.map { ($0 as NSString).lastPathComponent } ?? row.command
        let bundle = path.flatMap { path in path.range(of: ".app/").map { String(path[..<$0.lowerBound]) + ".app" } }
        let icon = app?.icon ?? bundle.map { NSWorkspace.shared.icon(forFile: $0) } ?? NSWorkspace.shared.icon(for: .unixExecutable)
        identities[row.pid] = (name, icon)
        return (name, icon)
    }

    private static func readTicks() -> Ticks? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return nil }
        let t = info.cpu_ticks // user, system, idle, nice; nice counts as user, as in Activity Monitor
        return Ticks(user: t.0 &+ t.3, system: t.1, idle: t.2)
    }

    private static func readMemory() -> MemoryUsage {
        var usage = MemoryUsage()
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(host, HOST_VM_INFO64, $0, &count) }
        }
        if result == KERN_SUCCESS {
            let page = UInt64(vm_kernel_page_size)
            usage.app = UInt64(stats.internal_page_count - stats.purgeable_count) * page
            usage.wired = UInt64(stats.wire_count) * page
            usage.compressed = UInt64(stats.compressor_page_count) * page
        }
        var swap = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        if sysctlbyname("vm.swapusage", &swap, &size, nil, 0) == 0 { usage.swap = swap.xsu_used }
        size = MemoryLayout<Int32>.size
        sysctlbyname("kern.memorystatus_vm_pressure_level", &usage.pressure, &size, nil, 0)
        return usage
    }
}
