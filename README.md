# ram-monitor

A tiny [SwiftBar](https://github.com/swiftbar/SwiftBar) plugin for macOS that keeps RAM usage always visible in the menu bar.

```
● 12.7 GB
```

- **The number** is memory used, matching "Memory Used" in Activity Monitor.
- **The dot color** is memory pressure as macOS reports it: green (normal), yellow (warning), red (critical).
- **Click it** for a breakdown (app memory, compressed, wired, cached files, swap) and the top 5 apps by memory, each one counted with all its helper processes. Every app has a **Quit** submenu that quits it normally, like ⌘Q.

Written in Swift, compiled to a native binary, and refreshed every 5 seconds.

> Status: work in progress. See [docs/design.md](docs/design.md) (in Russian).

## Install

Coming soon.

## License

[MIT](LICENSE)
