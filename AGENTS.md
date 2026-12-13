# maxbar

Max's summon-on-demand panel, public (2026-12-13 Max dropped the menu bar: "我直接有需要的时候呼出 app 就好了", "菜单栏的复杂逻辑都去掉吧"). The whole product is four files in `Sources/MaxBar/`: `main.swift` (launch), `App.swift` (state, switches, hot key, the floating panel window), `Monitor.swift` (readings), `Panel.swift` (the SwiftUI view). Keep it that small: every feature has to earn its lines, and nothing may run while the panel is hidden (no timers, polling, or observers), except the one-shot idle timer of Display Off After 10s while that is on. Readings start when the panel shows and stop when it hides.

## Essential variable

- Keep Awake: `pmset -g assertions | grep MaxBar` shows a `PreventUserIdleSystemSleep` assertion named `MaxBar` while checked, and none after unchecking.
- Turn Off Display: `pmset -g log | grep "Display is turned off"` gains a line at the click.
- Display Off After 10s: with it checked and no input for 10 s, that same line appears about 10 s after the last input, again after every wake; never while `pmset -g assertions` shows `PreventUserIdleDisplaySleep 1`.

- Readings: with the panel up, `pgrep -x top` shows one `top` child of MaxBar and the panel matches `top -l 2 -s 1 -o cpu`; after it hides, no `top` is left.
- ⌃⇧⌘M (Max, 2026-12-13: summon, then put away with the same key): from any app the panel appears without activating MaxBar (a `top` child appears); the key again, Esc, or a click elsewhere hides it (the `top` child ends).

## Release

Max's Mac runs exactly the published release, never a local build.

1. Bump `CFBundleShortVersionString` and `CFBundleVersion` in `Contents/Info.plist`, commit, push `main`.
2. `make release` (`asc notarize maxbar`, from `max1874/apple-developer`) writes `build/MaxBar-<version>.dmg` and its `.sha256`.
3. `gh release create v<version> build/MaxBar-<version>.dmg build/MaxBar-<version>.dmg.sha256`.
4. `make install` downloads that release and replaces `/Applications/MaxBar.app`.
