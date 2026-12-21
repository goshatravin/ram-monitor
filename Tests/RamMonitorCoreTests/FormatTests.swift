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
    #expect(PressureLevel.normal.label == "Normal")
    #expect(PressureLevel.warning.label == "Warning")
    #expect(PressureLevel.critical.label == "Critical")
    #expect(PressureLevel.unknown.label == "Unknown")
    #expect(PressureLevel.normal.emoji == "🙂")
    #expect(PressureLevel.warning.emoji == "😬")
    #expect(PressureLevel.critical.emoji == "🥵")
    #expect(PressureLevel.unknown.emoji == "🤔")
}
