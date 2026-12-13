import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var app: MaxBar!

    // Opened by hand, MaxBar shows itself; started at login, it waits for the hot key.
    func applicationDidFinishLaunching(_ notification: Notification) {
        app = MaxBar()
        let launch = NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue
        if launch != keyAELaunchedAsLogInItem { app.show() }
    }

    // Opening MaxBar again from Finder or Spotlight does what ⌃⇧⌘M does.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        app.show()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        app.monitor.stop()
    }
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
