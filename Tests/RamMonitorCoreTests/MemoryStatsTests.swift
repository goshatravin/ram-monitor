import Testing
@testable import RamMonitorCore

@Test func memoryStatsFromPages() {
    let s = MemoryStats(pageSize: 16384, internalPages: 1000, externalPages: 500,
                        purgeablePages: 100, wiredPages: 200, compressorPages: 300,
                        total: 16 * GiB, swapUsed: GiB, swapTotal: 3 * GiB)
    #expect(s.appMemory == 900 * 16384)
    #expect(s.cachedFiles == 600 * 16384)
    #expect(s.wired == 200 * 16384)
    #expect(s.compressed == 300 * 16384)
    #expect(s.used == (900 + 200 + 300) * 16384)
    #expect(s.total == 16 * GiB)
    #expect(s.swapUsed == GiB)
    #expect(s.swapTotal == 3 * GiB)
}

@Test func purgeableLargerThanInternalDoesNotUnderflow() {
    let s = MemoryStats(pageSize: 16384, internalPages: 10, externalPages: 0, purgeablePages: 50,
                        wiredPages: 0, compressorPages: 0, total: 0, swapUsed: 0, swapTotal: 0)
    #expect(s.appMemory == 0)
}

@Test func readersReturnPlausibleValues() throws {
    let s = try #require(readMemoryStats())
    #expect(s.total > 0)
    #expect(s.used > 0 && s.used <= s.total)
    _ = readPressureLevel()
}
