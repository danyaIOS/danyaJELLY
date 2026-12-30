//
//  PasscodeStore.swift
//  Jelly
//
//  Passcode theme catalog (Cowabunga explore repo), local theme vault,
//  .passthm import and installer that backs up and replaces TelephonyUI key
//  images through the hotd0g engine.
//

import Foundation
import UIKit
import SwiftUI
import ImageIO
import ZIPFoundation

struct PasscodeTheme: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var author: String?
    var summary: String?
    var archiveFile: String
    var previewFile: String?
    var keyFiles: [String: String]
    var importedAt: Date
    var isImported: Bool
    /// Custom themes built from a photo keep the picture itself so the
    /// interactive preview can show it as the lockscreen background.
    var backgroundFile: String? = nil
    /// Whether the custom theme's keys are photo slices (true) or the whole
    /// picture on every key (false).
    var slicedKeys: Bool? = nil
}

struct PasscodeGuide: Identifiable {
    let id = UUID()
    let name: String
    let files: Int
}

struct PasscodeCatalogItem: Identifiable, Equatable {
    let id: String
    let name: String
    let summary: String
    let creator: String
    let fileURL: URL
    let previewURL: URL?
}

@MainActor
final class PasscodeCatalogStore: ObservableObject {
    @Published private(set) var items: [PasscodeCatalogItem] = []
    @Published private(set) var isRefreshing = false
    @Published private(set) var isOfflineCopy = false
    private var started = false

    private static let base = "https://raw.githubusercontent.com/leminlimez/Cowabunga-explore-repo/main/"
    private static let remote = URL(string: "https://raw.githubusercontent.com/leminlimez/Cowabunga-explore-repo/main/passcode-themes.json")!

    func loadIfNeeded() {
        guard !started else { return }
        started = true
        items = Self.bundled()
        refresh()
    }

    func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true
        Task {
            var remoteItems: [PasscodeCatalogItem]?
            var request = URLRequest(url: Self.remote)
            request.timeoutInterval = 20
            request.cachePolicy = .reloadIgnoringLocalCacheData
            if let (data, response) = try? await URLSession.shared.data(for: request),
               let http = response as? HTTPURLResponse,
               (200..<300).contains(http.statusCode) {
                let parsed = Self.parse(data)
                if !parsed.isEmpty { remoteItems = parsed }
            }
            if let remoteItems {
                items = remoteItems
                isOfflineCopy = false
            } else {
                if items.isEmpty { items = Self.bundled() }
                isOfflineCopy = true
            }
            isRefreshing = false
        }
    }

    private static func bundled() -> [PasscodeCatalogItem] {
        let url = Bundle.main.url(forResource: "passcode", withExtension: "json", subdirectory: "Catalog")
            ?? Bundle.main.url(forResource: "passcode", withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url) else { return [] }
        return parse(data)
    }

    private static func parse(_ data: Data) -> [PasscodeCatalogItem] {
        guard let entries = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        var result: [PasscodeCatalogItem] = []
        var seen = Set<String>()
        for entry in entries {
            guard let name = entry["name"] as? String, !name.isEmpty else { continue }
            guard let path = entry["url"] as? String, let fileURL = resolve(path, base: base) else { continue }
            let previewURL = (entry["preview"] as? String).flatMap { resolve($0, base: base) }
            let summary = (entry["description"] as? String) ?? ""
            var creatorParts: [String] = []
            if let contact = entry["contact"] as? [String: Any] {
                for key in contact.keys.sorted() {
                    if let value = contact[key] as? String {
                        creatorParts.append("\(key): \(value)")
                    }
                }
            }
            var id = name
            if seen.contains(id) { id += "-\(result.count)" }
            seen.insert(id)
            result.append(
                PasscodeCatalogItem(
                    id: id,
                    name: name,
                    summary: summary,
                    creator: creatorParts.joined(separator: ", "),
                    fileURL: fileURL,
                    previewURL: previewURL
                )
            )
        }
        return result
    }

    private static func resolve(_ path: String, base: String) -> URL? {
        if path.lowercased().hasPrefix("http://") || path.lowercased().hasPrefix("https://") {
            return URL(string: path)
        }
        let encoded = path.split(separator: "/").map { part -> String in
            let text = String(part)
            return text.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? text
        }.joined(separator: "/")
        return URL(string: encoded, relativeTo: URL(string: base))?.absoluteURL
    }
}

// MARK: - Preview images

@MainActor
final class PasscodeImageLoader {
    static let shared = PasscodeImageLoader()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 48
        cache.totalCostLimit = 96 * 1024 * 1024
    }

    func cached(for url: URL, maxPixel: CGFloat) -> UIImage? {
        cache.object(forKey: key(url, maxPixel) as NSString)
    }

    func image(for url: URL, maxPixel: CGFloat) async -> UIImage? {
        let keyString = key(url, maxPixel)
        if let cached = cache.object(forKey: keyString as NSString) { return cached }
        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              !data.isEmpty else { return nil }
        let image = await Task.detached(priority: .utility) { () -> UIImage? in
            if let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) {
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixel
                ]
                if let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                    return UIImage(cgImage: cg)
                }
            }
            return UIImage(data: data)
        }.value
        if let image {
            let cost = Int(image.size.width * image.scale * image.size.height * image.scale * 4)
            cache.setObject(image, forKey: keyString as NSString, cost: max(cost, 1))
        }
        return image
    }

    private func key(_ url: URL, _ maxPixel: CGFloat) -> String {
        "\(url.absoluteString)|\(Int(maxPixel))"
    }
}

@MainActor
final class PasscodeImageCache {
    private let cache = NSCache<NSString, UIImage>()

    func image(named name: String, in directory: URL) -> UIImage? {
        // Themes share file names (preview.png, key-1.png …), so the cache key
        // must include the theme's own folder.
        let key = directory.appendingPathComponent(name).path as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let image = UIImage(contentsOfFile: directory.appendingPathComponent(name).path) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    func clear() {
        cache.removeAllObjects()
    }
}

// MARK: - Installer

enum PasscodeInstallError: LocalizedError {
    case notArchive
    case noKeyImages
    case frameworkMissing
    case engine(String)

    var errorDescription: String? {
        switch self {
        case .notArchive: return "The .passthm archive could not be unpacked"
        case .noKeyImages: return "No key images were found in the theme"
        case .frameworkMissing: return "TelephonyUI.framework was not found on this iOS version"
        case .engine(let message): return message
        }
    }
}

enum PasscodeInstaller {
    private static let cachesRoot = "/private/var/mobile/Library/Caches"
    private static let fm = FileManager.default

    private struct BackupEntry: Codable {
        let name: String
        let hadOriginal: Bool
    }

    private struct BackupManifest: Codable {
        let directory: String
        var entries: [BackupEntry]
    }

    private static var backupDir: URL {
        let base = (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return base.appendingPathComponent("Jelly", isDirectory: true).appendingPathComponent("PasscodeBackup", isDirectory: true)
    }

    private static var manifestURL: URL {
        backupDir.appendingPathComponent("manifest.json")
    }

    static func readKeyImages(from archive: URL) throws -> [String: Data] {
        let temp = fm.temporaryDirectory.appendingPathComponent("jelly-pass-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: temp) }
        do {
            try fm.unzipItem(at: archive, to: temp)
        } catch {
            throw PasscodeInstallError.notArchive
        }
        let files = pngFiles(in: temp)
        var regular: [String: Data] = [:]
        var bold: [String: Data] = [:]
        for file in files {
            let name = file.lastPathComponent.lowercased()
            guard let digit = digit(from: name), let data = try? Data(contentsOf: file) else { continue }
            if name.contains("bold") {
                if bold[digit] == nil { bold[digit] = data }
            } else if regular[digit] == nil {
                regular[digit] = data
            }
        }
        return regular.isEmpty ? bold : regular
    }

    @discardableResult
    static func apply(archive: URL, engine: Hotd0gCore) throws -> Int {
        let temp = fm.temporaryDirectory.appendingPathComponent("jelly-pass-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: temp) }
        do {
            try fm.unzipItem(at: archive, to: temp)
        } catch {
            throw PasscodeInstallError.notArchive
        }
        let files = pngFiles(in: temp)
        guard !files.isEmpty else { throw PasscodeInstallError.noKeyImages }

        // Theme key images grouped by digit (regular and bold variants).
        var archiveRegular: [String: Data] = [:]
        var archiveBold: [String: Data] = [:]
        for file in files {
            let lower = file.lastPathComponent.lowercased()
            guard let key = digit(from: lower), let data = try? Data(contentsOf: file) else { continue }
            if lower.contains("bold") {
                if archiveBold[key] == nil { archiveBold[key] = data }
            } else if archiveRegular[key] == nil {
                archiveRegular[key] = data
            }
        }
        guard !archiveRegular.isEmpty || !archiveBold.isEmpty else { throw PasscodeInstallError.noKeyImages }

        let targetDir = try targetDirectory(engine: engine, archiveSuffix: archiveVersionSuffix(in: temp))
        _ = try? engine.ensureAccess(to: targetDir, writable: true)
        try? engine.createDirectory(targetDir)

        try fm.createDirectory(at: backupDir, withIntermediateDirectories: true)
        var manifest: BackupManifest
        if let existing = loadManifest(), existing.directory == targetDir {
            manifest = existing
        } else {
            manifest = BackupManifest(directory: targetDir, entries: [])
        }
        var touched = Set(manifest.entries.map { $0.name })
        var writtenNames = Set<String>()
        var written = 0

        func writeKey(named name: String, data: Data) throws {
            guard !writtenNames.contains(name) else { return }
            let destination = targetDir + "/" + name
            if !touched.contains(name) {
                if let original = try? engine.readFile(destination) {
                    try? original.write(to: backupDir.appendingPathComponent(name), options: .atomic)
                    manifest.entries.append(BackupEntry(name: name, hadOriginal: true))
                } else {
                    manifest.entries.append(BackupEntry(name: name, hadOriginal: false))
                }
                touched.insert(name)
                saveManifest(manifest)
            }
            do {
                try engine.writeFile(destination, data: data)
                writtenNames.insert(name)
                written += 1
            } catch {
                throw PasscodeInstallError.engine(error.localizedDescription)
            }
        }

        // Cover every language variant the cached TelephonyUI store already has.
        let existing = (try? engine.listDirectory(targetDir)) ?? []
        for name in existing {
            let lower = name.lowercased()
            guard lower.hasSuffix(".png"), lower.contains("-white") else { continue }
            guard let key = digit(from: lower) else { continue }
            let isBold = lower.contains("bold")
            let data = isBold ? (archiveBold[key] ?? archiveRegular[key]) : (archiveRegular[key] ?? archiveBold[key])
            guard let data else { continue }
            try writeKey(named: name, data: data)
        }
        // Write the archive's own filenames too (adds variants that were missing).
        for file in files {
            let name = file.lastPathComponent
            guard let data = try? Data(contentsOf: file) else { continue }
            try writeKey(named: name, data: data)
        }
        saveManifest(manifest)
        return written
    }

    @discardableResult
    static func restore(engine: Hotd0gCore) throws -> Int {
        guard let manifest = loadManifest(), !manifest.entries.isEmpty else { return 0 }
        let targetDir = manifest.directory
        _ = try? engine.ensureAccess(to: targetDir, writable: true)
        var restored = 0
        for entry in manifest.entries {
            let destination = targetDir + "/" + entry.name
            if entry.hadOriginal, let data = try? Data(contentsOf: backupDir.appendingPathComponent(entry.name)) {
                do {
                    try engine.writeFile(destination, data: data)
                    restored += 1
                } catch {
                    throw PasscodeInstallError.engine(error.localizedDescription)
                }
            } else if engine.itemExists(destination) {
                try? engine.removeItem(destination)
            }
        }
        try? fm.removeItem(at: backupDir)
        return restored
    }

    static var hasBackup: Bool {
        fm.fileExists(atPath: manifestURL.path)
    }

    private static func targetDirectory(engine: Hotd0gCore, archiveSuffix: String?) throws -> String {
        let entries = (try? engine.listDirectory(cachesRoot)) ?? []
        let existing = entries.filter { $0.hasPrefix("TelephonyUI-") }.sorted { lhs, rhs in
            let left = Int(lhs.dropFirst("TelephonyUI-".count)) ?? 0
            let right = Int(rhs.dropFirst("TelephonyUI-".count)) ?? 0
            return left < right
        }
        if let archiveSuffix, existing.contains("TelephonyUI-\(archiveSuffix)") {
            return cachesRoot + "/TelephonyUI-\(archiveSuffix)"
        }
        if let last = existing.last {
            return cachesRoot + "/" + last
        }
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        let suffix: String
        if let archiveSuffix {
            suffix = archiveSuffix
        } else if major >= 18 {
            suffix = "10"
        } else if major >= 16 {
            suffix = "9"
        } else {
            suffix = "8"
        }
        return cachesRoot + "/TelephonyUI-\(suffix)"
    }

    private static func archiveVersionSuffix(in root: URL) -> String? {
        guard let walker = fm.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { return nil }
        for case let item as URL in walker {
            let name = item.lastPathComponent
            if name.hasPrefix("TelephonyUI-") {
                return String(name.dropFirst("TelephonyUI-".count))
            }
        }
        return nil
    }

    private static func loadManifest() -> BackupManifest? {
        guard let data = try? Data(contentsOf: manifestURL),
              let manifest = try? JSONDecoder().decode(BackupManifest.self, from: data) else { return nil }
        return manifest
    }

    private static func saveManifest(_ manifest: BackupManifest) {
        if let data = try? JSONEncoder().encode(manifest) {
            try? data.write(to: manifestURL, options: .atomic)
        }
    }

    private static func pngFiles(in root: URL) -> [URL] {
        guard let walker = fm.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else { return [] }
        var all: [URL] = []
        var preferred: [URL] = []
        for case let file as URL in walker {
            guard file.pathExtension.lowercased() == "png" else { continue }
            // Skip the small/big alternates when regular key images exist.
            let path = file.path.lowercased()
            if path.contains("/_small/") || path.contains("/_big/") {
                all.append(file)
            } else {
                preferred.append(file)
                all.append(file)
            }
        }
        return preferred.isEmpty ? all : preferred
    }

    private static func digit(from name: String) -> String? {
        let parts = name.split(separator: "-")
        if parts.count >= 2 {
            let second = String(parts[1])
            if second.count == 1, second.first?.isNumber == true { return second }
        }
        if let first = name.first, first.isNumber { return String(first) }
        return nil
    }
}

// MARK: - Store

@MainActor
final class PasscodeStore: ObservableObject {
    @Published private(set) var themes: [PasscodeTheme] = []
    /// Selection is kept for the current visit only: leaving the passcode
    /// section resets the preview while every theme stays in «Мои темы».
    @Published var selectedID: String?
    @Published var alert: StoreAlert?
    @Published var guide: PasscodeGuide?
    @Published var applying = false
    @Published private(set) var selectedKeys: [String: UIImage] = [:]
    /// Full keypad-aspect artwork rebuilt from the theme's key slices, used as
    /// the continuous preview background so catalog themes look exactly like
    /// they do in the editor and on the phone.
    @Published private(set) var selectedArtwork: UIImage?

    private let fm = FileManager.default
    let vaultRoot: URL
    private let images = PasscodeImageCache()
    private var indexURL: URL { vaultRoot.appendingPathComponent("index.json") }

    init() {
        let base = (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        vaultRoot = base.appendingPathComponent("Jelly", isDirectory: true).appendingPathComponent("PasscodeVault", isDirectory: true)
        try? fm.createDirectory(at: vaultRoot, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: vaultRoot.appendingPathComponent("index.json")),
           let list = try? JSONDecoder().decode([PasscodeTheme].self, from: data) {
            themes = list
        }
        recoverMissingThemes()
        themes.sort { $0.importedAt > $1.importedAt }
        ensureThemeMetadata()
        refreshSelectedKeys()
    }

    var selectedTheme: PasscodeTheme? {
        themes.first { $0.id == selectedID }
    }

    func directory(for theme: PasscodeTheme) -> URL {
        vaultRoot.appendingPathComponent(theme.id, isDirectory: true)
    }

    func archiveURL(for theme: PasscodeTheme) -> URL {
        directory(for: theme).appendingPathComponent(theme.archiveFile)
    }

    func previewImage(for theme: PasscodeTheme) -> UIImage? {
        guard let name = theme.previewFile else { return nil }
        return images.image(named: name, in: directory(for: theme))
    }

    func backgroundImage(for theme: PasscodeTheme) -> UIImage? {
        guard let name = theme.backgroundFile else { return nil }
        return images.image(named: name, in: directory(for: theme))
    }

    private func saveIndex() {
        try? fm.createDirectory(at: vaultRoot, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(themes) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    /// Backfills meta.json for themes created before metadata was stored, so
    /// every vault folder carries its own copy of the theme description.
    private func ensureThemeMetadata() {
        for theme in themes {
            let dir = directory(for: theme)
            let metaURL = dir.appendingPathComponent("meta.json")
            guard !fm.fileExists(atPath: metaURL.path) else { continue }
            if let data = try? JSONEncoder().encode(theme) {
                try? data.write(to: metaURL, options: .atomic)
            }
        }
    }

    private func recoverMissingThemes() {
        guard let entries = try? fm.contentsOfDirectory(
            at: vaultRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return }
        var known = Set(themes.map { $0.id })
        var recovered = false
        for dir in entries {
            let isDir = (try? dir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDir else { continue }
            let id = dir.lastPathComponent
            guard !known.contains(id) else { continue }
            if let theme = recoverTheme(in: dir, id: id) {
                themes.append(theme)
                known.insert(id)
                recovered = true
            }
        }
        if recovered { saveIndex() }
    }

    private func recoverTheme(in dir: URL, id: String) -> PasscodeTheme? {
        let metaURL = dir.appendingPathComponent("meta.json")
        if let data = try? Data(contentsOf: metaURL),
           let theme = try? JSONDecoder().decode(PasscodeTheme.self, from: data),
           theme.id == id {
            return theme
        }
        let files = (try? fm.contentsOfDirectory(atPath: dir.path)) ?? []
        let archives = files.filter { $0.hasSuffix(".passthm") || $0.hasSuffix(".zip") }
        guard let archiveName = archives.contains("theme.passthm") ? "theme.passthm" : archives.first else { return nil }
        let archive = dir.appendingPathComponent(archiveName)
        guard let keys = try? PasscodeInstaller.readKeyImages(from: archive), !keys.isEmpty else { return nil }
        var keyFiles: [String: String] = [:]
        for (digit, data) in keys {
            let file = "key-\(digit).png"
            try? data.write(to: dir.appendingPathComponent(file), options: .atomic)
            keyFiles[digit] = file
        }
        let created = (try? dir.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
        let theme = PasscodeTheme(
            id: id,
            name: "Passcode theme",
            author: nil,
            summary: nil,
            archiveFile: archiveName,
            previewFile: files.contains("preview.png") ? "preview.png" : nil,
            keyFiles: keyFiles,
            importedAt: created,
            isImported: true,
            backgroundFile: files.contains("background.png")
                ? "background.png"
                : (files.contains("background.jpg") ? "background.jpg" : nil)
        )
        if let data = try? JSONEncoder().encode(theme) {
            try? data.write(to: metaURL, options: .atomic)
        }
        return theme
    }

    func select(_ theme: PasscodeTheme) {
        selectedID = theme.id
        refreshSelectedKeys()
        JellyHaptics.selection()
    }

    private func refreshSelectedKeys() {
        selectedKeys = [:]
        selectedArtwork = nil
        guard let theme = selectedTheme, !theme.keyFiles.isEmpty else { return }
        var result: [String: UIImage] = [:]
        for (digit, file) in theme.keyFiles {
            if let image = images.image(named: file, in: directory(for: theme)) {
                // Keep the raw key art: the bottom row ("0") is one wide image
                // that tiles across the whole row, the rest are 305×287 slices.
                result[digit] = image
            }
        }
        selectedKeys = result
        if theme.backgroundFile == nil {
            selectedArtwork = PasscodeThemeRenderer.composeCanvas(keys: result)
        }
    }

    private func clearSelectedKeys() {
        selectedKeys = [:]
        selectedArtwork = nil
    }

    /// Creates a theme from a .passthm file URL (import or catalog download).
    func importTheme(
        from url: URL,
        preferredName: String?,
        author: String?,
        summary: String?,
        previewData: Data?,
        isImported: Bool
    ) async -> Result<PasscodeTheme, Error> {
        let vault = vaultRoot
        let result = await Task.detached(priority: .userInitiated) { () -> Result<PasscodeTheme, Error> in
            Result {
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                let id = UUID().uuidString
                let dir = vault.appendingPathComponent(id, isDirectory: true)
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                do {
                    let archiveName = "theme.passthm"
                    let archive = dir.appendingPathComponent(archiveName)
                    try data.write(to: archive, options: .atomic)
                    let keys = try PasscodeInstaller.readKeyImages(from: archive)
                    guard !keys.isEmpty else { throw PasscodeInstallError.noKeyImages }
                    var keyFiles: [String: String] = [:]
                    for (digit, keyData) in keys {
                        let file = "key-\(digit).png"
                        try keyData.write(to: dir.appendingPathComponent(file), options: .atomic)
                        keyFiles[digit] = file
                    }
                    var previewFile: String?
                    if let previewData {
                        try? previewData.write(to: dir.appendingPathComponent("preview.png"), options: .atomic)
                        previewFile = "preview.png"
                    } else if let fallback = keys["5"] ?? keys["1"] {
                        try? fallback.write(to: dir.appendingPathComponent("preview.png"), options: .atomic)
                        previewFile = "preview.png"
                    }
                    let originalName = url.deletingPathExtension().lastPathComponent
                    let name = (preferredName?.isEmpty == false ? preferredName : nil)
                        ?? (originalName.isEmpty ? "Passcode theme" : originalName)
                    let theme = PasscodeTheme(
                        id: id,
                        name: name,
                        author: author,
                        summary: summary,
                        archiveFile: archiveName,
                        previewFile: previewFile,
                        keyFiles: keyFiles,
                        importedAt: Date(),
                        isImported: isImported
                    )
                    if let meta = try? JSONEncoder().encode(theme) {
                        try? meta.write(to: dir.appendingPathComponent("meta.json"), options: .atomic)
                    }
                    return theme
                } catch {
                    try? FileManager.default.removeItem(at: dir)
                    throw error
                }
            }
        }.value
        if case .success(let theme) = result {
            themes.insert(theme, at: 0)
            saveIndex()
            if selectedID == nil {
                selectedID = theme.id
                refreshSelectedKeys()
            }
        }
        return result
    }

    func downloadCatalogItem(_ item: PasscodeCatalogItem) async -> Result<PasscodeTheme, Error> {
        var request = URLRequest(url: item.fileURL)
        request.timeoutInterval = 40
        let temp = fm.temporaryDirectory
        let tempURL = temp.appendingPathComponent(UUID().uuidString + ".passthm")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            guard !data.isEmpty else { throw URLError(.zeroByteResource) }
            try data.write(to: tempURL, options: .atomic)
            var previewData: Data?
            if let previewURL = item.previewURL {
                var previewRequest = URLRequest(url: previewURL)
                previewRequest.timeoutInterval = 25
                previewData = try? await URLSession.shared.data(for: previewRequest).0
            }
            let result = await importTheme(
                from: tempURL,
                preferredName: item.name,
                author: item.creator.isEmpty ? nil : item.creator,
                summary: item.summary.isEmpty ? nil : item.summary,
                previewData: previewData,
                isImported: false
            )
            try? fm.removeItem(at: tempURL)
            if case .success(let theme) = result {
                selectedID = theme.id
                refreshSelectedKeys()
            }
            return result
        } catch {
            try? fm.removeItem(at: tempURL)
            return .failure(error)
        }
    }

    func addTheme(_ theme: PasscodeTheme, makeSelected: Bool = true) {
        themes.insert(theme, at: 0)
        saveIndex()
        if makeSelected {
            selectedID = theme.id
            refreshSelectedKeys()
        }
    }

    func delete(_ theme: PasscodeTheme) {
        let dir = directory(for: theme)
        if fm.fileExists(atPath: dir.path) {
            let preview = previewImage(for: theme)
            if !RecentlyDeletedManager.addPasscode(theme: theme, directory: dir, previewImage: preview) {
                try? fm.removeItem(at: dir)
            }
        }
        themes.removeAll { $0.id == theme.id }
        if selectedID == theme.id {
            selectedID = themes.first?.id
            refreshSelectedKeys()
        }
        saveIndex()
        images.clear()
    }

    func applySelected(engine: Hotd0gEngine) {
        guard let theme = selectedTheme else {
            alert = StoreAlert(titleKey: "passcode_no_selected", messageKey: nil, detail: nil)
            return
        }
        guard engine.isActive else {
            alert = StoreAlert(titleKey: "wallpaper_engine_needed", messageKey: nil, detail: nil)
            return
        }
        guard !applying else { return }
        applying = true
        let archive = archiveURL(for: theme)
        let core = engine.core
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<Int, Error> in
                Result { try PasscodeInstaller.apply(archive: archive, engine: core) }
            }.value
            applying = false
            switch result {
            case .success(let count):
                JellyHaptics.success()
                guide = PasscodeGuide(name: theme.name, files: count)
            case .failure(let error):
                JellyHaptics.error()
                alert = StoreAlert(titleKey: "passcode_apply_failed", messageKey: nil, detail: error.localizedDescription)
            }
        }
    }

    func applyDraftTheme(
        name: String,
        keys: [String: Data],
        engine: Hotd0gEngine,
        onSuccess: (() -> Void)? = nil
    ) {
        guard engine.isActive else {
            alert = StoreAlert(titleKey: "wallpaper_engine_needed", messageKey: nil, detail: nil)
            return
        }
        guard !applying else { return }
        applying = true
        let core = engine.core
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<Int, Error> in
                Result {
                    let fm = FileManager.default
                    let root = fm.temporaryDirectory.appendingPathComponent("jelly-draft-\(UUID().uuidString)", isDirectory: true)
                    try fm.createDirectory(at: root, withIntermediateDirectories: true)
                    defer { try? fm.removeItem(at: root) }
                    let staging = root.appendingPathComponent("staging", isDirectory: true)
                    let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
                    let suffix = major >= 18 ? "10" : (major >= 16 ? "9" : "8")
                    let bundleDir = staging.appendingPathComponent("TelephonyUI-\(suffix)", isDirectory: true)
                    try fm.createDirectory(at: bundleDir, withIntermediateDirectories: true)
                    for (digit, data) in keys {
                        try data.write(to: bundleDir.appendingPathComponent("en-\(digit)---white.png"), options: .atomic)
                    }
                    let archive = root.appendingPathComponent("draft.passthm")
                    try fm.zipItem(at: staging, to: archive, shouldKeepParent: false)
                    return try PasscodeInstaller.apply(archive: archive, engine: core)
                }
            }.value
            applying = false
            switch result {
            case .success(let count):
                JellyHaptics.success()
                onSuccess?()
                guide = PasscodeGuide(name: name, files: count)
            case .failure(let error):
                JellyHaptics.error()
                alert = StoreAlert(titleKey: "passcode_apply_failed", messageKey: nil, detail: error.localizedDescription)
            }
        }
    }

    func restoreOriginal(engine: Hotd0gEngine) {
        guard engine.isActive else {
            alert = StoreAlert(titleKey: "wallpaper_engine_needed", messageKey: nil, detail: nil)
            return
        }
        guard !applying else { return }
        applying = true
        let core = engine.core
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<Int, Error> in
                Result { try PasscodeInstaller.restore(engine: core) }
            }.value
            applying = false
            switch result {
            case .success(let count):
                JellyHaptics.success()
                if count > 0 {
                    alert = StoreAlert(
                        titleKey: "passcode_restored_title",
                        messageKey: "passcode_restored_message",
                        detail: nil
                    )
                } else {
                    alert = StoreAlert(
                        titleKey: "passcode_restored_title",
                        messageKey: "passcode_restored_nothing",
                        detail: nil
                    )
                }
            case .failure(let error):
                JellyHaptics.error()
                alert = StoreAlert(titleKey: "passcode_restore_failed", messageKey: nil, detail: error.localizedDescription)
            }
        }
    }
}
