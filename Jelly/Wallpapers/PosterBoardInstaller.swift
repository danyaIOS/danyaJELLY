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
        var usedExt: String?
        for group in groups {
            let isCollections = group.ext == collectionsLegacy || group.ext == collectionsModern
            let targetExt = isCollections
                ? collectionsTarget(engine: engine, extensionsRoot: extensionsRoot)
                : group.ext
            for descriptor in group.folders {
                let name = stableDescriptorName(for: descriptor)
                if isCollections {
                    normalizeCollectionsDescriptor(in: descriptor)
                }
                if targetExt != mercuryExt {
                    randomizeIdentifier(in: descriptor)
                }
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
                writtenIDs.append(name)
                usedExt = targetExt
            }
        }
        refreshGallery(engine: engine, container: container, version: version)
        return PosterInstallReport(ids: writtenIDs, ext: usedExt, written: writtenIDs.count)
    }

    // MARK: - Gallery refresh (iOS 26.4+ / iOS 27)

    /// PosterBoard caches the gallery list in `GalleryCache` and only rescans the
    /// descriptors when that cache is gone or its persistence keys are reset —
    /// without this, the first installed pack stays in the gallery and later
    /// ones never appear until a reboot. Same approach as Samae (GPL-3.0).
    private static func refreshGallery(engine: Hotd0gCore, container: URL, version: String) {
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
        updatePosterBoardDefaults(engine: engine, container: container)
    }

    /// Writes PosterBoard's unprotected user defaults: drops stale gallery state
    /// and, on iOS 26.4+, persists the modern CollectionsPoster provider and the
    /// completed provider migrations so new descriptors are picked up.
    private static func updatePosterBoardDefaults(engine: Hotd0gCore, container: URL) {
        let prefsFile = container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Preferences", isDirectory: true)
            .appendingPathComponent("com.apple.PosterBoard.unprotectedUserDefaults.plist")
        var dict: [String: Any] = [:]
        if let data = try? engine.readFile(prefsFile.path),
           let parsed = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any] {
            dict = parsed
        }
        dict["PBF_LOCALE_DID_CHANGE"] = false
        dict["PBF_RESET_FILE_PROTECTIONS"] = true
        let os = ProcessInfo.processInfo.operatingSystemVersion
        if os.majorVersion > 26 || (os.majorVersion == 26 && os.minorVersion >= 4) {
            var persisted = (dict["PersistedPosterContainerBundleIdentifiers"] as? [String]) ?? []
            if !persisted.contains(collectionsModern) {
                persisted.append(collectionsModern)
            }
            dict["PersistedPosterContainerBundleIdentifiers"] = persisted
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

    private static func collectionsTarget(engine: Hotd0gCore, extensionsRoot: URL) -> String {
        let fm = FileManager.default
        let legacyDir = extensionsRoot.appendingPathComponent(collectionsLegacy, isDirectory: true)
        _ = try? engine.ensureAccess(to: legacyDir.path, writable: false)
        let legacyInfo = legacyDir.appendingPathComponent("ProviderInfo.plist")
        if fm.fileExists(atPath: legacyInfo.path) {
            return collectionsLegacy
        }

        let modernDir = extensionsRoot.appendingPathComponent(collectionsModern, isDirectory: true)
        _ = try? engine.ensureAccess(to: modernDir.path, writable: true)
        let modernInfo = modernDir.appendingPathComponent("ProviderInfo.plist")
        if !fm.fileExists(atPath: modernInfo.path) {
            if let data = try? engine.readFile(legacyInfo.path) {
                try? engine.writeFile(modernInfo.path, data: data)
            } else if let data = try? NSKeyedArchiver.archivedData(
                withRootObject: [String: String](),
                requiringSecureCoding: false
            ) {
                try? engine.writeFile(modernInfo.path, data: data)
            }
        }
        return collectionsModern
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
