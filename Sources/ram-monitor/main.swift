import AppKit
import RamMonitorCore

// `ram-monitor quit <bundleID>`: quit the app normally, like ⌘Q (it may ask to save).
let arguments = CommandLine.arguments
if arguments.count == 3, arguments[1] == "quit" {
    for app in NSRunningApplication.runningApplications(withBundleIdentifier: arguments[2]) {
        app.terminate()
    }
    exit(0)
}

// No arguments: print the SwiftBar menu.
guard let stats = readMemoryStats() else {
    print("\(PressureLevel.unknown.emoji) ? GB")
    exit(0)
}
let topApps = Array(groupByApp(readProcessSamples(), appInfo: appInfo(atAppPath:)).prefix(5))
let executablePath = Bundle.main.executableURL?.resolvingSymlinksInPath().path ?? arguments[0]
print(renderMenu(stats: stats, pressure: readPressureLevel(), topApps: topApps, executablePath: executablePath), terminator: "")
