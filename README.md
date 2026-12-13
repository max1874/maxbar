# MaxBar

A tiny macOS panel you summon when you need it: glance at CPU, memory and the busiest processes, keep the Mac awake, turn the display off. No Dock icon, no menu bar icon, no settings window, no network, no dependencies.

Press **⌃⇧⌘M** anywhere and the panel appears where Spotlight does; press it again, hit Esc, or click elsewhere and it is gone. Opening MaxBar from Finder or Spotlight shows it too.

It reads nothing until it is shown. Stats and iStat Menus sample the system around the clock to draw live numbers in the menu bar; MaxBar samples only while its panel is up, once a second, like Activity Monitor with its window open, and stops the moment the panel goes away.

| In the panel | What it does |
|---|---|
| Readings | CPU (user, system, load average), memory (app, wired, compressed, swap, pressure) and the five processes using the most CPU, including system ones such as `kernel_task` and `WindowServer`. |
| Keep Awake | Holds a power assertion so the Mac does not idle-sleep while you are away. The display still turns off on its own schedule; closing the lid still sleeps. Off at every launch. |
| Display Off After 10s | Turns the displays off after 10 seconds without keyboard or mouse input, unless a video or call is holding the display on. Your own System Settings timeout is never changed: switch this off and it applies again. Remembered across launches. Uses one timer wakeup per 10 seconds while on, none while off. |
| Open at Login | Adds MaxBar to Login Items; started at login it stays out of sight until ⌃⇧⌘M. |
| Turn Off Display | Turns every display off now (`pmset displaysleepnow`). The Mac keeps running. |
| Activity Monitor | Opens Activity Monitor for the full picture. |

Menus follow the system language (English, 简体中文).

## Install

Download the DMG from [Releases](https://github.com/max1874/maxbar/releases/latest) and drag MaxBar to Applications. Signed with Developer ID and notarized. Requires macOS 14 or later.

## Build

```sh
make app   # build/MaxBar.app, ad-hoc signed
```

Check Keep Awake is working: `pmset -g assertions | grep MaxBar`.

## License

MIT
