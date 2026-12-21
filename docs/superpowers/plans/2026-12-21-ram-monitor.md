# RAM Monitor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A compiled Swift binary that SwiftBar runs every 5 s to show `● 12.7 GB` (dot colored by memory pressure) and a dropdown with a memory breakdown and the top 5 apps, each with a «Закрыть» submenu.

**Architecture:** Swift package with a library `RamMonitorCore` (pure formatting/grouping/rendering + thin system readers) and an executable `ram-monitor` that either prints the SwiftBar menu (no args) or quits an app (`quit <bundleID>`). Pure functions carry the tests; system readers get smoke tests.

**Tech Stack:** Swift 6.2 (Xcode toolchain), Swift Package Manager, Swift Testing (`import Testing`), Darwin (Mach `host_statistics64`, `sysctlbyname`, `proc_listallpids`/`proc_pidpath`/`proc_pid_rusage`), AppKit (`NSRunningApplication`), SwiftBar.

**Spec:** `docs/design.md`

## Global Constraints

- macOS only, Apple Silicon (arm64); no third-party Swift dependencies.
- Refresh interval: 5 seconds (encoded in the installed plugin filename).
- «Использовано» = app memory + wired + compressed, matching Activity Monitor «Использовано памяти»; must be within ~0.3 GB of Activity Monitor on this machine.
- GB = bytes / 1024³, one decimal, dot separator: `12.7 GB`.
- Pressure: `kern.memorystatus_vm_pressure_level` 1 → green `#34C759` «Нормально», 2 → yellow `#FFCC00` «Повышенная», 4 → red `#FF3B30` «Критическая»; anything else / read failure → gray `#8E8E93` «Неизвестно».
- Quit = `NSRunningApplication.terminate()` only (like ⌘Q). Never `forceTerminate`, never signals.
- All menu copy is Russian, exactly as in this plan.
- Commits use identity already configured in the repo (noreply); end commit messages with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **App name containing `|` or very long names** — would break SwiftBar's `text | params` syntax or the column layout; expect `|` replaced with `¦` and names truncated to 18 chars + `…`. (Task 3 test.)
2. **Process group with no `.app` (CLI tools like `claude`, XPC services like `com.apple.WebKit.WebContent`)** — shown in the top list, but must have **no** «Закрыть» submenu (quitting `claude` would kill the terminal session). (Task 3 test.)
3. **Plugin path with spaces** (`~/Library/Application Support/SwiftBar/...`) — the `bash=` value must be double-quoted or SwiftBar runs nothing. (Task 3 test.)
4. **Processes we cannot read** (root/other users, exited mid-scan) — skipped silently, no crash, no partial garbage. (Task 2 test via `groupByApp` ignoring zero/unknown, and smoke test that `readProcessSamples()` returns non-empty without throwing.)
5. **`quit` for an app that's already closed** — exits 0, prints nothing, no crash. (Task 4 verification step.)

---

## File Structure

```
Package.swift
Sources/RamMonitorCore/Format.swift        formatGB, PressureLevel
Sources/RamMonitorCore/MemoryStats.swift   MemoryStats + readMemoryStats/readPressureLevel
Sources/RamMonitorCore/AppUsage.swift      ProcessSample, AppUsage, grouping, readProcessSamples
Sources/RamMonitorCore/Menu.swift          renderMenu (pure)
Sources/ram-monitor/main.swift             CLI entry: render or quit
Tests/RamMonitorCoreTests/*.swift
scripts/install.sh                         build + copy into SwiftBar plugin folder
```

---

### Task 1: Package, formatting, pressure, memory stats

**Files:**
- Create: `Package.swift`, `Sources/RamMonitorCore/Format.swift`, `Sources/RamMonitorCore/MemoryStats.swift`, `Sources/ram-monitor/main.swift` (placeholder `print("ok")`)
- Test: `Tests/RamMonitorCoreTests/FormatTests.swift`, `Tests/RamMonitorCoreTests/MemoryStatsTests.swift`

**Interfaces:**
- Produces:
  - `public func formatGB(_ bytes: UInt64) -> String` → `"12.7 GB"`
  - `public enum PressureLevel: Equatable { case normal, warning, critical, unknown }` with `public init(sysctlValue: Int32?)`, `public var label: String`, `public var colorHex: String`
  - `public struct MemoryStats: Equatable { public let total, appMemory, wired, compressed, cachedFiles, swapUsed, swapTotal: UInt64; public var used: UInt64 }`
  - `public init(pageSize: UInt64, internalPages: UInt64, externalPages: UInt64, purgeablePages: UInt64, wiredPages: UInt64, compressorPages: UInt64, total: UInt64, swapUsed: UInt64, swapTotal: UInt64)`
  - `public func readMemoryStats() -> MemoryStats?`, `public func readPressureLevel() -> PressureLevel`

- [ ] **Step 1: Create `Package.swift`** — tools 6.0, platform `.macOS(.v14)`, library target `RamMonitorCore`, executable target `ram-monitor` depending on it, test target `RamMonitorCoreTests`.

- [ ] **Step 2: Write failing tests**

```swift
import Testing
@testable import RamMonitorCore

let GiB: UInt64 = 1 << 30

@Test func formatsOneDecimal() {
    #expect(formatGB(0) == "0.0 GB")
    #expect(formatGB(GiB * 127 / 10) == "12.7 GB")
    #expect(formatGB(16 * GiB) == "16.0 GB")
}

@Test func pressureMapping() {
    #expect(PressureLevel(sysctlValue: 1) == .normal)
    #expect(PressureLevel(sysctlValue: 2) == .warning)
    #expect(PressureLevel(sysctlValue: 4) == .critical)
    #expect(PressureLevel(sysctlValue: 3) == .unknown)
    #expect(PressureLevel(sysctlValue: nil) == .unknown)
    #expect(PressureLevel.warning.label == "Повышенная")
    #expect(PressureLevel.critical.colorHex == "#FF3B30")
    #expect(PressureLevel.unknown.colorHex == "#8E8E93")
}

@Test func memoryStatsFromPages() {
    let s = MemoryStats(pageSize: 16384, internalPages: 1000, externalPages: 500,
                        purgeablePages: 100, wiredPages: 200, compressorPages: 300,
                        total: 16 * GiB, swapUsed: GiB, swapTotal: 3 * GiB)
    #expect(s.appMemory == 900 * 16384)
    #expect(s.cachedFiles == 600 * 16384)
    #expect(s.wired == 200 * 16384)
    #expect(s.compressed == 300 * 16384)
    #expect(s.used == (900 + 200 + 300) * 16384)
}

@Test func purgeableLargerThanInternalDoesNotUnderflow() {
    let s = MemoryStats(pageSize: 16384, internalPages: 10, externalPages: 0, purgeablePages: 50,
                        wiredPages: 0, compressorPages: 0, total: 0, swapUsed: 0, swapTotal: 0)
    #expect(s.appMemory == 0)
}

@Test func readersReturnPlausibleValues() {
    let s = try! #require(readMemoryStats())
    #expect(s.total > 0)
    #expect(s.used > 0 && s.used <= s.total)
    _ = readPressureLevel() // must not crash
}
```

- [ ] **Step 3: Run** `swift test` — Expected: FAIL (symbols not defined).

- [ ] **Step 4: Implement** in `Format.swift` / `MemoryStats.swift`. `appMemory = (internal − purgeable)` saturating at 0, `cachedFiles = external + purgeable`, all × pageSize. `readMemoryStats` uses `host_statistics64(mach_host_self(), HOST_VM_INFO64, …)` (`vm_statistics64` fields `internal_page_count`, `external_page_count`, `purgeable_count`, `wire_count`, `compressor_page_count`), page size from `vm_kernel_page_size`, total from `sysctlbyname("hw.memsize")`, swap from `sysctlbyname("vm.swapusage")` (`xsw_usage.xsu_used/xsu_total`). `readPressureLevel` reads `kern.memorystatus_vm_pressure_level` as `Int32`, nil on failure.

- [ ] **Step 5: Run** `swift test` — Expected: all PASS.

- [ ] **Step 6: Commit** `feat: memory stats, pressure level and GB formatting`

---

### Task 2: Per-app memory (helpers included)

**Files:**
- Create: `Sources/RamMonitorCore/AppUsage.swift`
- Test: `Tests/RamMonitorCoreTests/AppUsageTests.swift`

**Interfaces:**
- Produces:
  - `public struct ProcessSample: Equatable { public let executablePath: String; public let footprint: UInt64 }`
  - `public struct AppUsage: Equatable { public let name: String; public let bundleID: String?; public let bytes: UInt64 }`
  - `public func outermostAppPath(_ executablePath: String) -> String?`
  - `public func groupByApp(_ samples: [ProcessSample], appInfo: (String) -> (name: String, bundleID: String?)) -> [AppUsage]` — sorted by `bytes` descending, ties by name
  - `public func readProcessSamples() -> [ProcessSample]`
  - `public func appInfo(atAppPath path: String) -> (name: String, bundleID: String?)`

- [ ] **Step 1: Write failing tests**

```swift
@Test func outermostApp() {
    #expect(outermostAppPath("/Applications/Slack.app/Contents/Frameworks/Slack Helper (Renderer).app/Contents/MacOS/Slack Helper (Renderer)") == "/Applications/Slack.app")
    #expect(outermostAppPath("/Applications/WebStorm.app/Contents/MacOS/webstorm") == "/Applications/WebStorm.app")
    #expect(outermostAppPath("/usr/local/bin/claude") == nil)
    #expect(outermostAppPath("/System/Library/Frameworks/WebKit.framework/Versions/A/XPCServices/com.apple.WebKit.WebContent.xpc/Contents/MacOS/com.apple.WebKit.WebContent") == nil)
}

@Test func groupsHelpersAndCLI() {
    let samples = [
        ProcessSample(executablePath: "/Applications/Slack.app/Contents/MacOS/Slack", footprint: 100),
        ProcessSample(executablePath: "/Applications/Slack.app/Contents/Frameworks/Slack Helper.app/Contents/MacOS/Slack Helper", footprint: 300),
        ProcessSample(executablePath: "/opt/homebrew/bin/claude", footprint: 250),
        ProcessSample(executablePath: "/Users/x/.local/bin/claude", footprint: 50),
        ProcessSample(executablePath: "/Applications/Tiny.app/Contents/MacOS/Tiny", footprint: 0),
    ]
    let info: (String) -> (name: String, bundleID: String?) = { p in
        p.hasSuffix("Slack.app") ? ("Slack", "com.tinyspeck.slackmacgap") : ("Tiny", "com.tiny")
    }
    #expect(groupByApp(samples, appInfo: info) == [
        AppUsage(name: "Slack", bundleID: "com.tinyspeck.slackmacgap", bytes: 400),
        AppUsage(name: "claude", bundleID: nil, bytes: 300),
    ])
}

@Test func readsSomeProcesses() {
    let samples = readProcessSamples()
    #expect(!samples.isEmpty)
    #expect(samples.allSatisfy { $0.footprint > 0 && !$0.executablePath.isEmpty })
}
```

- [ ] **Step 2: Run** `swift test` — Expected: FAIL.

- [ ] **Step 3: Implement.** `outermostAppPath`: first path component ending in `.app`, return the prefix up to and including it. `groupByApp`: key = outermost `.app` path, else last path component (so both `claude` binaries merge); drop groups with total 0. `readProcessSamples`: `proc_listallpids`, then for each pid `proc_pidpath` and `proc_pid_rusage(pid, RUSAGE_INFO_V4)` → `ri_phys_footprint`; skip any pid where either call fails or footprint is 0. `appInfo`: `Bundle(path:)` → `CFBundleDisplayName` ?? `CFBundleName` ?? file name without `.app`; `bundleIdentifier`.

- [ ] **Step 4: Run** `swift test` — Expected: PASS.

- [ ] **Step 5: Commit** `feat: per-app memory including helper processes`

---

### Task 3: SwiftBar menu rendering

**Files:**
- Create: `Sources/RamMonitorCore/Menu.swift`
- Test: `Tests/RamMonitorCoreTests/MenuTests.swift`

**Interfaces:**
- Consumes: `MemoryStats`, `PressureLevel`, `AppUsage`, `formatGB` (Tasks 1–2)
- Produces: `public func renderMenu(stats: MemoryStats, pressure: PressureLevel, topApps: [AppUsage], executablePath: String) -> String`

Exact output (`\n`-joined, trailing newline). Labels and app names are padded with spaces to 20 columns (names longer than 19 chars → first 18 + `…`; `|` → `¦`). Data rows get ` | font=Menlo size=13`. Total in header is rounded to whole GB.

```
12.7 GB | sfimage=circle.fill sfcolor=#FFCC00
---
Память: 12.7 из 16 GB · Повышенная
---
Приложения          4.5 GB | font=Menlo size=13
Сжато               6.2 GB | font=Menlo size=13
Системная           2.0 GB | font=Menlo size=13
Кэш файлов          2.7 GB | font=Menlo size=13
Swap                1.9 / 3.0 GB | font=Menlo size=13
---
Больше всего едят:
Slack               0.6 GB | font=Menlo size=13
--Закрыть | bash="<executablePath>" param1=quit param2=<bundleID> terminal=false refresh=true
claude              0.4 GB | font=Menlo size=13
---
Открыть Мониторинг системы | bash=/usr/bin/open param1=-b param2=com.apple.ActivityMonitor terminal=false
Обновить сейчас | refresh=true
```

Swap row uses the number without unit for used: `1.9 / 3.0 GB`. Apps with `bundleID == nil` get no `--Закрыть` line. `renderMenu` renders whatever `topApps` it is given (caller limits to 5).

- [ ] **Step 1: Write failing tests** — `rendersFullMenu` (build `MemoryStats` with known byte values, pressure `.warning`, apps `[Slack(bundle), claude(nil)]`, executablePath `"/Users/x/Library/Application Support/SwiftBar/Plugins/ram-monitor.5s"`; `#expect(output == expected)` against the block above with real numbers), plus:

```swift
@Test func cliGroupHasNoQuit() { /* output for [AppUsage(name:"claude", bundleID:nil, bytes:1)] contains no "Закрыть" */ }
@Test func sanitizesPipeAndTruncates() {
    let out = renderMenu(stats: s, pressure: .normal,
        topApps: [AppUsage(name: "A|B Very Long Application Name", bundleID: "x", bytes: GiB)],
        executablePath: "/p")
    #expect(out.contains("A¦B Very Long Appl… 1.0 GB"))
    #expect(!out.contains("A|B"))
}
@Test func quotesPathWithSpaces() { /* contains bash="/Users/x/Library/Application Support/SwiftBar/Plugins/ram-monitor.5s" */ }
@Test func dotColorFollowsPressure() { /* first line ends with sfcolor=#34C759 for .normal, #8E8E93 for .unknown */ }
```

- [ ] **Step 2: Run** `swift test` — Expected: FAIL.
- [ ] **Step 3: Implement** `renderMenu`.
- [ ] **Step 4: Run** `swift test` — Expected: PASS.
- [ ] **Step 5: Commit** `feat: render SwiftBar menu`

---

### Task 4: CLI entry, install, verify on the machine

**Files:**
- Modify: `Sources/ram-monitor/main.swift`
- Create: `scripts/install.sh`
- Modify: `README.md` (Install section)

**Interfaces:**
- Consumes: everything from Tasks 1–3.
- Produces: binary `ram-monitor`: no args → prints menu; `quit <bundleID>` → `NSRunningApplication.runningApplications(withBundleIdentifier:)` → `.terminate()` each, exit 0 (also when none running).

- [ ] **Step 1: Implement `main.swift`.** No args: `readMemoryStats()` (on nil print `? GB | sfimage=circle.fill sfcolor=#8E8E93` and exit), `readPressureLevel()`, `groupByApp(readProcessSamples(), appInfo:)` prefix 5, `renderMenu(..., executablePath: CommandLine.arguments[0] resolved to absolute path)`.

- [ ] **Step 2: Run** `swift build -c release && .build/release/ram-monitor` — Expected: menu text as in Task 3 with live numbers, first line like `12.7 GB | sfimage=circle.fill sfcolor=#FFCC00`; command completes in < 0.3 s (`time`).

- [ ] **Step 3: Verify quit of a non-running app:** `.build/release/ram-monitor quit com.example.notrunning; echo $?` — Expected: no output, `0`.

- [ ] **Step 4: Write `scripts/install.sh`** (`set -euo pipefail`): `swift build -c release`; plugin dir = `defaults read com.ameba.SwiftBar PluginDirectory`, or if unset create `~/Library/Application Support/SwiftBar/Plugins` and `defaults write` it; copy binary to `<dir>/ram-monitor.5s`; `chmod +x`; print the installed path.

- [ ] **Step 5: Install SwiftBar and the plugin:** `brew install --cask swiftbar`, run `scripts/install.sh`, `open -a SwiftBar`. Expected: `● N.N GB` in the menu bar. If SwiftBar doesn't pick up a file without extension, rename to `ram-monitor.5s.bin` in the script and repeat.

- [ ] **Step 6: Verify against Activity Monitor:** open Activity Monitor → Memory tab; «Использовано памяти» vs the menu bar number differ by ≤ 0.3 GB; dot color matches the pressure graph color; click a top app's «Закрыть» on a harmless running app (ask the user which) → app quits normally.

- [ ] **Step 7: README Install section:** `brew install --cask swiftbar`, `./scripts/install.sh`, then SwiftBar → Settings → «Launch at Login».

- [ ] **Step 8: Commit and push** `feat: CLI entry point and install script` → `git push`.

- [ ] **Step 9: Hand-off to the user:** ask them to turn on SwiftBar → Settings → Launch at Login (UI toggle only).
