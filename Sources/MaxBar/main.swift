import AppKit
import Carbon.HIToolbox
import IOKit.pwr_mgt
import ServiceManagement
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let quickOffKey = "quickDisplayOff"
    private static let quickOffDelay: TimeInterval = 10

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let monitor = SystemMonitor()
    private let panelItem = NSMenuItem()
    private var awakeItem: NSMenuItem!
    private var quickOffItem: NSMenuItem!
    private var loginItem: NSMenuItem!
    private var assertion: IOPMAssertionID?
    private var idleTimer: Timer?
    private var displayOffSent = false
    private var hotKey: EventHotKeyRef?
    private var menuOpen = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.delegate = self
        menu.addItem(panelItem)
        menu.addItem(.separator())
        awakeItem = add("Keep Awake", #selector(toggleAwake))
        quickOffItem = add("Display Off After 10s", #selector(toggleQuickOff))
        add("Turn Off Display", #selector(sleepDisplays))
        menu.addItem(.separator())
        add("Activity Monitor", #selector(openActivityMonitor))
        add("Hide Icon", #selector(hideIcon), key: "m").keyEquivalentModifierMask = [.control, .shift, .command]
        loginItem = add("Open at Login", #selector(toggleLogin))
        add("Quit", #selector(quit), key: "q")
        statusItem.autosaveName = "MaxBar" // the system remembers whether the icon is hidden
        statusItem.menu = menu
        registerHotKey()
        if UserDefaults.standard.bool(forKey: Self.quickOffKey) { checkIdle() }
        render()
    }

    // Opening MaxBar again from Finder or Spotlight brings a hidden icon back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusItem.isVisible = true
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
    }

    // Runs before the menu lays out. SwiftUI loads with the first open, not at launch;
    // login state is read each time because it can also change in System Settings.
    func menuNeedsUpdate(_ menu: NSMenu) {
        if panelItem.view == nil {
            let panel = NSHostingView(rootView: Panel(monitor: monitor))
            panel.frame.size = panel.fittingSize
            panelItem.view = panel
        }
        awakeItem.state = assertion == nil ? .off : .on
        quickOffItem.state = idleTimer == nil ? .off : .on
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuOpen = true
        monitor.start()
    }

    func menuDidClose(_ menu: NSMenu) {
        menuOpen = false
        monitor.stop()
    }

    // ⌃⇧⌘M from anywhere. A Carbon hot key needs no Accessibility permission and costs nothing until pressed.
    private func registerHotKey() {
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, delegate in
            let app = Unmanaged<AppDelegate>.fromOpaque(delegate!).takeUnretainedValue()
            app.toggleIcon()
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), nil)
        let id = EventHotKeyID(signature: OSType(0x4D584252), id: 1) // "MXBR"
        RegisterEventHotKey(UInt32(kVK_ANSI_M), UInt32(controlKey | shiftKey | cmdKey), id, GetApplicationEventTarget(), 0, &hotKey)
    }

    // With the menu open the key may also reach the menu item, so it only hides there; a toggle could undo it.
    private func toggleIcon() {
        menuOpen ? hideIcon() : statusItem.isVisible.toggle()
    }

    @objc private func hideIcon() {
        menu.cancelTracking()
        statusItem.isVisible = false
    }

    @objc private func openActivityMonitor() {
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"), configuration: .init())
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
        let image = NSImage(systemSymbolName: assertion == nil ? "infinity" : "infinity.circle.fill", accessibilityDescription: "MaxBar")
        image?.isTemplate = true
        statusItem.button?.image = image
    }
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
