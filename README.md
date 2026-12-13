# MaxBar

A tiny macOS menu bar app with two switches. No Dock icon, no window, no settings, no network, no dependencies: one 100 KB Swift binary that does nothing until you click it.

| Menu item | What it does |
|---|---|
| Keep Awake | Holds a power assertion so the Mac does not idle-sleep while you are away. The display still turns off on its own schedule; closing the lid still sleeps. The ∞ icon gets a filled circle while it is on. |
| Display Off After 10s | Turns the displays off after 10 seconds without keyboard or mouse input, unless a video or call is holding the display on. Your own System Settings timeout is never changed: uncheck this and it applies again. Remembered across launches. Uses one timer wakeup per 10 seconds while on, none while off. |
| Turn Off Display | Turns every display off now (`pmset displaysleepnow`). The Mac keeps running. |
| Open at Login | Adds MaxBar to Login Items. |

Keep Awake starts off at every launch. Menus follow the system language (English, 简体中文).

## Install

Download the DMG from [Releases](https://github.com/max1874/maxbar/releases/latest) and drag MaxBar to Applications. Signed with Developer ID and notarized. Requires macOS 14 or later.

## Build

```sh
make app   # build/MaxBar.app, ad-hoc signed
```

Check Keep Awake is working: `pmset -g assertions | grep MaxBar`.

## License

MIT
