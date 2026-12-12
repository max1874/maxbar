# MaxBar

Max's own macOS menu bar app. No Dock icon, no window, a single menu:

| Item | What it does |
|---|---|
| 不睡眠 | Holds a `PreventUserIdleSystemSleep` power assertion so the Mac does not idle-sleep; the display still turns off on its own schedule. Closing the lid still sleeps. Off at every launch. |
| 关闭屏幕 | Runs `pmset displaysleepnow`: every display turns off, the Mac keeps running. |
| 登录时启动 | Registers the app as a Login Item (`SMAppService`). |

## Install

```sh
./scripts/install.sh   # swift build, sign with Developer ID, copy to /Applications, relaunch
```

## Check it works

`pmset -g assertions | grep MaxBar` lists `MaxBar: 不睡眠` while 不睡眠 is checked and nothing after it is unchecked.
