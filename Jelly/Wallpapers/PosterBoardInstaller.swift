//
//  PosterBoardInstaller.swift
//  Jelly
//
//  Installs .tendies wallpaper packs into the PosterBoard descriptor store
//  through the hotd0g file access engine. The layout logic follows the
//  documented PosterBoard descriptor format used by the community
//  (see Samae by Mikasa-san, GPL-3.0).
//

import Foundation
import ZIPFoundation
import CryptoKit
import UIKit

struct PosterInstallReport {
    let ids: [String]
    let ext: String?
    let written: Int
}

enum PosterInstallError: LocalizedError {
    case archive(String)
    case noDescriptors
    case containerNotFound

    var errorDescription: String? {
        switch self {
        case .archive(let reason):
            return reason
        case .noDescriptors:
            return "No wallpaper descriptors were found in the archive"
        case .containerNotFound:
            return "Could not find the PosterBoard container. Activate the engine and try again."
        }
    }
}

enum PosterBoardInstaller {
    static let collectionsLegacy = "com.apple.WallpaperKit.CollectionsPoster"
    static let collectionsModern = "com.apple.Posters.CollectionsPosterApp"
    static let photosExt = "com.apple.PhotosUIPrivate.PhotosPosterProvider"
    static let mercuryExt = "com.apple.MercuryPoster"

    static let containerRoots = [
        "/private/var/mobile/Containers/Data/Application",
        "/private/var/mobile/Containers/Data/InternalDaemon",
        "/private/var/mobile/Containers/Data/PluginKitPlugin"
    ]

    static func install(pack: WallpaperPack, vaultRoot: URL, engine: Hotd0gCore) throws -> PosterInstallReport {
        let fm = FileManager.default
        let packURL = vaultRoot
            .appendingPathComponent(pack.id, isDirectory: true)
            .appendingPathComponent(pack.fileName)
        guard fm.fileExists(atPath: packURL.path) else {
            throw PosterInstallError.archive("The .tendies file is missing from storage")
        }

        let temp = fm.temporaryDirectory.appendingPathComponent("jelly-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: temp) }
        do {
            try fm.unzipItem(at: packURL, to: temp)
        } catch {
            throw PosterInstallError.archive("The .tendies archive could not be unpacked")
        }
        TendiesInspector.purgeJunk(in: temp)
        let scanRoot = TendiesInspector.expandNestedIfNeeded(temp)

        let groups = TendiesInspector.findDescriptors(in: scanRoot)
        let descriptorTotal = groups.reduce(0) { $0 + $1.folders.count }
        guard descriptorTotal > 0 else { throw PosterInstallError.noDescriptors }

        let container = try findContainer(engine: engine)
        let version = extensionVersion(engine: engine, container: container)
        let extensionsRoot = container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("PRBPosterExtensionDataStore", isDirectory: true)
            .appendingPathComponent(version, isDirectory: true)
            .appendingPathComponent("Extensions", isDirectory: true)

        var writtenIDs: [String] = []
        var usedProviders: [String] = []
        for group in groups {
            let isCollections = group.ext == collectionsLegacy || group.ext == collectionsModern
            let targetExtensions = isCollections
                ? collectionsTargets(engine: engine, extensionsRoot: extensionsRoot)
                : [group.ext]
            for descriptor in group.folders {
                let name = stableDescriptorName(for: descriptor)
                if isCollections {
                    normalizeCollectionsDescriptor(in: descriptor)
                }
                if !targetExtensions.contains(mercuryExt) {
                    randomizeIdentifier(in: descriptor)
                }
                // iOS 26.4+/27 keeps both Collections providers around; mirror the
                // descriptor into every one of them so the gallery finds it no
                // matter which provider PosterBoard enumerates.
                for targetExt in targetExtensions {
                    let descriptorsDirectory = extensionsRoot
                        .appendingPathComponent(targetExt, isDirectory: true)
                        .appendingPathComponent("descriptors", isDirectory: true)
                    let destination = descriptorsDirectory.appendingPathComponent(name, isDirectory: true)
                    try engine.createDirectory(descriptorsDirectory.path)
                    if engine.itemExists(destination.path) {
                        try? engine.removeItem(destination.path)
                    }
                    try writeTree(from: descriptor, to: destination, engine: engine)
                    let writtenFiles = (try? engine.listDirectory(destination.path)) ?? []
                    guard !writtenFiles.isEmpty else {
                        throw PosterInstallError.archive("The descriptor was not written to PosterBoard")
                    }
                }
                writtenIDs.append(name)
                for ext in targetExtensions where !usedProviders.contains(ext) {
                    usedProviders.append(ext)
                }
            }
        }
        refreshGallery(engine: engine, container: container, version: version, extensionsRoot: extensionsRoot)
        return PosterInstallReport(
            ids: writtenIDs,
            ext: usedProviders.isEmpty ? nil : usedProviders.joined(separator: ", "),
            written: writtenIDs.count
        )
    }

    // MARK: - Gallery refresh (iOS 26.4+ / iOS 27)

    /// PosterBoard caches the gallery list in `GalleryCache` and only rescans the
    /// descriptors when that cache is gone or its registration is refreshed —
    /// without this, new packs never show up until a reboot. Same approach as
    /// Samae (GPL-3.0) and Pawster's "Refresh Registration" (GPL-3.0).
    private static func refreshGallery(engine: Hotd0gCore, container: URL, version: String, extensionsRoot: URL) {
        let storeRoot = container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("PRBPosterExtensionDataStore", isDirectory: true)
            .appendingPathComponent(version, isDirectory: true)
        let galleryCache = storeRoot.appendingPathComponent("GalleryCache", isDirectory: true)
        _ = try? engine.ensureAccess(to: galleryCache.path, writable: true)
        if let items = try? engine.listDirectory(galleryCache.path) {
            for item in items {
                try? engine.removeItem(galleryCache.appendingPathComponent(item).path)
            }
        }
        updatePosterBoardDefaults(engine: engine, container: container, extensionsRoot: extensionsRoot)
    }

    /// Refreshes PosterBoard's registration: persists every known poster
    /// provider (both Collections providers and all system extensions present
    /// on this device), resets file protections and flags the locale as changed
    /// so PosterBoard rebuilds its catalog on the next launch.
    private static func updatePosterBoardDefaults(engine: Hotd0gCore, container: URL, extensionsRoot: URL) {
        let prefsDir = container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Preferences", isDirectory: true)
        let prefsFile = prefsDir.appendingPathComponent("com.apple.PosterBoard.unprotectedUserDefaults.plist")
        _ = try? engine.ensureAccess(to: prefsDir.path, writable: true)
        var dict: [String: Any] = [:]
        if engine.itemExists(prefsFile.path) {
            // Never clobber the file if it cannot be read first.
            guard let data = try? engine.readFile(prefsFile.path),
                  let parsed = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any]
            else { return }
            dict = parsed
        }
        dict["PBF_LOCALE_DID_CHANGE"] = true
        dict["PBF_RESET_FILE_PROTECTIONS"] = true
        var persisted = Set((dict["PersistedPosterContainerBundleIdentifiers"] as? [String]) ?? [])
        persisted.insert(collectionsLegacy)
        persisted.insert(collectionsModern)
        _ = try? engine.ensureAccess(to: extensionsRoot.path, writable: false)
        let knownExtensions = (try? FileManager.default.contentsOfDirectory(atPath: extensionsRoot.path)) ?? []
        for name in knownExtensions where name.hasPrefix("com.apple.") && !name.contains("/") {
            persisted.insert(name)
        }
        dict["PersistedPosterContainerBundleIdentifiers"] = persisted.sorted()
        let os = ProcessInfo.processInfo.operatingSystemVersion
        if os.majorVersion > 26 || (os.majorVersion == 26 && os.minorVersion >= 4) {
            let requiredMigrations = [
                "com.apple.Posters.UnityPosterApp.ExtragalacticPoster",
                "com.apple.Posters.WeatherPosterApp.WeatherPoster",
                "com.apple.Posters.UnityPosterApp.Unity2025Poster",
                "com.apple.Posters.UnityPosterApp.UnityPosterExtension",
                "com.apple.Posters.UnityPosterApp.RhizomePoster",
                "com.apple.Posters.KaleidoscopePosterApp.KaleidoscopePoster"
            ]
            var migrations = (dict["CompletedPosterBundleIdentifierMigrations"] as? [String]) ?? []
            for migration in requiredMigrations where !migrations.contains(migration) {
                migrations.append(migration)
            }
            dict["CompletedPosterBundleIdentifierMigrations"] = migrations
        }
        guard let output = try? PropertyListSerialization.data(
            fromPropertyList: dict,
            format: .binary,
            options: 0
        ) else { return }
        try? engine.writeFile(prefsFile.path, data: output)
    }

    // MARK: - Container discovery

    private static func findContainer(engine: Hotd0gCore) throws -> URL {
        let fm = FileManager.default
        for root in containerRoots {
            _ = try? engine.ensureAccess(to: root, writable: false)
            guard let children = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for name in children.sorted() {
                let childPath = (root as NSString).appendingPathComponent(name)
                let storePath = (childPath as NSString).appendingPathComponent("Library/Application Support/PRBPosterExtensionDataStore")
                _ = try? engine.ensureAccess(to: childPath, writable: false)
                if fm.fileExists(atPath: storePath) {
                    _ = try? engine.ensureAccess(to: storePath, writable: false)
                    return URL(fileURLWithPath: childPath, isDirectory: true)
                }
            }
        }
        throw PosterInstallError.containerNotFound
    }

    private static func extensionVersion(engine: Hotd0gCore, container: URL) -> String {
        let base = container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("PRBPosterExtensionDataStore", isDirectory: true)
        _ = try? engine.ensureAccess(to: base.path, writable: false)
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: base.path) else {
            return "61"
        }
        let numeric = names.compactMap { Int($0) }.sorted(by: >)
        for value in numeric {
            let extensions = base
                .appendingPathComponent(String(value), isDirectory: true)
                .appendingPathComponent("Extensions", isDirectory: true)
            _ = try? engine.ensureAccess(to: extensions.path, writable: false)
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: extensions.path, isDirectory: &isDir), isDir.boolValue {
                return String(value)
            }
        }
        if let highest = numeric.first { return String(highest) }
        return "61"
    }

    // MARK: - Provider selection

    private static func providerExtension(for descriptor: URL) -> String {
        let components = descriptor.pathComponents
        if let extIndex = components.firstIndex(where: { $0.lowercased() == "extensions" }),
           extIndex + 1 < components.count {
            let ext = components[extIndex + 1]
            if ext.hasPrefix("com.apple.") { return ext }
        }
        let name = descriptor.lastPathComponent.lowercased()
        let path = descriptor.path.lowercased()
        if name.contains("video") || path.contains("photosposter") || path.contains("video-descriptor") {
            return photosExt
        }
        if name.contains("mercury") || path.contains("mercury") {
            return mercuryExt
        }
        return collectionsLegacy
    }

    /// Every Collections provider extension present on this device. PosterBoard
    /// keeps the legacy WallpaperKit provider and the modern Posters provider
    /// side by side on iOS 26.4+/27 and may enumerate either one, so the pack is
    /// written into all of them (same as Samae's PosterBoard bridge, GPL-3.0).
    private static func collectionsTargets(engine: Hotd0gCore, extensionsRoot: URL) -> [String] {
        let fm = FileManager.default
        _ = try? engine.ensureAccess(to: extensionsRoot.path, writable: false)
        let names = (try? fm.contentsOfDirectory(atPath: extensionsRoot.path)) ?? []
        var targets: [String] = []
        for name in names where name.localizedCaseInsensitiveContains("CollectionsPoster") {
            var isDir: ObjCBool = false
            let path = extensionsRoot.appendingPathComponent(name, isDirectory: true).path
            if fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue {
                targets.append(name)
            }
        }
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let modernExpected = os.majorVersion > 26 || (os.majorVersion == 26 && os.minorVersion >= 4)
        let hasModern = targets.contains { $0.caseInsensitiveCompare(collectionsModern) == .orderedSame }
        if targets.isEmpty || (modernExpected && !hasModern) {
            let modernDir = extensionsRoot.appendingPathComponent(collectionsModern, isDirectory: true)
            _ = try? engine.ensureAccess(to: modernDir.path, writable: true)
            try? engine.createDirectory(modernDir.path)
            if !hasModern { targets.append(collectionsModern) }
        }
        ensureModernProviderInfo(engine: engine, extensionsRoot: extensionsRoot, targets: targets)
        return targets.sorted()
    }

    /// Makes sure the modern Posters provider has a ProviderInfo.plist, copying
    /// the legacy provider's when one exists.
    private static func ensureModernProviderInfo(engine: Hotd0gCore, extensionsRoot: URL, targets: [String]) {
        guard targets.contains(where: { $0.caseInsensitiveCompare(collectionsModern) == .orderedSame }) else { return }
        let modernDir = extensionsRoot.appendingPathComponent(collectionsModern, isDirectory: true)
        _ = try? engine.ensureAccess(to: modernDir.path, writable: true)
        let modernInfo = modernDir.appendingPathComponent("ProviderInfo.plist")
        guard !FileManager.default.fileExists(atPath: modernInfo.path) else { return }
        let legacyInfo = extensionsRoot
            .appendingPathComponent(collectionsLegacy, isDirectory: true)
            .appendingPathComponent("ProviderInfo.plist")
        if let data = try? engine.readFile(legacyInfo.path) {
            try? engine.writeFile(modernInfo.path, data: data)
        } else {
            writeEmptyProviderInfoIfMissing(engine: engine, at: modernInfo)
        }
    }

    private static func writeEmptyProviderInfoIfMissing(engine: Hotd0gCore, at infoURL: URL) {
        guard !FileManager.default.fileExists(atPath: infoURL.path) else { return }
        if let data = try? NSKeyedArchiver.archivedData(
            withRootObject: [String: String](),
            requiringSecureCoding: false
        ) {
            try? engine.writeFile(infoURL.path, data: data)
        }
    }

    // MARK: - Descriptor writing

    private static func writeTree(from source: URL, to destination: URL, engine: Hotd0gCore) throws {
        let fm = FileManager.default
        try engine.createDirectory(destination.path)
        let items = try fm.contentsOfDirectory(
            at: source,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: []
        )
        for item in items where !TendiesInspector.isJunk(item) {
            var isDir: ObjCBool = false
            fm.fileExists(atPath: item.path, isDirectory: &isDir)
            let target = destination.appendingPathComponent(item.lastPathComponent)
            if isDir.boolValue {
                try writeTree(from: item, to: target, engine: engine)
            } else {
                let data = try Data(contentsOf: item)
                try engine.writeFile(target.path, data: data)
            }
        }
    }

    /// Stable UUID-shaped folder name derived from the descriptor contents,
    /// so re-installing the same pack replaces its descriptor instead of adding a copy.
    private static func stableDescriptorName(for folder: URL) -> String {
        var hasher = SHA256()
        let fm = FileManager.default
        let base = folder.path
        var files: [(rel: String, url: URL)] = []
        if let walker = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) {
            for case let file as URL in walker {
                guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
                let rel = file.path.hasPrefix(base) ? String(file.path.dropFirst(base.count)) : file.lastPathComponent
                files.append((rel, file))
            }
        }
        for entry in files.sorted(by: { $0.rel < $1.rel }) {
            hasher.update(data: Data(entry.rel.utf8))
            if let data = try? Data(contentsOf: entry.url) {
                hasher.update(data: data)
            }
        }
        let bytes = Array(hasher.finalize().prefix(16))
        let hex = bytes.map { String(format: "%02X", $0) }.joined()
        func slice(_ from: Int, _ to: Int) -> String {
            let start = hex.index(hex.startIndex, offsetBy: from)
            let end = hex.index(hex.startIndex, offsetBy: to)
            return String(hex[start..<end])
        }
        return "\(slice(0, 8))-\(slice(8, 12))-\(slice(12, 16))-\(slice(16, 20))-\(slice(20, 32))"
    }

    /// Gives the descriptor a fresh numeric identifier so two community packs
    /// built from the same source do not collide in PosterBoard.
    private static func randomizeIdentifier(in folder: URL) {
        let fm = FileManager.default
        let suggestion = folder.appendingPathComponent("com.apple.posterkit.provider.identifierURL.suggestionMetadata.plist")
        if fm.fileExists(atPath: suggestion.path) {
            try? fm.removeItem(at: suggestion)
        }
        let newID = Int.random(in: 9999...99999)
        guard let walker = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return }
        for case let file as URL in walker {
            let name = file.lastPathComponent
            if name == TendiesInspector.descriptorMarkerName {
                if let content = try? String(contentsOf: file, encoding: .utf8),
                   Int(content.trimmingCharacters(in: .whitespacesAndNewlines)) != nil {
                    try? String(newID).data(using: .utf8)?.write(to: file)
                }
            } else if name == "com.apple.posterkit.provider.contents.userInfo" {
                setPlistValue(key: "wallpaperRepresentingIdentifier", value: newID, at: file, onlyIfPresent: true)
            } else if name.hasSuffix("Wallpaper.plist") {
                setPlistValue(key: "identifier", value: newID, at: file, onlyIfPresent: false)
            }
        }
    }

    /// Prepares a collections descriptor so PosterBoard renders it on this
    /// device: drops stale `.atx` snapshots, hardware product-type locks and a
    /// wildcard logical screen class.
    private static func normalizeCollectionsDescriptor(in root: URL) {
        let fm = FileManager.default
        guard let walker = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return }
        var snapshots: [URL] = []
        var wallpaperPlists: [URL] = []
        for case let file as URL in walker {
            if file.pathExtension.lowercased() == "atx" {
                snapshots.append(file)
            } else {
                let name = file.lastPathComponent
                if name == "Wallpaper.plist" || name.hasSuffix(".Wallpaper.plist") {
                    wallpaperPlists.append(file)
                }
            }
        }
        for file in snapshots {
            try? fm.removeItem(at: file)
        }
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        for file in wallpaperPlists {
            guard let data = fm.contents(atPath: file.path),
                  var plist = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any]
            else { continue }
            var changed = false
            if plist["productTypes"] != nil {
                plist.removeValue(forKey: "productTypes")
                changed = true
            }
            if (plist["logicalScreenClass"] as? String) == "any" {
                let isMotion = (plist["wantsDeviceMotion"] as? Bool) == true
                let isMarble = (plist["family"] as? String) == "Marble"
                if !isMotion && !isMarble {
                    let parent = file.deletingLastPathComponent().lastPathComponent
                    plist["logicalScreenClass"] = (isPad || parent.localizedCaseInsensitiveContains("~ipad"))
                        ? "810w-1080h@2x~ipad"
                        : "390w-844h@3x~iphone"
                    changed = true
                }
            }
            if changed, let output = try? PropertyListSerialization.data(
                fromPropertyList: plist,
                format: .xml,
                options: 0
            ) {
                try? output.write(to: file)
            }
        }
    }

    private static func setPlistValue(key: String, value: Any, at file: URL, onlyIfPresent: Bool) {
        let fm = FileManager.default
        guard let data = fm.contents(atPath: file.path),
              var plist = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any]
        else { return }
        if onlyIfPresent && plist[key] == nil { return }
        plist[key] = value
        guard let output = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) else { return }
        try? output.write(to: file)
    }
}
