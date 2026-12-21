# ram-monitor

A tiny [SwiftBar](https://github.com/swiftbar/SwiftBar) plugin for macOS that keeps RAM usage always visible in the menu bar.

```
😬 12.7 GB
```

- **The number** is memory used, matching "Memory Used" in Activity Monitor.
- **The face** is memory pressure as macOS reports it: 🙂 normal, 😬 warning, 🥵 critical (🤔 if unavailable).
- **Click it** for the top 5 apps by memory, each one counted with all its helper processes (Safari includes its web-content processes, as in Activity Monitor). Every app has a **Quit** submenu that quits it normally, like ⌘Q. **Details** shows the breakdown: app memory, compressed, wired, cached files, swap.

```
12.4 of 16 GB · Warning
───────────────────────
Safari          4.8 GB ▸ Quit
WebStorm        2.5 GB ▸ Quit
node            1.9 GB
Microsoft Teams 1.3 GB ▸ Quit
T3 Code (Beta)  1.0 GB ▸ Quit
───────────────────────
Details              ▸
Open Activity Monitor
```

Written in Swift, compiled to a native binary, and refreshed every 5 seconds.

Design notes: [docs/design.md](docs/design.md) (in Russian).

## Install

Requires macOS 14+ and Xcode (or the Swift toolchain).

```sh
brew install --cask swiftbar
git clone https://github.com/goshatravin/ram-monitor.git
cd ram-monitor
./scripts/install.sh
open -a SwiftBar
```

Then in SwiftBar → Settings turn on **Launch at Login**.

`install.sh` builds a release binary and copies it into the SwiftBar plugin folder as `ram-monitor.5s.bin` (refreshes every 5 seconds). Run it again after pulling changes.

## Development

```sh
swift test
swift run ram-monitor              # print the menu
swift run ram-monitor quit <bundleID>
```

## License

[MIT](LICENSE)
