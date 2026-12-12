import AppKit
import IOKit.pwr_mgt
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private var assertion: IOPMAssertionID?

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.delegate = self
        add("Keep Awake", #selector(toggleAwake))
        add("Turn Off Display", #selector(sleepDisplays))
        menu.addItem(.separator())
        add("Open at Login", #selector(toggleLogin))
        add("Quit", #selector(quit), key: "q")
        statusItem.menu = menu
        render()
    }

    // Read on open: Login Items can also change in System Settings.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.items[0].state = assertion == nil ? .off : .on
        menu.items[3].state = SMAppService.mainApp.status == .enabled ? .on : .off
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

    private func add(_ title: String, _ action: Selector, key: String = "") {
        menu.addItem(withTitle: NSLocalizedString(title, comment: ""), action: action, keyEquivalent: key).target = self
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
