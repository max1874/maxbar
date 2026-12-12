import AppKit
import IOKit.pwr_mgt
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var awakeItem: NSMenuItem!
    private var loginItem: NSMenuItem!
    private var assertion: IOPMAssertionID?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        awakeItem = menu.addItem(withTitle: "不睡眠", action: #selector(toggleAwake), keyEquivalent: "")
        menu.addItem(withTitle: "关闭屏幕", action: #selector(sleepDisplays), keyEquivalent: "")
        menu.addItem(.separator())
        loginItem = menu.addItem(withTitle: "登录时启动", action: #selector(toggleLogin), keyEquivalent: "")
        menu.addItem(withTitle: "退出", action: #selector(quit), keyEquivalent: "q")
        menu.items.forEach { $0.target = self }
        statusItem.menu = menu
        render()
    }

    // Login Items can also be changed in System Settings, so read the state each time the menu opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    // Keeps the system awake; the display still turns off on its own schedule or via 关闭屏幕.
    @objc private func toggleAwake() {
        if let id = assertion {
            IOPMAssertionRelease(id)
            assertion = nil
        } else {
            var id = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "MaxBar: 不睡眠" as CFString,
                &id
            )
            if result == kIOReturnSuccess { assertion = id }
        }
        render()
    }

    @objc private func sleepDisplays() {
        _ = try? Process.run(URL(fileURLWithPath: "/usr/bin/pmset"), arguments: ["displaysleepnow"])
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        try? service.status == .enabled ? service.unregister() : service.register()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func render() {
        let awake = assertion != nil
        awakeItem.state = awake ? .on : .off
        let image = NSImage(systemSymbolName: awake ? "cup.and.heat.waves.fill" : "cup.and.saucer", accessibilityDescription: "MaxBar")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = awake ? "MaxBar：不睡眠中" : "MaxBar"
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
