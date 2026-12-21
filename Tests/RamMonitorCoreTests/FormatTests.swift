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
    #expect(PressureLevel.normal.label == "Нормально")
    #expect(PressureLevel.warning.label == "Повышенная")
    #expect(PressureLevel.critical.label == "Критическая")
    #expect(PressureLevel.unknown.label == "Неизвестно")
    #expect(PressureLevel.normal.colorHex == "#34C759")
    #expect(PressureLevel.warning.colorHex == "#FFCC00")
    #expect(PressureLevel.critical.colorHex == "#FF3B30")
    #expect(PressureLevel.unknown.colorHex == "#8E8E93")
}
