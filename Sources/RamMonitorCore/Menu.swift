import Foundation

private let rowStyle = " | font=Menlo size=12"
private let columnWidth = 16

/// Builds the SwiftBar output: menu bar line, summary, top apps (with a Quit submenu for real apps),
/// the memory breakdown in a Details submenu, and a link to Activity Monitor.
/// `executablePath` is this binary, called back with `quit <bundleID>`.
public func renderMenu(stats: MemoryStats, pressure: PressureLevel, topApps: [AppUsage], executablePath: String) -> String {
    let totalGB = Int((Double(stats.total) / bytesPerGiB).rounded())
    var lines = [
        "\(pressure.emoji) \(formatGB(stats.used))",
        "---",
        "\(formatGBNumber(stats.used)) of \(totalGB) GB · \(pressure.label)",
        "---",
    ]
    for app in topApps {
        lines.append(row(displayName(app.name), formatGB(app.bytes)))
        if let bundleID = app.bundleID, isPlainBundleID(bundleID) {
            lines.append("--Quit | bash=\"\(executablePath)\" param1=quit param2=\(bundleID) terminal=false refresh=true")
        }
    }
    lines += [
        "---",
        "Details",
        "--" + row("App memory", formatGB(stats.appMemory), width: columnWidth - 2),
        "--" + row("Compressed", formatGB(stats.compressed), width: columnWidth - 2),
        "--" + row("Wired", formatGB(stats.wired), width: columnWidth - 2),
        "--" + row("Cached files", formatGB(stats.cachedFiles), width: columnWidth - 2),
        "--" + row("Swap", "\(formatGBNumber(stats.swapUsed)) / \(formatGB(stats.swapTotal))", width: columnWidth - 2),
        "Open Activity Monitor | bash=/usr/bin/open param1=-b param2=com.apple.ActivityMonitor terminal=false",
    ]
    return lines.joined(separator: "\n") + "\n"
}

/// SwiftBar passes params through a shell; only offer Quit for ordinary reverse-DNS identifiers.
private func isPlainBundleID(_ bundleID: String) -> Bool {
    !bundleID.isEmpty && bundleID.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }
}

/// Label padded to a fixed column so values line up in the monospaced font.
private func row(_ label: String, _ value: String, width: Int = columnWidth) -> String {
    label.padding(toLength: width, withPad: " ", startingAt: 0) + value + rowStyle
}

/// `|` would end SwiftBar's text part; long names would break the column.
private func displayName(_ name: String) -> String {
    let safe = name.replacingOccurrences(of: "|", with: "¦")
    guard safe.count > columnWidth - 1 else { return safe }
    return String(safe.prefix(columnWidth - 2)).trimmingCharacters(in: .whitespaces) + "…"
}
