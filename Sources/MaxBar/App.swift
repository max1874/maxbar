import AppKit
import Carbon.HIToolbox
import IOKit.pwr_mgt
import Observation
import ServiceManagement
import SwiftUI

/// Everything MaxBar does. Nothing runs while the panel is hidden, except the idle timer of
/// Display Off After 10s while that is on.
@Observable final class MaxBar {
    private static let quickOffKey = "quickDisplayOff"
    private static let quickOffDelay: TimeInterval = 10

    let monitor = SystemMonitor()
    private(set) var quickOff = false
    private(set) var openAtLogin = false
    private var assertion: IOPMAssertionID?
    var keepAwake: Bool { assertion != nil }

    @ObservationIgnored private var idleTimer: Timer?
    @ObservationIgnored private var displayOffSent = false
    @ObservationIgnored private var hotKey: EventHotKeyRef?
    @ObservationIgnored private lazy var panel = FloatingPanel(content: Panel(app: self)) { [unowned self] in monitor.stop() }

    init() {
        if UserDefaults.standard.bool(forKey: Self.quickOffKey) { setQuickOff(true) }
        registerHotKey()
    }

    func toggle() {
        panel.isVisible ? panel.hide() : show()
    }

    func show() {
        openAtLogin = SMAppService.mainApp.status == .enabled // can also change in System Settings
        monitor.start()
        panel.present()
    }

    // Prevents idle system sleep only: the display still turns off on schedule.
    func setKeepAwake(_ on: Bool) {
        if let id = assertion, !on {
            IOPMAssertionRelease(id)
            assertion = nil
        } else if assertion == nil, on {
            var id = IOPMAssertionID(0)
            let type = kIOPMAssertionTypePreventUserIdleSystemSleep as CFString
            if IOPMAssertionCreateWithName(type, IOPMAssertionLevel(kIOPMAssertionLevelOn), "MaxBar" as CFString, &id) == kIOReturnSuccess {
                assertion = id
            }
        }
    }

    // The system setting counts whole minutes and needs an admin password, so the 10 s timeout is ours;
    // turning it off leaves the system's own timeout, which was never changed.
    func setQuickOff(_ on: Bool) {
        quickOff = on
        UserDefaults.standard.set(on, forKey: Self.quickOffKey)
        idleTimer?.invalidate()
        idleTimer = nil
        if on { checkIdle() }
    }

    func setOpenAtLogin(_ on: Bool) {
        let app = SMAppService.mainApp
        try? on ? app.register() : app.unregister()
        openAtLogin = app.status == .enabled
    }

    func turnOffDisplay() {
        panel.hide()
        sleepDisplays()
    }

    func openActivityMonitor() {
        panel.hide()
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"), configuration: .init())
    }

    // Apple silicon has no public API for this; pmset is what the system ships.
    private func sleepDisplays() {
        _ = try? Process.run(URL(fileURLWithPath: "/usr/bin/pmset"), arguments: ["displaysleepnow"])
    }

    // Wakes when the idle time could first reach the delay, so an active user costs one wakeup per 10 s.
    private func checkIdle() {
        let idle = CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: CGEventType(rawValue: ~0)!)
        if idle < Self.quickOffDelay {
            displayOffSent = false
        } else if !displayOffSent && !displaySleepHeld() {
            sleepDisplays()
            displayOffSent = true
        }
        let next = idle < Self.quickOffDelay ? Self.quickOffDelay - idle : Self.quickOffDelay
        idleTimer = .scheduledTimer(withTimeInterval: next, repeats: false) { _ in self.checkIdle() }
        idleTimer?.tolerance = 0.5
    }

    // A playing video or a call holds the display awake; the system's own timeout honors that, so ours does too.
    private func displaySleepHeld() -> Bool {
        var status: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsStatus(&status) == kIOReturnSuccess,
              let levels = status?.takeRetainedValue() as? [String: Int] else { return false }
        return [kIOPMAssertionTypePreventUserIdleDisplaySleep, kIOPMAssertionTypeNoDisplaySleep].contains { levels[$0, default: 0] > 0 }
    }

    // ⌃⇧⌘M from anywhere. A Carbon hot key needs no Accessibility permission and costs nothing until pressed.
    private func registerHotKey() {
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, app in
            Unmanaged<MaxBar>.fromOpaque(app!).takeUnretainedValue().toggle()
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), nil)
        let id = EventHotKeyID(signature: OSType(0x4D584252), id: 1) // "MXBR"
        RegisterEventHotKey(UInt32(kVK_ANSI_M), UInt32(controlKey | shiftKey | cmdKey), id, GetApplicationEventTarget(), 0, &hotKey)
    }
}

/// Floats over everything like Spotlight without activating MaxBar, so the app you were in keeps its menus.
/// Esc, a click elsewhere, or the hot key again puts it away.
final class FloatingPanel: NSPanel {
    private let onHide: () -> Void

    init(content: some View, onHide: @escaping () -> Void) {
        self.onHide = onHide
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .floating
        backgroundColor = .clear
        hasShadow = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        contentViewController = NSHostingController(rootView: content)
    }

    override var canBecomeKey: Bool { true }

    // Where Spotlight sits: centered, a fifth of the way down the screen under the pointer.
    func present() {
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.screens[0]
        let size = contentViewController!.view.fittingSize
        let area = screen.visibleFrame
        setFrame(NSRect(x: area.midX - size.width / 2, y: area.maxY - area.height / 5 - size.height, width: size.width, height: size.height), display: false)
        makeKeyAndOrderFront(nil)
    }

    func hide() {
        guard isVisible else { return }
        orderOut(nil)
        onHide()
    }

    override func resignKey() {
        super.resignKey()
        hide()
    }

    override func cancelOperation(_ sender: Any?) {
        hide()
    }
}
