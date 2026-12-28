//
//  Hotd0gEngine.swift
//  Jelly
//
//  Swift bridge to the hotd0g sandbox escape (Simon Münch / lostfnm, GPL-3.0).
//  hotd0g needs no pairing file and works on iOS 15.0 – 27.3.
//

import Foundation
import SwiftUI
import Hotd0gKit

enum Hotd0gError: LocalizedError {
    case unsupportedPath(String)
    case connectionFailed
    case missingCarrier
    case notReadable(String)
    case notWritable(String)
    case grantFailed(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedPath(let path):
            return "hotd0g does not support \(path)"
        case .connectionFailed:
            return "The Shortcuts service did not respond"
        case .missingCarrier:
            return "No iCloud Drive carrier bookmark"
        case .notReadable(let path):
            return "\(path) is not readable"
        case .notWritable(let path):
            return "\(path) is read-only"
        case .grantFailed(let reason):
            return reason
        }
    }
}

struct EngineActivationOutcome {
    let ok: Bool
    let identity: [String: String]
    let libraryOK: Bool
    let containersOK: Bool
    let log: [String]
    let failure: Hotd0gError?
}

/// Thread-safe low-level wrapper around the hotd0g C shim.
final class Hotd0gCore: @unchecked Sendable {
    static let roots = [
        "/private/var/mobile/Containers",
        "/private/var/mobile/Media",
        "/private/var/mobile/Library"
    ]

    private let lock = NSRecursiveLock()
    private var connected = false
    private var grantedPaths = Set<String>()
    private var logLines: [String] = []

    var log: [String] {
        lock.lock()
        defer { lock.unlock() }
        return logLines
    }

    private func note(_ line: String) {
        logLines.append(line)
        if logLines.count > 120 {
            logLines.removeFirst(logLines.count - 120)
        }
    }

    // MARK: - Paths

    static func canonical(_ path: String) -> String {
        var p = URL(fileURLWithPath: path).standardizedFileURL.path
        if p.hasPrefix("/var/") {
            p = "/private" + p
        }
        return p
    }

    static func isAllowed(_ path: String) -> Bool {
        roots.contains { path == $0 || path.hasPrefix($0 + "/") }
    }

    // MARK: - Status

    private func status(_ path: String) -> [String: Any] {
        (hd_status(path) as? [String: Any]) ?? [:]
    }

    private func flag(_ dictionary: [String: Any], _ key: String) -> Bool {
        if let number = dictionary[key] as? NSNumber { return number.boolValue }
        if let boolean = dictionary[key] as? Bool { return boolean }
        return false
    }

    func hasAccess(_ rawPath: String, writable: Bool) -> Bool {
        let path = Self.canonical(rawPath)
        let state = status(path)
        guard flag(state, "exists") else { return false }
        let isDirectory = flag(state, "isDir")
        let readable = flag(state, "readable") || (isDirectory && flag(state, "listable"))
        guard readable else { return false }
        return !writable || flag(state, "writable")
    }

    // MARK: - Connection

    private func connectIfNeeded() throws {
        if connected { return }
        let result = (hd_connect() as? [String: Any]) ?? [:]
        guard flag(result, "ok") else {
            throw Hotd0gError.connectionFailed
        }
        connected = true
        note("hotd0g connected")
    }

    // MARK: - Access

    /// Makes sure the calling process can read (and optionally write) a path
    /// inside the hotd0g roots, granting sandbox extensions through the
    /// PhotosFileProvider, bookmark or inode routes.
    @discardableResult
    func ensureAccess(to rawPath: String, writable: Bool = true) throws -> String {
        lock.lock()
        defer { lock.unlock() }

        let path = Self.canonical(rawPath)
        guard Self.isAllowed(path) else {
            throw Hotd0gError.unsupportedPath(path)
        }
        if hasAccess(path, writable: writable) {
            return path
        }
        if grantedPaths.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) {
            if hasAccess(path, writable: writable) || !flag(status(path), "exists") {
                return path
            }
        }

        try connectIfNeeded()

        var candidates: [String] = []
        var current = path
        while Self.isAllowed(current) && !candidates.contains(current) {
            candidates.append(current)
            let parent = (current as NSString).deletingLastPathComponent
            if parent == current || !Self.isAllowed(parent) { break }
            current = parent
        }

        var lastReason = "The system service refused the request"
        for candidate in candidates {
            if hasAccess(path, writable: writable) {
                return path
            }
            let exists = flag(status(candidate), "exists")

            let photos = (hd_photos_grant(candidate) as? [String: Any]) ?? [:]
            if flag(photos, "ok"),
               hasAccess(path, writable: writable) || !flag(status(path), "exists") {
                grantedPaths.insert(candidate)
                note("access granted (photos): \(candidate)")
                return path
            }
            if let error = photos["error"] as? String, !error.isEmpty {
                lastReason = error
            }

            if exists {
                let bookmark = (hd_grant(candidate) as? [String: Any]) ?? [:]
                if flag(bookmark, "ok"),
                   hasAccess(path, writable: writable) || !flag(status(path), "exists") {
                    grantedPaths.insert(candidate)
                    note("access granted (bookmark): \(candidate)")
                    return path
                }
                if let error = bookmark["error"] as? String, !error.isEmpty {
                    lastReason = error
                }

                let fid = (hd_fid_grant(candidate) as? [String: Any]) ?? [:]
                if flag(fid, "ok"),
                   hasAccess(path, writable: writable) || !flag(status(path), "exists") {
                    grantedPaths.insert(candidate)
                    note("access granted (inode): \(candidate)")
                    return path
                }
                if let detail = fid["detail"] as? String, !detail.isEmpty {
                    lastReason = detail
                }
            }
        }

        let state = status(path)
        if flag(state, "exists") {
            let isDirectory = flag(state, "isDir")
            let readable = flag(state, "readable") || (isDirectory && flag(state, "listable"))
            if !readable { throw Hotd0gError.notReadable(path) }
            if writable && !flag(state, "writable") { throw Hotd0gError.notWritable(path) }
        }

        let lower = lastReason.lowercased()
        if lower.contains("no carrier") || lower.contains("carrier bookmark") {
            throw Hotd0gError.missingCarrier
        }
        throw Hotd0gError.grantFailed(lastReason)
    }

    // MARK: - File operations

    func readFile(_ rawPath: String) throws -> Data {
        lock.lock()
        defer { lock.unlock() }
        let path = try ensureAccess(to: rawPath, writable: false)
        return try Data(contentsOf: URL(fileURLWithPath: path))
    }

    func writeFile(_ rawPath: String, data: Data) throws {
        lock.lock()
        defer { lock.unlock() }
        let path = Self.canonical(rawPath)
        let parent = (path as NSString).deletingLastPathComponent
        let fm = FileManager.default

        _ = try ensureAccess(to: parent, writable: true)
        if !fm.fileExists(atPath: parent) {
            try fm.createDirectory(atPath: parent, withIntermediateDirectories: true)
        }
        if fm.fileExists(atPath: path) {
            do {
                try data.write(to: URL(fileURLWithPath: path), options: [])
                return
            } catch {
                _ = try? ensureAccess(to: path, writable: true)
                try data.write(to: URL(fileURLWithPath: path), options: [])
                return
            }
        }
        if !fm.createFile(atPath: path, contents: data) {
            _ = try? ensureAccess(to: path, writable: true)
            if !fm.createFile(atPath: path, contents: data) {
                throw Hotd0gError.notWritable(path)
            }
        } else {
            // Make the freshly created file known to the engine as well.
            _ = try? ensureAccess(to: path, writable: true)
        }
    }

    func createDirectory(_ rawPath: String) throws {
        lock.lock()
        defer { lock.unlock() }
        let path = Self.canonical(rawPath)
        let fm = FileManager.default
        if fm.fileExists(atPath: path) { return }
        let parent = (path as NSString).deletingLastPathComponent
        _ = try ensureAccess(to: parent, writable: true)
        try fm.createDirectory(atPath: path, withIntermediateDirectories: true)
    }

    func listDirectory(_ rawPath: String) throws -> [String] {
        lock.lock()
        defer { lock.unlock() }
        let path = try ensureAccess(to: rawPath, writable: false)
        return try FileManager.default.contentsOfDirectory(atPath: path)
    }

    func itemExists(_ rawPath: String) -> Bool {
        let path = Self.canonical(rawPath)
        return FileManager.default.fileExists(atPath: path)
    }

    func isDirectory(_ rawPath: String) -> Bool {
        var isDir: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: Self.canonical(rawPath), isDirectory: &isDir)
        return exists && isDir.boolValue
    }

    func removeItem(_ rawPath: String) throws {
        lock.lock()
        defer { lock.unlock() }
        let path = Self.canonical(rawPath)
        let fm = FileManager.default
        guard fm.fileExists(atPath: path) else { return }
        _ = try ensureAccess(to: path, writable: true)
        do {
            try fm.removeItem(atPath: path)
        } catch {
            _ = try? ensureAccess(to: path, writable: true)
            try fm.removeItem(atPath: path)
        }
    }

    // MARK: - Activation

    func activate() -> EngineActivationOutcome {
        lock.lock()
        defer { lock.unlock() }
        do {
            try connectIfNeeded()
            let rawIdentity = (hd_identity() as? [String: Any]) ?? [:]
            var identity: [String: String] = [:]
            for (key, value) in rawIdentity {
                identity["\(key)"] = "\(value)"
            }

            var libraryOK = false
            var containersOK = false
            do {
                _ = try ensureAccess(to: "/private/var/mobile/Library", writable: true)
                libraryOK = true
                note("Library access granted")
            } catch {
                note("Library access failed: \(error.localizedDescription)")
            }
            do {
                _ = try ensureAccess(to: "/private/var/mobile/Containers/Data/Application", writable: true)
                containersOK = true
                note("Containers access granted")
            } catch {
                note("Containers access failed: \(error.localizedDescription)")
            }

            let ok = libraryOK || containersOK
            return EngineActivationOutcome(
                ok: ok,
                identity: identity,
                libraryOK: libraryOK,
                containersOK: containersOK,
                log: logLines,
                failure: ok ? nil : .grantFailed("No supported path could be opened")
            )
        } catch {
            let failure = (error as? Hotd0gError) ?? .connectionFailed
            note("Activation failed: \(error.localizedDescription)")
            return EngineActivationOutcome(
                ok: false,
                identity: [:],
                libraryOK: false,
                containersOK: false,
                log: logLines,
                failure: failure
            )
        }
    }
}

@MainActor
final class Hotd0gEngine: ObservableObject {
    enum Phase: Equatable {
        case idle
        case working
        case active
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var identity: [String: String] = [:]
    @Published private(set) var libraryOK = false
    @Published private(set) var containersOK = false
    @Published private(set) var log: [String] = []
    @Published private(set) var lastErrorDetail: String?

    let core = Hotd0gCore()

    var isActive: Bool { phase == .active }
    var isWorking: Bool { phase == .working }

    var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    var isSupported: Bool {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return (15...27).contains(version.majorVersion)
    }

    var osVersionText: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return version.patchVersion > 0
            ? "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
            : "\(version.majorVersion).\(version.minorVersion)"
    }

    var deviceModel: String {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { raw in
            let bytes = raw.prefix { $0 != 0 }
            return String(decoding: bytes, as: UTF8.self)
        }
    }

    var statusKey: String {
        switch phase {
        case .active: return "engine_status_active"
        case .idle: return "engine_status_idle"
        case .working: return "engine_status_working"
        case .failed: return "engine_status_failed"
        }
    }

    var failureKey: String? {
        if case .failed(let code) = phase { return code }
        return nil
    }

    func activate() {
        guard !isWorking else { return }
        guard isSupported else {
            phase = .failed("unsupported")
            return
        }
        if isSimulator {
            phase = .failed("simulator")
            return
        }
        phase = .working
        let core = self.core
        Task {
            let outcome = await Task.detached(priority: .userInitiated) { core.activate() }.value
            self.apply(outcome)
        }
    }

    private func apply(_ outcome: EngineActivationOutcome) {
        identity = outcome.identity
        libraryOK = outcome.libraryOK
        containersOK = outcome.containersOK
        log = outcome.log
        if outcome.ok {
            phase = .active
            lastErrorDetail = nil
            return
        }
        lastErrorDetail = outcome.failure?.localizedDescription
        if let failure = outcome.failure {
            switch failure {
            case .missingCarrier:
                phase = .failed("no_carrier")
            case .connectionFailed:
                phase = .failed("siri")
            default:
                phase = .failed("generic")
            }
        } else {
            phase = .failed("generic")
        }
    }
}
