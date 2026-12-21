import Darwin

/// System memory split the way Activity Monitor shows it. All values in bytes.
public struct MemoryStats: Equatable, Sendable {
    public let total: UInt64
    public let appMemory: UInt64
    public let wired: UInt64
    public let compressed: UInt64
    public let cachedFiles: UInt64
    public let swapUsed: UInt64
    public let swapTotal: UInt64

    /// Activity Monitor's "Memory Used": app memory + wired + compressed.
    public var used: UInt64 { appMemory + wired + compressed }

    public init(pageSize: UInt64, internalPages: UInt64, externalPages: UInt64, purgeablePages: UInt64,
                wiredPages: UInt64, compressorPages: UInt64, total: UInt64, swapUsed: UInt64, swapTotal: UInt64) {
        // Purgeable pages count as cache, not app memory (as Activity Monitor does).
        let appPages = internalPages > purgeablePages ? internalPages - purgeablePages : 0
        self.appMemory = appPages * pageSize
        self.cachedFiles = (externalPages + purgeablePages) * pageSize
        self.wired = wiredPages * pageSize
        self.compressed = compressorPages * pageSize
        self.total = total
        self.swapUsed = swapUsed
        self.swapTotal = swapTotal
    }
}

/// Reads a fixed-size value with `sysctlbyname`; nil on failure.
func sysctlValue<T>(_ name: String, as _: T.Type) -> T? {
    var size = MemoryLayout<T>.size
    let pointer = UnsafeMutablePointer<T>.allocate(capacity: 1)
    defer { pointer.deallocate() }
    guard sysctlbyname(name, pointer, &size, nil, 0) == 0, size == MemoryLayout<T>.size else { return nil }
    return pointer.pointee
}

public func readMemoryStats() -> MemoryStats? {
    var info = vm_statistics64()
    var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
        }
    }
    guard result == KERN_SUCCESS,
          let total = sysctlValue("hw.memsize", as: UInt64.self),
          let pageSize = sysctlValue("hw.pagesize", as: Int64.self) else { return nil }
    let swap = sysctlValue("vm.swapusage", as: xsw_usage.self)
    return MemoryStats(
        pageSize: UInt64(pageSize),
        internalPages: UInt64(info.internal_page_count),
        externalPages: UInt64(info.external_page_count),
        purgeablePages: UInt64(info.purgeable_count),
        wiredPages: UInt64(info.wire_count),
        compressorPages: UInt64(info.compressor_page_count),
        total: total,
        swapUsed: swap?.xsu_used ?? 0,
        swapTotal: swap?.xsu_total ?? 0
    )
}

public func readPressureLevel() -> PressureLevel {
    PressureLevel(sysctlValue: sysctlValue("kern.memorystatus_vm_pressure_level", as: Int32.self))
}
