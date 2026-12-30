//
//  PosterBoardInstaller.swift
//  Jelly
//
//  Installs .tendies wallpaper packs into the PosterBoard descriptor store
//  through the hotd0g file access engine. The layout logic follows the
//  documented PosterBoard descriptor format used by the community
//  (see Samae by Mikasa-san and Placard, GPL-3.0).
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
    static let posterBoardBundleID = "com.apple.PosterBoard"
    static let defaultStoreVersion = "61"

    static let containerRoots = [
        "/private/var/mobile/Containers/Data/Application",
        "/private/var/mobile/Containers/Data/InternalDaemon",
        "/private/var/mobile/Containers/Data/PluginKitPlugin"
    ]

    private static let containerMetadataNames = [
        ".com.apple.mobile_container_manager.metadata.plist",
        "com.apple.mobile_container_manager.metadata.plist"
    ]

    static func install(
        pack: WallpaperPack,
        vaultRoot: URL,
        knownIDs: [String] = [],
        replacingIDs: [String] = [],
        engine: Hotd0gCore
    ) throws -> PosterInstallReport {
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
        let storeRoot = container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("PRBPosterExtensionDataStore", isDirectory: true)
            .appendingPathComponent(version, isDirectory: true)
        let extensionsRoot = storeRoot.appendingPathComponent("Extensions", isDirectory: true)

        var writtenIDs: [String] = []
        var usedExt: String?
        let collectionTargets = collectionsTargetProviders(engine: engine, extensionsRoot: extensionsRoot)
        if !replacingIDs.isEmpty {
            removeDescriptors(ids: replacingIDs, engine: engine, extensionsRoot: extensionsRoot)
        }
        for group in groups {
            let isCollections = group.ext == collectionsLegacy || group.ext == collectionsModern
            let targetExts: [String] = isCollections ? collectionTargets : [group.ext]
            for descriptor in group.folders {
                let nonCollectionName = isCollections ? "" : stableDescriptorName(for: descriptor)
                let collectionNames = isCollections
                    ? targetExts.map { stableDescriptorName(for: descriptor, salt: $0) }
                    : []
                if isCollections {
                    normalizeCollectionsDescriptor(in: descriptor)
                }
                let primaryExt = targetExts.first ?? group.ext
                if primaryExt != mercuryExt {
                    randomizeIdentifier(in: descriptor)
                }
                for (index, targetExt) in targetExts.enumerated() {
                    let name = isCollections ? collectionNames[index] : nonCollectionName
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
                    if usedExt == nil {
                        usedExt = targetExt
                    }
                }
            }
        }
        if !writtenIDs.isEmpty {
            // Clear the stale gallery list and write the PosterBoard refresh
            // flags so the gallery rescans the store and lists the new pack.
            refreshPosterBoardState(engine: engine, container: container, storeRoot: storeRoot)
        }
        return PosterInstallReport(ids: writtenIDs, ext: usedExt, written: writtenIDs.count)
    }

    // MARK: - Gallery refresh

    /// Empties PosterBoard's gallery listing cache and sets its refresh flags so
    /// the next time the gallery opens (after lock/unlock) it rescans the
    /// descriptor store instead of reusing the old list.
    static func resetCollections(engine: Hotd0gCore) throws {
        let container = try findContainer(engine: engine)
        let version = extensionVersion(engine: engine, container: container)
        let storeRoot = container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("PRBPosterExtensionDataStore", isDirectory: true)
            .appendingPathComponent(version, isDirectory: true)
        refreshPosterBoardState(engine: engine, container: container, storeRoot: storeRoot)
    }

    private static func refreshPosterBoardState(engine: Hotd0gCore, container: URL, storeRoot: URL) {
        clearGalleryCache(engine: engine, storeRoot: storeRoot)
        writePosterBoardRefreshFlags(engine: engine, container: container)
    }

    private static func clearGalleryCache(engine: Hotd0gCore, storeRoot: URL) {
        let galleryCache = storeRoot.appendingPathComponent("GalleryCache", isDirectory: true)
        _ = try? engine.ensureAccess(to: galleryCache.path, writable: true)
        guard engine.isDirectory(galleryCache.path) else { return }
        if let items = try? engine.listDirectory(galleryCache.path) {
            for item in items {
                try? engine.removeItem(galleryCache.appendingPathComponent(item).path)
            }
        }
    }

    /// Writes the unprotected preference keys PosterBoard checks when it loads
    /// its descriptor store: reset the file protections and, on iOS 26.4+, keep
    /// the modern Posters collections provider in the persisted provider list.
    private static func writePosterBoardRefreshFlags(engine: Hotd0gCore, container: URL) {
        let prefsDir = container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Preferences", isDirectory: true)
        try? engine.createDirectory(prefsDir.path)
        let prefsFile = prefsDir.appendingPathComponent("com.apple.PosterBoard.unprotectedUserDefaults.plist")
        var dict: [String: Any] = [:]
        if let existing = try? engine.readFile(prefsFile.path),
           let parsed = (try? PropertyListSerialization.propertyList(from: existing, options: [], format: nil)) as? [String: Any] {
            dict = parsed
        }
        dict["PBF_LOCALE_DID_CHANGE"] = false
        dict["PBF_RESET_FILE_PROTECTIONS"] = true

        let os = ProcessInfo.processInfo.operatingSystemVersion
        let modernOS = os.majorVersion > 26 || (os.majorVersion == 26 && os.minorVersion >= 4)
        if modernOS {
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

        if let output = try? PropertyListSerialization.data(
            fromPropertyList: dict,
            format: .binary,
            options: 0
        ) {
            try? engine.writeFile(prefsFile.path, data: output)
        }
    }

    // MARK: - Container discovery

    private static func findContainer(engine: Hotd0gCore) throws -> URL {
        let fm = FileManager.default
        var best: (url: URL, score: Int)?
        for root in containerRoots {
            _ = try? engine.ensureAccess(to: root, writable: false)
            guard let children = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for name in children.sorted() {
                let childPath = (root as NSString).appendingPathComponent(name)
                _ = try? engine.ensureAccess(to: childPath, writable: false)
                let storePath = (childPath as NSString).appendingPathComponent("Library/Application Support/PRBPosterExtensionDataStore")
                guard fm.fileExists(atPath: storePath) else { continue }
                _ = try? engine.ensureAccess(to: storePath, writable: false)
                let childURL = URL(fileURLWithPath: childPath, isDirectory: true)
                var score = 1
                if containerBundleID(engine: engine, container: childURL) == posterBoardBundleID { score += 4 }
                if hasExtensionStore(engine: engine, container: childURL) { score += 2 }
                if best == nil || score > best!.score {
                    best = (childURL, score)
                }
            }
        }
        if let best { return best.url }
        throw PosterInstallError.containerNotFound
    }

    private static func containerBundleID(engine: Hotd0gCore, container: URL) -> String? {
        for name in containerMetadataNames {
            let path = container.appendingPathComponent(name).path
            guard let data = try? engine.readFile(path),
                  let plist = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any],
                  let identifier = plist["MCMMetadataIdentifier"] as? String
            else { continue }
            return identifier
        }
        return nil
    }

    private static func hasExtensionStore(engine: Hotd0gCore, container: URL) -> Bool {
        let base = container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("PRBPosterExtensionDataStore", isDirectory: true)
        _ = try? engine.ensureAccess(to: base.path, writable: false)
        guard engine.isDirectory(base.path) else { return false }
        let names = (try? engine.listDirectory(base.path)) ?? []
        for name in names where Int(name) != nil {
            let extensions = base
                .appendingPathComponent(name, isDirectory: true)
                .appendingPathComponent("Extensions", isDirectory: true)
            _ = try? engine.ensureAccess(to: extensions.path, writable: false)
            if engine.isDirectory(extensions.path) { return true }
        }
        return false
    }

    private static func extensionVersion(engine: Hotd0gCore, container: URL) -> String {
        let base = container
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("PRBPosterExtensionDataStore", isDirectory: true)
        _ = try? engine.ensureAccess(to: base.path, writable: false)
        let names = (try? engine.listDirectory(base.path)) ?? []
        let numeric = names.compactMap { Int($0) }.sorted(by: >)
        let preferred = Int(defaultStoreVersion) ?? 61
        // PosterBoard's descriptor store lives in the "61" schema folder on
        // iOS 26–27; prefer it, then any other folder that has Extensions.
        for value in [preferred] + numeric.filter({ $0 != preferred }) {
            let extensions = base
                .appendingPathComponent(String(value), isDirectory: true)
                .appendingPathComponent("Extensions", isDirectory: true)
            _ = try? engine.ensureAccess(to: extensions.path, writable: false)
            if engine.isDirectory(extensions.path) { return String(value) }
        }
        return defaultStoreVersion
    }

    /// The Collections providers present on the device. Every existing provider
    /// receives the descriptor (each with its own descriptor UUID) so the pack
    /// shows up whichever provider PosterBoard reads on this iOS version.
    private static func collectionsTargetProviders(engine: Hotd0gCore, extensionsRoot: URL) -> [String] {
        var providers = collectionsProviders(engine: engine, extensionsRoot: extensionsRoot)
        if providers.isEmpty {
            let os = ProcessInfo.processInfo.operatingSystemVersion
            let modernOS = os.majorVersion > 26 || (os.majorVersion == 26 && os.minorVersion >= 4)
            let target = modernOS ? collectionsModern : collectionsLegacy
            providers = [target]
        }
        let preferred: String
        if let legacy = providers.first(where: { $0.caseInsensitiveCompare(collectionsLegacy) == .orderedSame }),
           hasProviderInfo(engine: engine, dir: extensionsRoot.appendingPathComponent(legacy, isDirectory: true)) {
            preferred = legacy
        } else if let modern = providers.first(where: { $0.caseInsensitiveCompare(collectionsModern) == .orderedSame }) {
            preferred = modern
        } else {
            preferred = providers[0]
        }
        for provider in providers {
            ensureProviderInfo(engine: engine, extensionsRoot: extensionsRoot, target: provider)
        }
        var ordered = [preferred]
        for provider in providers where provider.caseInsensitiveCompare(preferred) != .orderedSame {
            ordered.append(provider)
        }
        return ordered
    }

    /// Removes this pack's descriptors from every provider before a reinstall,
    /// so changing provider targets or names never leaves an old copy behind.
    private static func removeDescriptors(ids: [String], engine: Hotd0gCore, extensionsRoot: URL) {
        let unique = Set(ids.filter { !$0.isEmpty }.map { $0.uppercased() })
        guard !unique.isEmpty else { return }
        let providers = (try? engine.listDirectory(extensionsRoot.path)) ?? []
        for provider in providers {
            let descriptors = extensionsRoot
                .appendingPathComponent(provider, isDirectory: true)
                .appendingPathComponent("descriptors", isDirectory: true)
            _ = try? engine.ensureAccess(to: descriptors.path, writable: true)
            guard engine.isDirectory(descriptors.path) else { continue }
            let names = (try? engine.listDirectory(descriptors.path)) ?? []
            for name in names where unique.contains(name.uppercased()) {
                try? engine.removeItem(descriptors.appendingPathComponent(name).path)
            }
        }
    }

    // MARK: - Provider selection

    private static func collectionsProviders(engine: Hotd0gCore, extensionsRoot: URL) -> [String] {
        let names = (try? engine.listDirectory(extensionsRoot.path)) ?? []
        var providers: [String] = []
        for name in names where name.localizedCaseInsensitiveContains("CollectionsPoster") {
            let path = extensionsRoot.appendingPathComponent(name, isDirectory: true).path
            _ = try? engine.ensureAccess(to: path, writable: false)
            if engine.isDirectory(path) { providers.append(name) }
        }
        return providers
    }

    private static func descriptorNames(engine: Hotd0gCore, providerDir: URL) -> Set<String> {
        let descriptors = providerDir.appendingPathComponent("descriptors", isDirectory: true)
        _ = try? engine.ensureAccess(to: descriptors.path, writable: false)
        guard engine.isDirectory(descriptors.path) else { return [] }
        let names = (try? engine.listDirectory(descriptors.path)) ?? []
        return Set(names.map { $0.uppercased() })
    }

    /// Picks the Collections provider PosterBoard actually reads on this device
    /// and writes the descriptor there (one provider only). Writing the same
    /// descriptor into both the legacy WallpaperKit provider and the modern
    /// Posters provider makes PosterBoard trap in +[PFPosterCollection
    /// postersByUUID:] while it loads its store (Samae, GPL-3.0).
    private static func collectionsTarget(
        engine: Hotd0gCore,
        extensionsRoot: URL,
        knownIDs: [String]
    ) -> String {
        let providers = collectionsProviders(engine: engine, extensionsRoot: extensionsRoot)
        let legacy = providers.first { $0.caseInsensitiveCompare(collectionsLegacy) == .orderedSame }
        let modern = providers.first { $0.caseInsensitiveCompare(collectionsModern) == .orderedSame }
        let known = Set(knownIDs.map { $0.uppercased() })

        // The active provider is the one that already holds descriptors Jelly
        // did not install (system collections and earlier installs); the other
        // one only received mirrored copies from older builds.
        var stocked: [String] = []
        if !known.isEmpty {
            for provider in providers {
                let dir = extensionsRoot.appendingPathComponent(provider, isDirectory: true)
                if descriptorNames(engine: engine, providerDir: dir).contains(where: { !known.contains($0) }) {
                    stocked.append(provider)
                }
            }
        }

        let os = ProcessInfo.processInfo.operatingSystemVersion
        let modernExpected = os.majorVersion > 26 || (os.majorVersion == 26 && os.minorVersion >= 4)

        let target: String
        if stocked.count == 1 {
            target = stocked[0]
        } else if modernExpected {
            target = modern ?? legacy ?? collectionsModern
        } else if let legacy, hasProviderInfo(engine: engine, dir: extensionsRoot.appendingPathComponent(legacy, isDirectory: true)) {
            target = legacy
        } else if let modern {
            target = modern
        } else if let legacy {
            target = legacy
        } else {
            target = collectionsLegacy
        }
        ensureProviderInfo(engine: engine, extensionsRoot: extensionsRoot, target: target)
        return target
    }

    private static func hasProviderInfo(engine: Hotd0gCore, dir: URL) -> Bool {
        _ = try? engine.ensureAccess(to: dir.path, writable: false)
        return engine.itemExists(dir.appendingPathComponent("ProviderInfo.plist").path)
    }

    /// Makes sure the target provider has a ProviderInfo.plist, copying the
    /// other Collections provider's when one exists.
    private static func ensureProviderInfo(engine: Hotd0gCore, extensionsRoot: URL, target: String) {
        let targetDir = extensionsRoot.appendingPathComponent(target, isDirectory: true)
        try? engine.createDirectory(targetDir.path)
        _ = try? engine.ensureAccess(to: targetDir.path, writable: true)
        let info = targetDir.appendingPathComponent("ProviderInfo.plist")
        if engine.itemExists(info.path) { return }
        let otherExt = target.caseInsensitiveCompare(collectionsModern) == .orderedSame
            ? collectionsLegacy
            : collectionsModern
        let otherInfo = extensionsRoot
            .appendingPathComponent(otherExt, isDirectory: true)
            .appendingPathComponent("ProviderInfo.plist")
        if let data = try? engine.readFile(otherInfo.path), !data.isEmpty {
            try? engine.writeFile(info.path, data: data)
            return
        }
        if let data = try? NSKeyedArchiver.archivedData(
            withRootObject: [String: String](),
            requiringSecureCoding: false
        ) {
            try? engine.writeFile(info.path, data: data)
        }
    }

    /// Removes copies of Jelly's descriptors from the other Collections
    /// providers, keeping the copy in the active provider untouched.
    private static func removeCopies(
        of ids: [String],
        keeping targetExt: String,
        engine: Hotd0gCore,
        extensionsRoot: URL
    ) {
        let unique = Set(ids.filter { !$0.isEmpty }.map { $0.uppercased() })
        guard !unique.isEmpty else { return }
        let targetDescriptors = extensionsRoot
            .appendingPathComponent(targetExt, isDirectory: true)
            .appendingPathComponent("descriptors", isDirectory: true)
        _ = try? engine.ensureAccess(to: targetDescriptors.path, writable: false)
        let kept = Set(((try? engine.listDirectory(targetDescriptors.path)) ?? []).map { $0.uppercased() })
        guard !kept.isEmpty else { return }
        for provider in collectionsProviders(engine: engine, extensionsRoot: extensionsRoot)
            where provider.caseInsensitiveCompare(targetExt) != .orderedSame {
            let descriptors = extensionsRoot
                .appendingPathComponent(provider, isDirectory: true)
                .appendingPathComponent("descriptors", isDirectory: true)
            _ = try? engine.ensureAccess(to: descriptors.path, writable: true)
            guard engine.isDirectory(descriptors.path) else { continue }
            let names = (try? engine.listDirectory(descriptors.path)) ?? []
            for name in names {
                let upper = name.uppercased()
                if unique.contains(upper), kept.contains(upper) {
                    try? engine.removeItem(descriptors.appendingPathComponent(name).path)
                }
            }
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
    /// An optional salt gives each Collections provider its own UUID.
    private static func stableDescriptorName(for folder: URL, salt: String = "") -> String {
        var hasher = SHA256()
        if !salt.isEmpty {
            hasher.update(data: Data(salt.utf8))
        }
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
                setWallpaperIdentifier(newID, at: file)
            }
        }
    }

    /// Prepares a collections descriptor so PosterBoard renders it on this
    /// device: drops stale `.atx` snapshots, hardware product-type locks and a
    /// wildcard logical screen class.
    private static func normalizeCollectionsDescriptor(in root: URL) {
        let fm = FileManager.default
        let roleURL = root.appendingPathComponent("com.apple.posterkit.role.identifier")
        if !fm.fileExists(atPath: roleURL.path) {
            try? Data("PRPosterRoleLockScreen".utf8).write(to: roleURL)
        }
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

    /// Keeps the identifier's original plist type: packs and native wallpapers
    /// use either a string ("7365") or a number for the same key.
    private static func setWallpaperIdentifier(_ newID: Int, at file: URL) {
        let fm = FileManager.default
        guard let data = fm.contents(atPath: file.path),
              var plist = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any]
        else { return }
        if plist["identifier"] is String {
            plist["identifier"] = String(newID)
        } else {
            plist["identifier"] = newID
        }
        guard let output = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) else { return }
        try? output.write(to: file)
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
