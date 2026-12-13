import SwiftUI

/// The live readings at the top of the menu, laid out after iStat Menus and Stats:
/// cards, a ring per resource, color-keyed legends, values right-aligned with smaller units.
struct Panel: View {
    let monitor: SystemMonitor

    var body: some View {
        VStack(spacing: 6) {
            cpu
            memory
            processes
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(width: 300)
    }

    private var cpu: some View {
        Card {
            HStack(spacing: 14) {
                Ring(segments: [(monitor.user ?? 0, .blue), (monitor.system ?? 0, .red)],
                     value: monitor.user.map { percent($0 + (monitor.system ?? 0)) } ?? "–", label: "CPU")
                VStack(spacing: 3) {
                    Legend("User", color: .blue) { Text(verbatim: monitor.user.map(percent) ?? "–") }
                    Legend("System", color: .red) { Text(verbatim: monitor.system.map(percent) ?? "–") }
                    Legend("Load") { Text(verbatim: monitor.load.map { String(format: "%.2f", $0) }.joined(separator: "  ")) }
                }
            }
        }
    }

    private var memory: some View {
        let m = monitor.memory
        let share = { (bytes: UInt64) in Double(bytes) / Double(m.total) * 100 }
        return Card {
            HStack(spacing: 14) {
                Ring(segments: [(share(m.app), .blue), (share(m.wired), .orange), (share(m.compressed), .pink)],
                     value: percent(share(m.used)), label: "Memory")
                VStack(spacing: 3) {
                    Legend("App", color: .blue) { bytes(m.app) }
                    Legend("Wired", color: .orange) { bytes(m.wired) }
                    Legend("Compressed", color: .pink) { bytes(m.compressed) }
                    Legend("Swap") { bytes(m.swap) }
                    Legend("Pressure") {
                        switch m.pressure {
                        case 4: Text("Critical").foregroundStyle(.red)
                        case 2: Text("Warning").foregroundStyle(.yellow)
                        default: Text("Normal").foregroundStyle(.green)
                        }
                    }
                }
            }
        }
    }

    private var processes: some View {
        Card {
            VStack(spacing: 4) {
                HStack {
                    Text("Processes")
                    Spacer()
                    Text(verbatim: "CPU")
                }
                .font(.system(size: 10, weight: .semibold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
                ForEach(0..<5, id: \.self) { index in
                    let process = monitor.processes.indices.contains(index) ? monitor.processes[index] : nil
                    HStack(spacing: 6) {
                        Image(nsImage: process?.icon ?? NSImage()).resizable().frame(width: 16, height: 16)
                        Text(verbatim: process?.name ?? "").lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 8)
                        Text(verbatim: process.map { String(format: "%.1f%%", $0.cpu) } ?? "")
                    }
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .frame(height: 18)
                }
            }
        }
    }

    private func percent(_ value: Double) -> String { "\(Int(value.rounded()))%" }

    /// Binary units, as Activity Monitor shows them; the unit is set smaller than the number.
    private func bytes(_ value: UInt64) -> Text {
        let gb = Double(value) / 1_073_741_824
        let (number, unit) = gb >= 1 ? (String(format: "%.1f", gb), "GB") : (String(format: "%.0f", gb * 1024), "MB")
        return Text(verbatim: number) + Text(verbatim: " " + unit).font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
    }
}

private struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct Ring: View {
    let segments: [(Double, Color)] // percentages of the whole ring
    let value: String
    let label: LocalizedStringKey

    var body: some View {
        ZStack {
            Circle().stroke(.primary.opacity(0.12), lineWidth: 6)
            ForEach(segments.indices, id: \.self) { index in
                let start = segments[..<index].reduce(0) { $0 + $1.0 } / 100
                Circle()
                    .trim(from: min(start, 1), to: min(start + segments[index].0 / 100, 1))
                    .stroke(segments[index].1, style: StrokeStyle(lineWidth: 6))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                Text(verbatim: value).font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(label).font(.system(size: 8, weight: .semibold)).textCase(.uppercase).foregroundStyle(.secondary)
            }
        }
        .frame(width: 66, height: 66)
        .animation(.easeOut(duration: 0.3), value: value)
    }
}

private struct Legend<Value: View>: View {
    let title: LocalizedStringKey
    let color: Color?
    @ViewBuilder let value: Value

    init(_ title: LocalizedStringKey, color: Color? = nil, @ViewBuilder value: () -> Value) {
        self.title = title
        self.color = color
        self.value = value()
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color ?? .clear).frame(width: 7, height: 7)
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 6)
            value
        }
        .font(.system(size: 11))
        .monospacedDigit()
    }
}
