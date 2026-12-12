# MaxBar

A tiny macOS menu bar app with two switches. No Dock icon, no window, no settings, no network, no dependencies: one 80 KB Swift binary that does nothing until you click it.

| Menu item | What it does |
|---|---|
| Keep Awake | Holds a power assertion so the Mac does not idle-sleep while you are away. The display still turns off on its own schedule; closing the lid still sleeps. The cup fills with steam while it is on. |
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
