import Testing
@testable import RamMonitorCore

/// 4.5 app + 2.0 wired + 6.2 compressed = 12.7 used of 16; cache 2.7; swap 1.9 / 3.0.
let sampleStats = MemoryStats(pageSize: 1, internalPages: GiB * 45 / 10, externalPages: GiB * 27 / 10,
                              purgeablePages: 0, wiredPages: 2 * GiB, compressorPages: GiB * 62 / 10,
                              total: 16 * GiB, swapUsed: GiB * 19 / 10, swapTotal: 3 * GiB)
let pluginPath = "/Users/x/Library/Application Support/SwiftBar/Plugins/ram-monitor.5s"

@Test func rendersFullMenu() {
    let output = renderMenu(stats: sampleStats, pressure: .warning, topApps: [
        AppUsage(name: "Slack", bundleID: "com.tinyspeck.slackmacgap", bytes: GiB * 6 / 10),
        AppUsage(name: "claude", bundleID: nil, bytes: GiB * 4 / 10),
    ], executablePath: pluginPath)
    #expect(output == """
    😬 12.7 GB
    ---
    12.7 of 16 GB · Warning
    ---
    Slack           0.6 GB | font=Menlo size=12
    --Quit | bash="/Users/x/Library/Application Support/SwiftBar/Plugins/ram-monitor.5s" param1=quit param2=com.tinyspeck.slackmacgap terminal=false refresh=true
    claude          0.4 GB | font=Menlo size=12
    ---
    Details
    --App memory    4.5 GB | font=Menlo size=12
    --Compressed    6.2 GB | font=Menlo size=12
    --Wired         2.0 GB | font=Menlo size=12
    --Cached files  2.7 GB | font=Menlo size=12
    --Swap          1.9 / 3.0 GB | font=Menlo size=12
    Open Activity Monitor | bash=/usr/bin/open param1=-b param2=com.apple.ActivityMonitor terminal=false

    """)
}

@Test func cliGroupHasNoQuit() {
    let output = renderMenu(stats: sampleStats, pressure: .normal,
                            topApps: [AppUsage(name: "claude", bundleID: nil, bytes: GiB)], executablePath: "/p")
    #expect(!output.contains("Quit"))
}

@Test func sanitizesPipeAndTruncates() {
    let output = renderMenu(stats: sampleStats, pressure: .normal,
                            topApps: [AppUsage(name: "A|B Very Long Application Name", bundleID: "x", bytes: GiB)],
                            executablePath: "/p")
    #expect(output.contains("\nA¦B Very Long…  1.0 GB | font=Menlo size=12\n"))
    #expect(!output.contains("A|B"))
}

@Test func quotesPathWithSpaces() {
    let output = renderMenu(stats: sampleStats, pressure: .normal,
                            topApps: [AppUsage(name: "Slack", bundleID: "s", bytes: GiB)], executablePath: pluginPath)
    #expect(output.contains("bash=\"\(pluginPath)\" param1=quit param2=s "))
}

@Test func dotColorFollowsPressure() {
    func firstLine(_ pressure: PressureLevel) -> Substring {
        renderMenu(stats: sampleStats, pressure: pressure, topApps: [], executablePath: "/p").split(separator: "\n")[0]
    }
    #expect(firstLine(.normal) == "🙂 12.7 GB")
    #expect(firstLine(.critical) == "🥵 12.7 GB")
    #expect(firstLine(.unknown) == "🤔 12.7 GB")
}

@Test func noQuitForBundleIDWithShellCharacters() {
    let output = renderMenu(stats: sampleStats, pressure: .normal,
                            topApps: [AppUsage(name: "Evil", bundleID: "com.x;touch /tmp/pwned", bytes: GiB)],
                            executablePath: "/p")
    #expect(!output.contains("Quit"))
    #expect(!output.contains("pwned"))
}
