import Darwin
import Foundation

/// One running process: its executable and its physical footprint (as Activity Monitor counts memory).
public struct ProcessSample: Equatable, Sendable {
    public let executablePath: String
    public let footprint: UInt64
    /// Executable of the app macOS holds responsible for this process (as Activity Monitor groups them).
    public let responsiblePath: String?

    public init(executablePath: String, footprint: UInt64, responsiblePath: String? = nil) {
        self.executablePath = executablePath
        self.footprint = footprint
        self.responsiblePath = responsiblePath
    }
}

/// Memory of one app with all its helper processes. `bundleID` is nil for processes outside an `.app`.
public struct AppUsage: Equatable, Sendable {
    public let name: String
    public let bundleID: String?
    public let bytes: UInt64

    public init(name: String, bundleID: String?, bytes: UInt64) {
        self.name = name
        self.bundleID = bundleID
        self.bytes = bytes
    }
}

/// The outermost `.app` bundle containing the executable, so helpers nested inside count toward their app.
public func outermostAppPath(_ executablePath: String) -> String? {
    guard let range = executablePath.range(of: ".app/") else { return nil }
    return String(executablePath[..<range.lowerBound]) + ".app"
}

/// Sums footprints per app (outermost `.app`), or per executable name for processes outside any app.
/// XPC services (e.g. WebKit web content) count toward the app responsible for them; command-line
/// tools do not, so a terminal never shows up holding everything launched from it.
/// Sorted by memory, largest first; groups with no memory are dropped.
public func groupByApp(_ samples: [ProcessSample], appInfo: (String) -> (name: String, bundleID: String?)) -> [AppUsage] {
    var totals: [String: UInt64] = [:]
    for sample in samples {
        let xpcOwner = sample.executablePath.contains(".xpc/") ? sample.responsiblePath.flatMap(outermostAppPath) : nil
        let key = outermostAppPath(sample.executablePath) ?? xpcOwner ?? (sample.executablePath as NSString).lastPathComponent
        totals[key, default: 0] += sample.footprint
    }
    return totals
        .filter { $0.value > 0 }
        .map { key, bytes in
            if key.hasSuffix(".app") {
                let info = appInfo(key)
                // Finder, Dock, loginwindow…: part of the system, never offered for quitting.
                let isSystem = key.hasPrefix("/System/Library/CoreServices/")
                return AppUsage(name: info.name, bundleID: isSystem ? nil : info.bundleID, bytes: bytes)
            }
            return AppUsage(name: key, bundleID: nil, bytes: bytes)
        }
        .sorted { ($0.bytes, $1.name) > ($1.bytes, $0.name) }
}

/// Every process this user can read; processes we cannot inspect (other users, already exited) are skipped.
public func readProcessSamples() -> [ProcessSample] {
    let capacity = Int(proc_listallpids(nil, 0)) + 64
    var pids = [pid_t](repeating: 0, count: capacity)
    let count = Int(proc_listallpids(&pids, Int32(capacity * MemoryLayout<pid_t>.size)))
    guard count > 0 else { return [] }

    var pathBuffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
    func path(of pid: pid_t) -> String? {
        let length = Int(proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count)))
        guard length > 0 else { return nil }
        return String(decoding: pathBuffer.prefix(length).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
    let responsibleFor = responsiblePidFunction()
    var samples: [ProcessSample] = []
    for pid in pids.prefix(count) where pid > 0 {
        guard let executablePath = path(of: pid) else { continue }
        var usage = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &usage) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
            }
        }
        guard result == 0, usage.ri_phys_footprint > 0 else { continue }
        var responsiblePath: String?
        if executablePath.contains(".xpc/"), let responsibleFor, case let owner = responsibleFor(pid), owner > 0, owner != pid {
            responsiblePath = path(of: owner)
        }
        samples.append(ProcessSample(executablePath: executablePath, footprint: usage.ri_phys_footprint,
                                     responsiblePath: responsiblePath))
    }
    return samples
}

/// `responsibility_get_pid_responsible_for_pid` — private libsystem call Activity Monitor relies on.
/// Looked up at runtime; when it's missing, XPC services just group by their own name.
private func responsiblePidFunction() -> (@convention(c) (pid_t) -> pid_t)? {
    guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") else { return nil }
    return unsafeBitCast(symbol, to: (@convention(c) (pid_t) -> pid_t).self)
}

/// Display name and bundle identifier of an `.app`; falls back to the file name.
public func appInfo(atAppPath path: String) -> (name: String, bundleID: String?) {
    let fallback = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
    guard let bundle = Bundle(path: path) else { return (fallback, nil) }
    let name = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
        ?? fallback
    return (name, bundle.bundleIdentifier)
}
