//
//  Hotd0gEngine.swift
//  Jelly
//
//  Swift bridge to the hotd0g sandbox escape (Simon Münch / lostfnm, GPL-3.0).
//  Uses the hardened hotd0g/blobswap shim from Samae (GPL-3.0) that skips the
//  gated Shortcuts control call and works on iOS 15.0 – 27.3.
//

import Foundation
import SwiftUI
import Darwin
import Hotd0gKit

enum Hotd0gError: LocalizedError {
    case unsupportedPath(String)
    case connectionFailed(String?)
    case missingCarrier
    case notReadable(String)
    case notWritable(String)
    case grantFailed(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedPath(let path):
            return "hotd0g does not support \(path)"
        case .connectionFailed(let detail):
            if let detail = detail, !detail.isEmpty { return detail }
            return "The Shortcuts service did not respond"
        case .missingCarrier:
            return "No Files carrier folder has been selected"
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
    let carrierOK: Bool
    let carrierLabel: String?
    let log: [String]
    let failure: Hotd0gError?
}

/// Thread-safe low-level wrapper around the hotd0g blobswap shim.
final class Hotd0gCore: @unchecked Sendable {
    static let roots = [
        "/private/var/mobile/Containers",
        "/private/var/mobile/Media",
        "/private/var/mobile/Library"
    ]

    private let carrierDefaultsKey = "jelly.carrier.v1"
    private let carrierLabelKey = "jelly.carrier.label"
    static let carrierChosenKey = "jelly.carrier.userChosen"

    private let lock = NSRecursiveLock()
    private var connected = false
    private var logLines: [String] = []
    private var carrierPrepared = false
    private var carrierAvailable = false
    private var placeholderCarrierActive = false
    private var carrierLabel: String? = UserDefaults.standard.string(forKey: "jelly.carrier.label")

    private func setCarrierLabelLocked(_ label: String?) {
        carrierLabel = label
        if let label = label {
            UserDefaults.standard.set(label, forKey: carrierLabelKey)
        } else {
            UserDefaults.standard.removeObject(forKey: carrierLabelKey)
        }
    }

    init() {
        _ = prepareCarrierMarker()
    }

    /// Writes the marker file in the app's Documents folder. File sharing is on,
    /// so the folder shows up in Files under "On My iPhone → Jelly", and a
    /// bookmark of this file carries the FileProvider identifier the engine uses
    /// as its carrier — no picker is needed when this works.
    @discardableResult
    func prepareCarrierMarker() -> String {
        let fm = FileManager.default
        let docs = (NSHomeDirectory() as NSString).appendingPathComponent("Documents")
        try? fm.createDirectory(atPath: docs, withIntermediateDirectories: true)
        let marker = (docs as NSString).appendingPathComponent("Jelly.carrier")
        if !fm.fileExists(atPath: marker) {
            fm.createFile(
                atPath: marker,
                contents: Data("Jelly carrier file. Do not delete — Jelly uses it for file access.".utf8)
            )
        }
        return marker
    }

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

    // MARK: - Helpers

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

    private func dictionary(_ value: Any?) -> [String: Any] {
        if let d = value as? [String: Any] { return d }
        if let d = value as? NSDictionary {
            var out: [String: Any] = [:]
            for (key, val) in d {
                if let key = key as? String { out[key] = val }
            }
            return out
        }
        return [:]
    }

    private func flag(_ dictionary: [String: Any], _ key: String) -> Bool {
        if let number = dictionary[key] as? NSNumber { return number.boolValue }
        if let boolean = dictionary[key] as? Bool { return boolean }
        return false
    }

    // MARK: - Carrier

    private func restoreSavedCarrierLocked() -> Bool {
        guard let data = UserDefaults.standard.data(forKey: carrierDefaultsKey) else { return false }
        var stale = false
        guard let url = try? URL(
            resolvingBookmarkData: data,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        ), !stale else {
            UserDefaults.standard.removeObject(forKey: carrierDefaultsKey)
            return false
        }
        let _ = url.startAccessingSecurityScopedResource()
        hd_set_carrier(data)
        let status = dictionary(hd_carrier_status())
        if flag(status, "hasFpid") {
            setCarrierLabelLocked(url.lastPathComponent)
            note("carrier restored: \(url.path)")
            return true
        }
        hd_set_carrier(nil)
        UserDefaults.standard.removeObject(forKey: carrierDefaultsKey)
        return false
    }

    private func discoverCarrierLocked() -> Bool {
        let fm = FileManager.default
        let docs = (NSHomeDirectory() as NSString).appendingPathComponent("Documents")
        let marker = prepareCarrierMarker()

        var candidates = [marker, docs]
        candidates.append("/private/var/mobile/Library/Mobile Documents")
        candidates.append("/private/var/mobile/Library/Mobile Documents/com~apple~CloudDocs")
        if let cloud = fm.url(forUbiquityContainerIdentifier: nil)?.path {
            candidates.append(cloud)
        }

        for path in candidates {
            guard fm.fileExists(atPath: path) else { continue }
            let url = URL(fileURLWithPath: path)
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            var bookmark = try? url.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            if bookmark == nil {
                bookmark = try? url.bookmarkData(
                    options: [.minimalBookmark],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
            }
            guard let data = bookmark else { continue }
            hd_set_carrier(data)
            let status = dictionary(hd_carrier_status())
            if flag(status, "hasFpid") {
                UserDefaults.standard.set(data, forKey: carrierDefaultsKey)
                let label: String
                if path == marker {
                    label = "Jelly.carrier"
                } else if path == docs {
                    label = "Jelly"
                } else {
                    label = (path as NSString).lastPathComponent
                }
                setCarrierLabelLocked(label)
                note("carrier auto: \(path)")
                return true
            }
            hd_set_carrier(nil)
        }
        return false
    }

    private func prepareCarrierLocked() -> Bool {
        if carrierPrepared { return carrierAvailable }
        carrierPrepared = true
        if hd_has_carrier() {
            let status = dictionary(hd_carrier_status())
            if flag(status, "hasFpid") {
                carrierAvailable = true
                return true
            }
            hd_set_carrier(nil)
        }
        if restoreSavedCarrierLocked() {
            carrierAvailable = true
            return true
        }
        if discoverCarrierLocked() {
            carrierAvailable = true
            return true
        }
        carrierAvailable = false
        return false
    }

    /// Adopts a folder picked by the user under "On My iPhone" as the Files carrier.
    func adoptCarrier(_ url: URL) -> (ok: Bool, detail: String) {
        lock.lock()
        defer { lock.unlock() }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        var bookmark: Data?
        var bookmarkError = "unknown error"
        do {
            bookmark = try url.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
        } catch {
            bookmarkError = error.localizedDescription
        }
        if bookmark == nil {
            do {
                bookmark = try url.bookmarkData(
                    options: [.minimalBookmark],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
            } catch {
                bookmarkError = error.localizedDescription
            }
        }
        guard let data = bookmark else {
            note("carrier pick failed for \(url.path): bookmark - \(bookmarkError)")
            return (false, "bookmark failed: \(bookmarkError)")
        }
        hd_set_carrier(data)
        let status = dictionary(hd_carrier_status())
        guard flag(status, "hasFpid") else {
            hd_set_carrier(nil)
            note("carrier pick failed for \(url.path): no FileProvider identifier in bookmark")
            return (false, "no fpid")
        }
        UserDefaults.standard.set(data, forKey: carrierDefaultsKey)
        UserDefaults.standard.set(true, forKey: Hotd0gCore.carrierChosenKey)
        placeholderCarrierActive = false
        setCarrierLabelLocked(url.lastPathComponent)
        carrierPrepared = true
        carrierAvailable = true
        note("carrier selected: \(url.path)")
        return (true, url.lastPathComponent)
    }

    /// Builds a carrier from the app's own bookmark with a placeholder
    /// FileProvider identifier. iOS 18+ sometimes attaches no FileProvider
    /// identifier to the app's own files; siriactionsd accepts the forged
    /// placeholder identifier anyway. The caller only keeps it when a real
    /// folder grant succeeds.
    private func preparePlaceholderCarrierLocked() -> Bool {
        let home = NSHomeDirectory()
        let docs = (home as NSString).appendingPathComponent("Documents")
        _ = prepareCarrierMarker()
        let candidates = [docs, home]
        let placeholderFPID = "fp:/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=/com.apple.FileProvider.LocalStorage//fid=2"
        for path in candidates {
            var base: Data?
            for options in [[], URL.BookmarkCreationOptions.minimalBookmark] {
                if let data = try? URL(fileURLWithPath: path).bookmarkData(
                    options: options,
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                ) {
                    base = data
                    break
                }
            }
            guard let base,
                  let forged = hd_bookmark_set_fpid(base, placeholderFPID) else { continue }
            hd_set_carrier(forged)
            let status = dictionary(hd_carrier_status())
            guard flag(status, "hasFpid") else {
                hd_set_carrier(nil)
                continue
            }
            placeholderCarrierActive = true
            carrierPrepared = true
            carrierAvailable = true
            setCarrierLabelLocked(nil)
            note("placeholder carrier prepared from \(path)")
            return true
        }
        note("placeholder carrier: could not forge the bookmark")
        return false
    }

    // MARK: - Connection & grants

    private func connectIfNeeded() throws {
        if connected { return }
        let result = dictionary(hd_connect())
        guard flag(result, "ok") else {
            let detail = (result["detail"] as? String) ?? "connection failed"
            note("connect failed: \(detail)")
            throw Hotd0gError.connectionFailed(detail)
        }
        connected = true
        note("hotd0g connected")
    }

    private func grantPath(_ path: String) -> (ok: Bool, detail: String) {
        let result = dictionary(hd_grant_path(path))
        if flag(result, "ok") {
            return (true, (result["path"] as? String) ?? path)
        }
        let detail = (result["detail"] as? String)
            ?? (result["stage"] as? String)
            ?? "access was not granted"
        return (false, detail)
    }

    @discardableResult
    func ensureAccess(to rawPath: String, writable: Bool = true) throws -> String {
        lock.lock()
        defer { lock.unlock() }

        let path = Self.canonical(rawPath)
        guard Self.isAllowed(path) else {
            throw Hotd0gError.unsupportedPath(path)
        }
        if access(path, writable ? W_OK : R_OK) == 0 {
            return path
        }

        try connectIfNeeded()
        _ = prepareCarrierLocked()

        let fm = FileManager.default
        var target = path
        while !fm.fileExists(atPath: target) {
            let parent = (target as NSString).deletingLastPathComponent
            if parent == target || !Self.isAllowed(parent) { break }
            target = parent
        }

        var result = grantPath(target)
        var lastDetail = result.detail
        if !result.ok {
            var current = (target as NSString).deletingLastPathComponent
            while Self.isAllowed(current), current != "/" {
                let attempt = grantPath(current)
                if attempt.ok {
                    result = attempt
                    break
                }
                lastDetail = attempt.detail
                let parent = (current as NSString).deletingLastPathComponent
                if parent == current { break }
                current = parent
            }
        }

        if result.ok {
            note("access granted: \(target)")
            return path
        }

        let lower = lastDetail.lowercased()
        note("grant failed for \(target): \(lastDetail)")
        if lower.contains("carrier") || lower.contains("on my iphone") || lower.contains("fpid") {
            throw Hotd0gError.missingCarrier
        }
        if lower.contains("interrupted") || lower.contains("xpc") || lower.contains("no xpc") {
            throw Hotd0gError.connectionFailed(lastDetail)
        }
        throw Hotd0gError.grantFailed(lastDetail)
    }

    // MARK: - File operations

    func readFile(_ rawPath: String) throws -> Data {
        lock.lock()
        defer { lock.unlock() }
        let path = Self.canonical(rawPath)
        let result = dictionary(hd_read_file(path))
        if flag(result, "ok"), let data = result["data"] as? Data {
            return data
        }
        let dir = (path as NSString).deletingLastPathComponent
        _ = try? ensureAccess(to: dir, writable: false)
        let retry = dictionary(hd_read_file(path))
        if flag(retry, "ok"), let data = retry["data"] as? Data {
            return data
        }
        let detail = (retry["detail"] as? String)
            ?? (result["detail"] as? String)
            ?? "read failed"
        throw Hotd0gError.notReadable("\(path): \(detail)")
    }

    func writeFile(_ rawPath: String, data: Data) throws {
        lock.lock()
        defer { lock.unlock() }
        let path = Self.canonical(rawPath)
        let fm = FileManager.default
        let dir = (path as NSString).deletingLastPathComponent

        if !fm.fileExists(atPath: dir) {
            try createDirectoryLocked(dir)
        }
        _ = try? ensureAccess(to: dir, writable: true)

        if fm.fileExists(atPath: path) {
            let result = dictionary(hd_write_file(path, data))
            if flag(result, "ok") { return }
        }

        var fd = open(path, O_CREAT | O_WRONLY | O_TRUNC, 0o644)
        if fd < 0 {
            _ = try? ensureAccess(to: dir, writable: true)
            fd = open(path, O_CREAT | O_WRONLY | O_TRUNC, 0o644)
        }
        guard fd >= 0 else {
            throw Hotd0gError.notWritable("\(path): \(String(cString: strerror(errno)))")
        }
        defer { close(fd) }

        var success = true
        data.withUnsafeBytes { raw in
            guard var pointer = raw.baseAddress else { return }
            var remaining = raw.count
            while remaining > 0 {
                let written = write(fd, pointer, remaining)
                if written <= 0 {
                    success = false
                    break
                }
                remaining -= written
                pointer = pointer.advanced(by: written)
            }
        }
        fsync(fd)
        if !success {
            throw Hotd0gError.notWritable("\(path): write failed")
        }
    }

    private func createDirectoryLocked(_ rawPath: String) throws {
        let path = Self.canonical(rawPath)
        let fm = FileManager.default
        if fm.fileExists(atPath: path) { return }

        var ancestor = path
        while !fm.fileExists(atPath: ancestor) {
            let parent = (ancestor as NSString).deletingLastPathComponent
            if parent == ancestor || !Self.isAllowed(parent) { break }
            ancestor = parent
        }
        if Self.isAllowed(ancestor) {
            _ = try? ensureAccess(to: ancestor, writable: true)
        }
        do {
            try fm.createDirectory(atPath: path, withIntermediateDirectories: true)
        } catch {
            let parent = (path as NSString).deletingLastPathComponent
            _ = try? ensureAccess(to: parent, writable: true)
            try fm.createDirectory(atPath: path, withIntermediateDirectories: true)
        }
    }

    func createDirectory(_ rawPath: String) throws {
        lock.lock()
        defer { lock.unlock() }
        try createDirectoryLocked(rawPath)
    }

    func listDirectory(_ rawPath: String) throws -> [String] {
        lock.lock()
        defer { lock.unlock() }
        let path = Self.canonical(rawPath)
        _ = try? ensureAccess(to: path, writable: false)
        return try FileManager.default.contentsOfDirectory(atPath: path)
    }

    func itemExists(_ rawPath: String) -> Bool {
        FileManager.default.fileExists(atPath: Self.canonical(rawPath))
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
        let dir = (path as NSString).deletingLastPathComponent
        _ = try? ensureAccess(to: dir, writable: true)
        _ = try? ensureAccess(to: path, writable: true)
        try fm.removeItem(atPath: path)
    }

    // MARK: - Activation

    func activate() -> EngineActivationOutcome {
        lock.lock()
        defer { lock.unlock() }
        do {
            _ = prepareCarrierLocked()
            try connectIfNeeded()

            let signing = dictionary(hd_signing_info())
            var identity: [String: String] = [:]
            if let summary = signing["summary"] as? String {
                identity["summary"] = summary
                note("signing: \(summary)")
            }
            if let appID = signing["applicationIdentifier"] as? String { identity["applicationIdentifier"] = appID }
            let bundleMismatch = flag(signing, "bundleMismatch")
                || (signing["summary"] as? String)?.contains("bundleMatch=NO") == true

            var libraryOK = false
            var containersOK = false
            var lastFailure: Hotd0gError?

            func probe() {
                libraryOK = false
                containersOK = false
                do {
                    _ = try ensureAccess(to: "/private/var/mobile/Library", writable: true)
                    libraryOK = true
                    note("Library access granted")
                } catch {
                    note("Library access failed: \(error.localizedDescription)")
                    lastFailure = (error as? Hotd0gError) ?? .grantFailed(error.localizedDescription)
                }
                do {
                    _ = try ensureAccess(to: "/private/var/mobile/Containers/Data/Application", writable: true)
                    containersOK = true
                    note("Containers access granted")
                } catch {
                    note("Containers access failed: \(error.localizedDescription)")
                    lastFailure = (error as? Hotd0gError) ?? .grantFailed(error.localizedDescription)
                }
            }

            probe()

            // The Shortcuts service can restart after an interrupted
            // connection; one quick retry recovers that transient failure.
            if !(libraryOK || containersOK), !bundleMismatch, isTransientFailure(lastFailure) {
                usleep(350_000)
                note("retrying after a transient failure")
                probe()
            }

            // iOS 18+ sometimes attaches no FileProvider identifier to the
            // app's own Documents bookmark. A placeholder carrier works when
            // the system has no real one; keep it only if it really opens the
            // protected folders.
            if !(libraryOK || containersOK), !bundleMismatch, needsPlaceholderCarrier(lastFailure) {
                if preparePlaceholderCarrierLocked() {
                    usleep(150_000)
                    probe()
                    if !(libraryOK || containersOK) {
                        note("placeholder carrier did not open the folders")
                        placeholderCarrierActive = false
                        hd_set_carrier(nil)
                        carrierAvailable = false
                        carrierPrepared = false
                    }
                }
            }

            let ok = libraryOK || containersOK
            let failure: Hotd0gError?
            if ok {
                failure = nil
            } else if let lastFailure {
                failure = lastFailure
            } else if carrierAvailable {
                failure = .grantFailed("No supported path could be opened")
            } else {
                failure = .missingCarrier
            }
            return EngineActivationOutcome(
                ok: ok,
                identity: identity,
                libraryOK: libraryOK,
                containersOK: containersOK,
                carrierOK: carrierAvailable || placeholderCarrierActive,
                carrierLabel: carrierLabel,
                log: logLines,
                failure: failure
            )
        } catch {
            let failure = (error as? Hotd0gError) ?? .connectionFailed(nil)
            note("Activation failed: \(error.localizedDescription)")
            return EngineActivationOutcome(
                ok: false,
                identity: [:],
                libraryOK: false,
                containersOK: false,
                carrierOK: carrierAvailable || placeholderCarrierActive,
                carrierLabel: carrierLabel,
                log: logLines,
                failure: failure
            )
        }
    }

    private func isTransientFailure(_ failure: Hotd0gError?) -> Bool {
        guard let failure else { return false }
        let lower = failure.localizedDescription.lowercased()
        return lower.contains("interrupted")
            || lower.contains("invalidated")
            || lower.contains("no reply")
            || lower.contains("timed out")
            || lower.contains("not responding")
            || lower.contains("4097")
    }

    private func needsPlaceholderCarrier(_ failure: Hotd0gError?) -> Bool {
        guard !placeholderCarrierActive, let failure else { return false }
        if case .missingCarrier = failure { return true }
        let lower = failure.localizedDescription.lowercased()
        if lower.contains("4097")
            || lower.contains("interrupted")
            || lower.contains("no reply")
            || lower.contains("timed out")
            || lower.contains("not responding") {
            return false
        }
        return true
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
    @Published private(set) var carrierOK = false
    @Published private(set) var carrierChosen = UserDefaults.standard.bool(forKey: Hotd0gCore.carrierChosenKey)
    @Published private(set) var carrierLabel: String?
    @Published private(set) var log: [String] = []
    @Published private(set) var lastErrorDetail: String?

    let core = Hotd0gCore()

    private static let activationFlagKey = "jelly.engine.activationInProgress"

    init() {
        if UserDefaults.standard.bool(forKey: Self.activationFlagKey) {
            UserDefaults.standard.set(false, forKey: Self.activationFlagKey)
            phase = .failed("crashed")
        }
    }

    var isActive: Bool { phase == .active }
    var isWorking: Bool { phase == .working }

    var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    /// hotd0g supports iOS 15.0 – 27.3. Running it on a newer iOS (27.4+, 28
    /// betas) or an iPad can crash the process, so refuse early instead.
    var isSupported: Bool {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        if version.majorVersion >= 15 && version.majorVersion <= 26 { return true }
        if version.majorVersion == 27 && version.minorVersion <= 3 { return true }
        return false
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
        if isSimulator {
            phase = .failed("simulator")
            return
        }
        if isPad {
            phase = .failed("ipad")
            return
        }
        guard isSupported else {
            phase = .failed("unsupported")
            return
        }
        phase = .working
        UserDefaults.standard.set(true, forKey: Self.activationFlagKey)
        let core = self.core
        Task {
            let outcome = await Task.detached(priority: .userInitiated) { core.activate() }.value
            self.apply(outcome)
        }
    }

    /// Adopts the folder the user picked under "On My iPhone", then retries activation.
    func setCarrierFolder(_ url: URL) {
        guard !isWorking else { return }
        phase = .working
        let core = self.core
        Task {
            let result = await Task.detached(priority: .userInitiated) { core.adoptCarrier(url) }.value
            self.log = core.log
            if result.ok {
                self.carrierChosen = true
                self.phase = .idle
                self.activate()
            } else {
                self.lastErrorDetail = result.detail
                self.phase = .failed("carrier_pick")
            }
        }
    }

    private func apply(_ outcome: EngineActivationOutcome) {
        UserDefaults.standard.set(false, forKey: Self.activationFlagKey)
        identity = outcome.identity
        libraryOK = outcome.libraryOK
        containersOK = outcome.containersOK
        carrierOK = outcome.carrierOK
        carrierChosen = outcome.carrierOK
        carrierLabel = outcome.carrierLabel
        log = outcome.log
        if outcome.ok {
            phase = .active
            lastErrorDetail = nil
            return
        }
        lastErrorDetail = outcome.failure?.localizedDescription
        if outcome.identity["summary"]?.contains("bundleMatch=NO") == true {
            phase = .failed("signing")
            return
        }
        if let failure = outcome.failure {
            switch failure {
            case .missingCarrier:
                phase = .failed("carrier")
            case .connectionFailed(let detail):
                if let detail = detail, detail.contains("4097") {
                    phase = .failed("signing")
                } else if let summary = identity["summary"], summary.contains("bundleMatch=NO") {
                    phase = .failed("signing")
                } else {
                    phase = .failed("siri")
                }
            case .grantFailed(let detail):
                let lower = detail.lowercased()
                if lower.contains("carrier") || lower.contains("fpid") || lower.contains("fileprovider") {
                    phase = .failed("carrier")
                } else if detail.contains("4097") {
                    phase = .failed("signing")
                } else {
                    phase = .failed("generic")
                }
            default:
                phase = .failed("generic")
            }
        } else {
            phase = .failed("generic")
        }
    }
}
