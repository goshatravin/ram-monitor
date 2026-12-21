import Testing
@testable import RamMonitorCore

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

@Test func appInfoReadsBundle() {
    let info = appInfo(atAppPath: "/System/Applications/Utilities/Activity Monitor.app")
    #expect(info.bundleID == "com.apple.ActivityMonitor")
    #expect(!info.name.isEmpty)
    #expect(appInfo(atAppPath: "/nonexistent/Foo.app") == (name: "Foo", bundleID: nil))
}

@Test func xpcServiceCountsTowardResponsibleApp() {
    let safari = "/System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app/Contents/MacOS/Safari"
    let webContent = "/System/Library/Frameworks/WebKit.framework/Versions/A/XPCServices/com.apple.WebKit.WebContent.xpc/Contents/MacOS/com.apple.WebKit.WebContent"
    let samples = [
        ProcessSample(executablePath: safari, footprint: 100),
        ProcessSample(executablePath: webContent, footprint: 400, responsiblePath: safari),
        ProcessSample(executablePath: webContent, footprint: 50, responsiblePath: nil),
        ProcessSample(executablePath: "/opt/homebrew/bin/node", footprint: 70,
                      responsiblePath: "/System/Applications/Utilities/Terminal.app/Contents/MacOS/Terminal"),
    ]
    let info: (String) -> (name: String, bundleID: String?) = { _ in ("Safari", "com.apple.Safari") }
    #expect(groupByApp(samples, appInfo: info) == [
        AppUsage(name: "Safari", bundleID: "com.apple.Safari", bytes: 500),
        AppUsage(name: "node", bundleID: nil, bytes: 70),
        AppUsage(name: "com.apple.WebKit.WebContent", bundleID: nil, bytes: 50),
    ])
}

@Test func coreServicesAppsAreNotQuittable() {
    let samples = [ProcessSample(executablePath: "/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder", footprint: 10)]
    #expect(groupByApp(samples, appInfo: { _ in ("Finder", "com.apple.finder") }) == [
        AppUsage(name: "Finder", bundleID: nil, bytes: 10),
    ])
}
