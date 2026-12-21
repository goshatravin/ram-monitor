import Foundation

let bytesPerGiB = Double(1 << 30)

/// `12.7 GB` — bytes / 1024³, one decimal, dot separator.
public func formatGB(_ bytes: UInt64) -> String {
    "\(formatGBNumber(bytes)) GB"
}

/// `12.7` — the number part of `formatGB`.
func formatGBNumber(_ bytes: UInt64) -> String {
    String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), Double(bytes) / bytesPerGiB)
}

/// Memory pressure as macOS reports it (`kern.memorystatus_vm_pressure_level`).
public enum PressureLevel: Equatable, Sendable {
    case normal, warning, critical, unknown

    public init(sysctlValue: Int32?) {
        switch sysctlValue {
        case 1: self = .normal
        case 2: self = .warning
        case 4: self = .critical
        default: self = .unknown
        }
    }

    public var label: String {
        switch self {
        case .normal: "Нормально"
        case .warning: "Повышенная"
        case .critical: "Критическая"
        case .unknown: "Неизвестно"
        }
    }

    /// Colored dot for the menu bar; emoji keep their color where SwiftBar would tint a symbol white.
    public var emoji: String {
        switch self {
        case .normal: "🟢"
        case .warning: "🟡"
        case .critical: "🔴"
        case .unknown: "⚪"
        }
    }
}
