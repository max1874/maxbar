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

/// Reads the system only between start() and stop(), i.e. while the menu is open, like Activity Monitor's window.
/// Per-process CPU of root processes (kernel_task, WindowServer) needs privileges an app lacks; the setuid `top` has them.
@Observable final class SystemMonitor {
    private(set) var user: Double?
    private(set) var system: Double?
    private(set) var load: [Double] = []
    private(set) var memory = MemoryUsage()
    private(set) var processes: [ProcessUsage] = []

    @ObservationIgnored private var top: Process?
    @ObservationIgnored private var identities: [pid_t: (String, NSImage)] = [:]

    func start() {
        refreshInstant()
        let top = Process()
        top.executableURL = URL(fileURLWithPath: "/usr/bin/top")
        top.arguments = ["-l", "0", "-s", "1", "-n", "6", "-o", "cpu", "-F", "-R", "-stats", "pid,cpu,command"]
        let pipe = Pipe()
        top.standardOutput = pipe
        top.standardError = FileHandle.nullDevice
        guard (try? top.run()) != nil else { return }
        let parser = TopParser(skip: top.processIdentifier) // known only after run(); 0 before it, which is kernel_task
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            guard let sample = parser.feed(handle.availableData) else { return }
            DispatchQueue.main.async { self?.apply(sample) }
        }
        self.top = top
    }

    func stop() {
        (top?.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
        top?.terminate()
        top = nil
        user = nil
        system = nil
        processes = []
        identities = [:]
    }

    private func apply(_ sample: TopParser.Sample) {
        guard top != nil else { return }
        user = sample.user
        system = sample.system
        processes = sample.rows.map { row in
            let (name, icon) = identity(row.pid, fallback: row.command)
            return ProcessUsage(id: row.pid, name: name, icon: icon, cpu: row.cpu)
        }
        refreshInstant()
    }

    private func refreshInstant() {
        var averages = [Double](repeating: 0, count: 3)
        getloadavg(&averages, 3)
        load = averages
        memory = Self.readMemory()
    }

    private func identity(_ pid: pid_t, fallback: String) -> (String, NSImage) {
        if let known = identities[pid] { return known }
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let path = proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 ? String(cString: buffer) : nil
        // Root processes have no readable path; asking NSRunningApplication about them logs a task-port error.
        let app = path == nil ? nil : NSRunningApplication(processIdentifier: pid)
        let name = app?.localizedName ?? path.map { ($0 as NSString).lastPathComponent } ?? fallback
        let bundle = path.flatMap { path in path.range(of: ".app/").map { String(path[..<$0.lowerBound]) + ".app" } }
        let icon = app?.icon ?? bundle.map { NSWorkspace.shared.icon(forFile: $0) } ?? NSWorkspace.shared.icon(for: .unixExecutable)
        identities[pid] = (name, icon)
        return (name, icon)
    }

    private static func readMemory() -> MemoryUsage {
        var usage = MemoryUsage()
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count) }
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

/// Turns `top -l 0 -stats pid,cpu,command` output into one sample per second, dropping the first:
/// its percentages have no earlier sample to compare against.
private final class TopParser {
    struct Row { let pid: pid_t, cpu: Double, command: String }
    struct Sample { var user = 0.0, system = 0.0, rows: [Row] = [] }

    private let skip: pid_t
    private var pending = ""
    private var sample = Sample()
    private var inRows = false
    private var seen = 0

    init(skip: pid_t) { self.skip = skip }

    func feed(_ data: Data) -> Sample? {
        pending += String(decoding: data, as: UTF8.self)
        var completed: Sample?
        while let newline = pending.firstIndex(of: "\n") {
            let line = pending[..<newline].trimmingCharacters(in: .whitespaces)
            pending.removeSubrange(...newline)
            if line.hasPrefix("CPU usage:") {
                let numbers = line.split(whereSeparator: { !"0123456789.".contains($0) }).compactMap { Double($0) }
                if numbers.count >= 2 { sample = Sample(user: numbers[0], system: numbers[1]) }
            } else if line.hasPrefix("PID") {
                inRows = true
            } else if inRows {
                let fields = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
                if fields.count == 3, let pid = pid_t(fields[0]), let cpu = Double(fields[1]), pid != skip {
                    sample.rows.append(Row(pid: pid, cpu: cpu, command: String(fields[2])))
                }
                if line.isEmpty || sample.rows.count == 5 || line.hasPrefix("Processes:") {
                    inRows = false
                    seen += 1
                    if seen > 1 { completed = sample }
                }
            }
        }
        return completed
    }
}
