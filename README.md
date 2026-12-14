# Vigil

Keep your Mac awake for a while, then let it sleep normally again. A small native menu bar app.

![Vigil](Resources/vigil.png)

- **Pick a time.** 15 minutes, 1 hour, 3 hours or no limit. Tap again to add more time.
- **Until an app quits.** Stay awake while a download, render or call app is running, then sleep as usual.
- **Display on or off.** Keep the screen lit, or only stop the Mac itself from sleeping.
- **One shortcut.** Press ⌥⌘A from anywhere to start or stop.
- **Nothing to undo.** No System Settings are changed. When Vigil stops or quits, your Mac sleeps on its usual schedule.

## How it works

Vigil holds a standard IOKit power assertion, the same mechanism the built-in `caffeinate` command uses. It asks for `PreventUserIdleDisplaySleep` (screen stays on) or `PreventUserIdleSystemSleep` (screen may turn off), and releases it the moment the timer ends, the watched app quits, or you stop it. You can see it while it runs with `pmset -g assertions`.

## Install with Homebrew

```sh
brew install dominik-meszaros/tap/vigil
```

Homebrew builds Vigil from source (it needs Xcode), then tells you how to open it.

## Build

Requires macOS 14+ and Xcode 15+.

```sh
git clone https://github.com/dominik-meszaros/vigil
cd vigil
scripts/bundle.sh
open build/Vigil.app
```

## Signed build

Don't want to build it? A signed, notarized build with automatic updates is $4.99 at [desktopgoods.app/apps/vigil](https://desktopgoods.app/apps/vigil). It's the same app, and it helps fund the others.

## License

MIT. Vigil is made by [Desktop Goods](https://desktopgoods.app), a small shop of native Mac utilities. See also [Tuck](https://github.com/dominik-meszaros/tuck), an open source menu bar icon hider.

## Listed on

[Open Source Alternative](https://opensourcealternative.dev), a directory of open source replacements for paid apps.
