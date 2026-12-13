# MaxBar

A tiny macOS menu bar app: keep the Mac awake, turn the display off, and glance at CPU, memory and the busiest processes. No Dock icon, no window, no settings, no network, no dependencies.

It reads nothing until you click it. Stats and iStat Menus sample the system around the clock to draw live numbers in the menu bar; MaxBar samples only while its menu is open, once a second, like Activity Monitor with its window open, and stops the moment the menu closes.

| Menu item | What it does |
|---|---|
| Readings | CPU (user, system, load average), memory (app, wired, compressed, swap, pressure) and the five processes using the most CPU, including system ones such as `kernel_task` and `WindowServer`. |
| Keep Awake | Holds a power assertion so the Mac does not idle-sleep while you are away. The display still turns off on its own schedule; closing the lid still sleeps. The ∞ icon gets a filled circle while it is on. |
| Display Off After 10s | Turns the displays off after 10 seconds without keyboard or mouse input, unless a video or call is holding the display on. Your own System Settings timeout is never changed: uncheck this and it applies again. Remembered across launches. Uses one timer wakeup per 10 seconds while on, none while off. |
| Turn Off Display | Turns every display off now (`pmset displaysleepnow`). The Mac keeps running. |
| Activity Monitor | Opens Activity Monitor for the full picture. |
| Show Icon in Menu Bar | Uncheck to keep the menu bar clear. ⌃⇧⌘M from anywhere opens the menu, showing the icon until the menu closes; pressed again, it closes the menu. Opening MaxBar again does the same. |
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
