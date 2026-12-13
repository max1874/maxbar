# maxbar

Max's menu bar app, public. The whole product is three files in `Sources/MaxBar/`: `main.swift` (menu, switches, hot key), `Monitor.swift` (readings), `Panel.swift` (their SwiftUI view). Keep it that small: every feature has to earn its lines, and nothing may run while the menu is closed (no timers, polling, or observers), except the one-shot idle timer of Display Off After 10s while that is checked. Readings start in `menuWillOpen` and stop in `menuDidClose`; SwiftUI loads on the first open, not at launch.

## Essential variable

- Keep Awake: `pmset -g assertions | grep MaxBar` shows a `PreventUserIdleSystemSleep` assertion named `MaxBar` while checked, and none after unchecking.
- Turn Off Display: `pmset -g log | grep "Display is turned off"` gains a line at the click.
- Display Off After 10s: with it checked and no input for 10 s, that same line appears about 10 s after the last input, again after every wake; never while `pmset -g assertions` shows `PreventUserIdleDisplaySleep 1`.

- Readings: with the menu open, `pgrep -x top` shows one `top` child of MaxBar and the panel matches `top -l 2 -s 1 -o cpu`; after closing it, no `top` is left.
- ⌃⇧⌘M (Max, 2026-12-13: icon and panel appear together, and go together): from any app the icon appears with its menu open (a `top` child appears); pressed again or on any close, menu and icon both go (the `top` child ends). The icon is never shown otherwise.

## Release

Max's Mac runs exactly the published release, never a local build.

1. Bump `CFBundleShortVersionString` and `CFBundleVersion` in `Contents/Info.plist`, commit, push `main`.
2. `make release` (`asc notarize maxbar`, from `max1874/apple-developer`) writes `build/MaxBar-<version>.dmg` and its `.sha256`.
3. `gh release create v<version> build/MaxBar-<version>.dmg build/MaxBar-<version>.dmg.sha256`.
4. `make install` downloads that release and replaces `/Applications/MaxBar.app`.
