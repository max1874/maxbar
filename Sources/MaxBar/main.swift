import AppKit
import IOKit.pwr_mgt
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let quickOffKey = "quickDisplayOff"
    private static let quickOffDelay: TimeInterval = 10

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private var awakeItem: NSMenuItem!
    private var quickOffItem: NSMenuItem!
    private var loginItem: NSMenuItem!
    private var assertion: IOPMAssertionID?
    private var idleTimer: Timer?
    private var displayOffSent = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.delegate = self
        awakeItem = add("Keep Awake", #selector(toggleAwake))
        quickOffItem = add("Display Off After 10s", #selector(toggleQuickOff))
        add("Turn Off Display", #selector(sleepDisplays))
        menu.addItem(.separator())
        loginItem = add("Open at Login", #selector(toggleLogin))
        add("Quit", #selector(quit), key: "q")
        statusItem.menu = menu
        if UserDefaults.standard.bool(forKey: Self.quickOffKey) { checkIdle() }
        render()
    }

    // Read on open: Login Items can also change in System Settings.
    func menuNeedsUpdate(_ menu: NSMenu) {
        awakeItem.state = assertion == nil ? .off : .on
        quickOffItem.state = idleTimer == nil ? .off : .on
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    // Prevents idle system sleep only: the display still turns off on schedule.
    @objc private func toggleAwake() {
        if let id = assertion {
            IOPMAssertionRelease(id)
            assertion = nil
        } else {
            var id = IOPMAssertionID(0)
            let type = kIOPMAssertionTypePreventUserIdleSystemSleep as CFString
            if IOPMAssertionCreateWithName(type, IOPMAssertionLevel(kIOPMAssertionLevelOn), "MaxBar" as CFString, &id) == kIOReturnSuccess {
                assertion = id
            }
        }
        render()
    }

    // The system setting counts whole minutes and needs an admin password, so the 10 s timeout is ours;
    // turning it off leaves the system's own timeout, which was never changed.
    @objc private func toggleQuickOff() {
        let on = idleTimer == nil
        UserDefaults.standard.set(on, forKey: Self.quickOffKey)
        if on {
            checkIdle()
        } else {
            idleTimer?.invalidate()
            idleTimer = nil
        }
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

    // Apple silicon has no public API for this; pmset is what the system ships.
    @objc private func sleepDisplays() {
        _ = try? Process.run(URL(fileURLWithPath: "/usr/bin/pmset"), arguments: ["displaysleepnow"])
    }

    @objc private func toggleLogin() {
        let app = SMAppService.mainApp
        try? app.status == .enabled ? app.unregister() : app.register()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = menu.addItem(withTitle: NSLocalizedString(title, comment: ""), action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    private func render() {
        let image = NSImage(systemSymbolName: assertion == nil ? "cup.and.saucer" : "cup.and.heat.waves.fill", accessibilityDescription: "MaxBar")
        image?.isTemplate = true
        statusItem.button?.image = image
    }
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
