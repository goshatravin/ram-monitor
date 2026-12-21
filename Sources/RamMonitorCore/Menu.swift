import Foundation

private let rowStyle = " | font=Menlo size=13"
private let columnWidth = 20

/// Builds the SwiftBar output: menu bar line, breakdown, top apps (with «Закрыть» for real apps) and actions.
/// `executablePath` is this binary, called back with `quit <bundleID>`.
public func renderMenu(stats: MemoryStats, pressure: PressureLevel, topApps: [AppUsage], executablePath: String) -> String {
    let totalGB = Int((Double(stats.total) / bytesPerGiB).rounded())
    var lines = [
        "\(formatGB(stats.used)) | sfimage=circle.fill sfcolor=\(pressure.colorHex)",
        "---",
        "Память: \(formatGBNumber(stats.used)) из \(totalGB) GB · \(pressure.label)",
        "---",
        row("Приложения", formatGB(stats.appMemory)),
        row("Сжато", formatGB(stats.compressed)),
        row("Системная", formatGB(stats.wired)),
        row("Кэш файлов", formatGB(stats.cachedFiles)),
        row("Swap", "\(formatGBNumber(stats.swapUsed)) / \(formatGB(stats.swapTotal))"),
        "---",
        "Больше всего едят:",
    ]
    for app in topApps {
        lines.append(row(displayName(app.name), formatGB(app.bytes)))
        if let bundleID = app.bundleID {
            lines.append("--Закрыть | bash=\"\(executablePath)\" param1=quit param2=\(bundleID) terminal=false refresh=true")
        }
    }
    lines += [
        "---",
        "Открыть Мониторинг системы | bash=/usr/bin/open param1=-b param2=com.apple.ActivityMonitor terminal=false",
        "Обновить сейчас | refresh=true",
    ]
    return lines.joined(separator: "\n") + "\n"
}

/// Label padded to a fixed column so values line up in the monospaced font.
private func row(_ label: String, _ value: String) -> String {
    label.padding(toLength: columnWidth, withPad: " ", startingAt: 0) + value + rowStyle
}

/// `|` would end SwiftBar's text part; long names would break the column.
private func displayName(_ name: String) -> String {
    let safe = name.replacingOccurrences(of: "|", with: "¦")
    return safe.count > columnWidth - 1 ? String(safe.prefix(columnWidth - 2)) + "…" : safe
}
