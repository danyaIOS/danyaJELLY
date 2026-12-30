//
//  TendiesStore.swift
//  Jelly
//
//  Persistent vault for .tendies animated wallpaper packs.
//  Imported files are copied into Application Support/Jelly/TendiesVault,
//  so they stay in the app across launches and updates.
//

import Foundation
import SwiftUI
import ZIPFoundation
import ImageIO
import UIKit

struct WallpaperPack: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    let fileName: String
    let importedAt: Date
    var descriptorCount: Int
    var previewFile: String?
    var installedDescriptorIDs: [String]
    var installedExt: String?
    var installedAt: Date?
    var author: String?
    var sourceURL: String?

    var isInstalled: Bool { !installedDescriptorIDs.isEmpty }
}

enum TendiesError: LocalizedError {
    case notArchive
    case noDescriptors(String)
    case storageFailed(String)

    var errorDescription: String? {
        switch self {
        case .notArchive:
            return "The file is not a valid .tendies archive"
        case .noDescriptors(let summary):
            if summary.isEmpty {
                return "No wallpaper descriptors were found in the archive"
            }
            return "No wallpaper descriptors were found in the archive. Contents: \(summary)"
        case .storageFailed(let reason):
            return reason
        }
    }
}

struct StoreAlert: Identifiable {
    let id = UUID()
    let titleKey: String
    let messageKey: String?
    let detail: String?
}

struct InstallGuide: Identifiable {
    let id = UUID()
    let name: String
    let descriptorCount: Int
    let provider: String
    let ids: [String]
    let justInstalled: Bool
}

struct TendiesDescriptorGroup {
    let ext: String
    let folders: [URL]
}

enum TendiesInspector {
    static let descriptorMarkerName = "com.apple.posterkit.provider.descriptor.identifier"
    static let collectionsExt = "com.apple.WallpaperKit.CollectionsPoster"
    static let collectionsModernExt = "com.apple.Posters.CollectionsPosterApp"
    static let photosExt = "com.apple.PhotosUIPrivate.PhotosPosterProvider"
    static let mercuryExt = "com.apple.MercuryPoster"
    private static let junkNames: Set<String> = [
        ".ds_store", "__macosx", ".localized", "thumbs.db", "desktop.ini",
        ".spotlight-v100", ".trashes", ".fseventsd", ".apdisk"
    ]

    static func isJunk(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        if junkNames.contains(name.lowercased()) { return true }
        return name.hasPrefix("._")
    }

    private static func isDirectory(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        return exists && isDir.boolValue
    }

    static func purgeJunk(in root: URL) {
        let fm = FileManager.default
        guard let walker = fm.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: []) else { return }
        var junk: [URL] = []
        for case let item as URL in walker where isJunk(item) {
            junk.append(item)
            if isDirectory(item) { walker.skipDescendants() }
        }
        for item in junk {
            try? fm.removeItem(at: item)
        }
    }

    static func unwrap(_ root: URL) -> URL {
        let fm = FileManager.default
        var current = root
        for _ in 0..<3 {
            let items = ((try? fm.contentsOfDirectory(at: current, includingPropertiesForKeys: [.isDirectoryKey], options: [])) ?? [])
                .filter { !isJunk($0) }
            guard items.count == 1, let only = items.first, isDirectory(only) else { break }
            let name = only.lastPathComponent.lowercased()
            if name == "container" { break }
            current = only
        }
        return current
    }

    static func isDescriptorFolder(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.appendingPathComponent(descriptorMarkerName).path)
    }

    static func findDescriptors(in root: URL) -> [TendiesDescriptorGroup] {
        let fm = FileManager.default
        var result: [String: [URL]] = [:]
        // Never unwrap past the descriptor itself: scan from the archive root
        // and also check the root itself, since the enumerator only yields descendants.
        let start = root
        if isDescriptorFolder(start) || hasVersionsFolder(start) {
            return [TendiesDescriptorGroup(ext: extensionHint(for: start), folders: [start])]
        }
        let top = ((try? fm.contentsOfDirectory(at: start, includingPropertiesForKeys: [.isDirectoryKey], options: [])) ?? [])
            .filter { !isJunk($0) }

        // 1. Packs that ship a full "container" tree.
        if let container = top.first(where: { $0.lastPathComponent.lowercased() == "container" }),
           isDirectory(container) {
            let extDir = extensionsRoot(container: container)
            if fm.fileExists(atPath: extDir.path) {
                for ext in (try? fm.contentsOfDirectory(at: extDir, includingPropertiesForKeys: [.isDirectoryKey], options: [])) ?? []
                where !isJunk(ext) && isDirectory(ext) {
                    let descriptors = ext.appendingPathComponent("descriptors")
                    if fm.fileExists(atPath: descriptors.path) {
                        result[ext.lastPathComponent, default: []].append(contentsOf: descriptorFolders(in: descriptors))
                    }
                }
                if !result.isEmpty { return groups(from: result) }
            }
        }

        // 2. Any folder whose name mentions "descriptor": either a container of
        //    descriptor bundles or a descriptor bundle itself.
        if let walker = fm.enumerator(
            at: start,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for case let dir as URL in walker {
                guard !isJunk(dir), isDirectory(dir) else { continue }
                let lower = dir.lastPathComponent.lowercased()
                guard lower.contains("descriptor") else { continue }
                let ext = extensionHint(for: dir)
                if isDescriptorFolder(dir) || hasVersionsFolder(dir) {
                    result[ext, default: []].append(dir)
                } else {
                    let children = descriptorFolders(in: dir)
                    if !children.isEmpty {
                        result[ext, default: []].append(contentsOf: children)
                    }
                }
                walker.skipDescendants()
            }
        }
        if !result.isEmpty { return groups(from: result) }

        // 3. Fallback: descriptor bundles recognised by the marker file or by
        //    their versions folder (packs without a named descriptor folder).
        if let walker = fm.enumerator(
            at: start,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for case let dir as URL in walker {
                guard !isJunk(dir), isDirectory(dir) else { continue }
                if isDescriptorFolder(dir) || hasVersionsFolder(dir) {
                    result[extensionHint(for: dir), default: []].append(dir)
                    walker.skipDescendants()
                }
            }
        }
        return groups(from: result)
    }

    private static func hasVersionsFolder(_ dir: URL) -> Bool {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: []
        ) else { return false }
        return children.contains { $0.lastPathComponent.lowercased() == "versions" && isDirectory($0) }
    }

    /// Extracts a nested .tendies/.zip when the outer archive only wraps it.
    static func expandNestedIfNeeded(_ root: URL) -> URL {
        let fm = FileManager.default
        if !findDescriptors(in: root).isEmpty { return root }
        guard let walker = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return root }
        var nested: [URL] = []
        for case let file as URL in walker {
            let ext = file.pathExtension.lowercased()
            guard ext == "zip" || ext == "tendies" else { continue }
            guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
            nested.append(file)
        }
        for archive in nested.prefix(3) {
            let dir = archive.deletingLastPathComponent()
                .appendingPathComponent("expanded-\(UUID().uuidString)", isDirectory: true)
            guard (try? fm.unzipItem(at: archive, to: dir)) != nil else { continue }
            purgeJunk(in: dir)
            if !findDescriptors(in: dir).isEmpty {
                return dir
            }
        }
        return root
    }

    /// Short two-level listing of the archive contents for error messages.
    static func structureSummary(_ root: URL) -> String {
        let fm = FileManager.default
        var parts: [String] = []
        func walk(_ url: URL, prefix: String, depth: Int) {
            guard depth <= 2, parts.count < 18 else { return }
            let items = ((try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [])) ?? [])
                .filter { !isJunk($0) }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            for item in items {
                guard parts.count < 18 else { break }
                let isDir = isDirectory(item)
                parts.append(prefix + item.lastPathComponent + (isDir ? "/" : ""))
                if isDir {
                    walk(item, prefix: prefix + item.lastPathComponent + "/", depth: depth + 1)
                }
            }
        }
        walk(root, prefix: "", depth: 0)
        return parts.joined(separator: ", ")
    }

    private static func groups(from dictionary: [String: [URL]]) -> [TendiesDescriptorGroup] {
        dictionary
            .filter { !$0.value.isEmpty }
            .map { TendiesDescriptorGroup(ext: $0.key, folders: $0.value) }
            .sorted { $0.ext < $1.ext }
    }

    private static func descriptorFolders(in dir: URL) -> [URL] {
        let fm = FileManager.default
        return ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey], options: [])) ?? [])
            .filter { !isJunk($0) && isDirectory($0) }
    }

    private static func extensionsRoot(container: URL) -> URL {
        let fm = FileManager.default
        let support = container.appendingPathComponent("Library/Application Support/PRBPosterExtensionDataStore")
        if let versions = try? fm.contentsOfDirectory(at: support, includingPropertiesForKeys: nil, options: []) {
            for version in versions {
                let extensions = version.appendingPathComponent("Extensions")
                if fm.fileExists(atPath: extensions.path) { return extensions }
            }
        }
        return support.appendingPathComponent("61/Extensions")
    }

    private static func extensionHint(for dir: URL) -> String {
        let components = dir.pathComponents
        if let index = components.firstIndex(where: { $0.lowercased() == "extensions" }),
           index + 1 < components.count {
            let ext = components[index + 1]
            if ext.hasPrefix("com.apple.") { return ext }
        }
        let path = dir.path.lowercased()
        let name = dir.lastPathComponent.lowercased()
        if path.contains("mercury") || name.contains("mercury") { return mercuryExt }
        if path.contains("photosposterprovider") || path.contains("posteruiprivate") ||
            path.contains("video") || name.contains("video") ||
            FileManager.default.fileExists(atPath: dir.appendingPathComponent("VideoCAML").path) {
            return photosExt
        }
        return collectionsExt
    }

    /// Builds a JPEG thumbnail from the best-looking image inside a pack.
    static func makePreview(in root: URL) -> Data? {
        let fm = FileManager.default
        let allowed: Set<String> = ["png", "jpg", "jpeg", "heic", "heif", "webp"]
        guard let walker = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: []
        ) else { return nil }

        var bestScore = Int.min
        var bestSize = -1
        var bestURL: URL?
        for case let file as URL in walker {
            let ext = file.pathExtension.lowercased()
            guard allowed.contains(ext),
                  let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  values.isRegularFile == true else { continue }
            let size = values.fileSize ?? 0
            guard size >= 4096 else { continue }
            let lower = file.path.lowercased()
            var score = 10
            if lower.contains("background") || lower.contains("lock") { score += 40 }
            if lower.contains("hero") || lower.contains("poster") || lower.contains("frame_0") { score += 25 }
            if lower.contains("floating") || lower.contains("emitter") || lower.contains("particle") { score -= 30 }
            if lower.contains("thumbnail") { score += 15 }
            if score > bestScore || (score == bestScore && size > bestSize) {
                bestScore = score
                bestSize = size
                bestURL = file
            }
        }

        guard let sourceURL = bestURL,
              let source = CGImageSourceCreateWithURL(sourceURL as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: false,
            kCGImageSourceThumbnailMaxPixelSize: 720
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.8)
    }
}

enum TendiesImporter {
    private static let fm = FileManager.default

    static func importPack(
        from url: URL,
        vaultRoot: URL,
        preferredName: String? = nil,
        author: String? = nil,
        sourceURL: String? = nil
    ) throws -> WallpaperPack {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        let header = try? Data(contentsOf: url, options: [.mappedIfSafe]).prefix(2)
        guard let header, header.count == 2, header[header.startIndex] == 0x50, header[header.startIndex + 1] == 0x4B else {
            throw TendiesError.notArchive
        }

        let id = UUID().uuidString
        let directory = vaultRoot.appendingPathComponent(id, isDirectory: true)
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            let originalName = url.lastPathComponent.isEmpty ? "wallpaper.tendies" : url.lastPathComponent
            let storedName = originalName
            let storedURL = directory.appendingPathComponent(storedName)
            try fm.copyItem(at: url, to: storedURL)

            let unpacked = directory.appendingPathComponent("unpacked", isDirectory: true)
            try fm.createDirectory(at: unpacked, withIntermediateDirectories: true)
            defer { try? fm.removeItem(at: unpacked) }
            do {
                try fm.unzipItem(at: storedURL, to: unpacked)
            } catch {
                throw TendiesError.notArchive
            }
            TendiesInspector.purgeJunk(in: unpacked)
            let scanRoot = TendiesInspector.expandNestedIfNeeded(unpacked)

            let groups = TendiesInspector.findDescriptors(in: scanRoot)
            let descriptorCount = groups.reduce(0) { $0 + $1.folders.count }
            guard descriptorCount > 0 else {
                throw TendiesError.noDescriptors(TendiesInspector.structureSummary(scanRoot))
            }

            var previewName: String?
            if let previewData = TendiesInspector.makePreview(in: scanRoot) {
                let name = "preview.jpg"
                try? previewData.write(to: directory.appendingPathComponent(name))
                previewName = name
            }

            let baseName = (originalName as NSString).deletingPathExtension
            let catalogName = preferredName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return WallpaperPack(
                id: id,
                name: !catalogName.isEmpty ? catalogName : (baseName.isEmpty ? "Wallpaper" : baseName),
                fileName: storedName,
                importedAt: Date(),
                descriptorCount: descriptorCount,
                previewFile: previewName,
                installedDescriptorIDs: [],
                installedExt: nil,
                installedAt: nil,
                author: author,
                sourceURL: sourceURL
            )
        } catch {
            try? fm.removeItem(at: directory)
            throw error
        }
    }
}

@MainActor
final class TendiesStore: ObservableObject {
    @Published private(set) var packs: [WallpaperPack] = []
    @Published private(set) var importingCount = 0
    @Published var installingPackID: String?
    @Published var alert: StoreAlert?
    @Published var installGuide: InstallGuide?

    let vaultRoot: URL
    private let fm = FileManager.default
    private var indexURL: URL { vaultRoot.appendingPathComponent("index.json") }
    @Published private var previews: [String: UIImage] = [:]
    private var previewLoading: Set<String> = []

    init() {
        let base = (try? fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        vaultRoot = base
            .appendingPathComponent("Jelly", isDirectory: true)
            .appendingPathComponent("TendiesVault", isDirectory: true)
        try? fm.createDirectory(at: vaultRoot, withIntermediateDirectories: true)
        loadIndex()
    }

    private func loadIndex() {
        guard let data = try? Data(contentsOf: indexURL),
              let list = try? JSONDecoder().decode([WallpaperPack].self, from: data) else {
            packs = []
            return
        }
        packs = list.sorted { $0.importedAt > $1.importedAt }
    }

    private func saveIndex() {
        guard let data = try? JSONEncoder().encode(packs) else { return }
        try? fm.createDirectory(at: vaultRoot, withIntermediateDirectories: true)
        try? data.write(to: indexURL, options: [.atomic])
    }

    var isImporting: Bool { importingCount > 0 }

    func vaultFileURL(for pack: WallpaperPack) -> URL {
        vaultRoot.appendingPathComponent(pack.id, isDirectory: true).appendingPathComponent(pack.fileName)
    }

    /// Returns the cached grid thumbnail right away when it is ready, or starts
    /// loading and downscaling it in the background so scrolling never blocks
    /// the main thread on JPEG decoding.
    func previewImage(for pack: WallpaperPack) -> UIImage? {
        if let cached = previews[pack.id] { return cached }
        schedulePreviewLoad(for: pack)
        return nil
    }

    private func schedulePreviewLoad(for pack: WallpaperPack) {
        guard let previewFile = pack.previewFile,
              !previewLoading.contains(pack.id) else { return }
        previewLoading.insert(pack.id)
        let id = pack.id
        let url = vaultRoot
            .appendingPathComponent(id, isDirectory: true)
            .appendingPathComponent(previewFile)
        Task {
            let image = await Task.detached(priority: .utility) {
                TendiesStore.downscaledPreview(at: url)
            }.value
            previewLoading.remove(id)
            guard let image, packs.contains(where: { $0.id == id }) else { return }
            previews[id] = image
        }
    }

    private nonisolated static func downscaledPreview(at url: URL, maxPixel: CGFloat = 420) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return UIImage(contentsOfFile: url.path)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return UIImage(contentsOfFile: url.path)
        }
        return UIImage(cgImage: cgImage)
    }

    func importPacks(from urls: [URL]) {
        let validURLs = urls.filter { $0.isFileURL }
        guard !validURLs.isEmpty else { return }
        importingCount += validURLs.count
        let vault = vaultRoot
        Task {
            var imported: [WallpaperPack] = []
            var failureDetail: String?
            for url in validURLs {
                let result = await Task.detached(priority: .userInitiated) { () -> Result<WallpaperPack, Error> in
                    Result { try TendiesImporter.importPack(from: url, vaultRoot: vault) }
                }.value
                switch result {
                case .success(let pack):
                    imported.append(pack)
                case .failure(let error):
                    failureDetail = error.localizedDescription
                }
                importingCount = max(0, importingCount - 1)
            }
            if !imported.isEmpty {
                packs.insert(contentsOf: imported, at: 0)
                saveIndex()
                alert = StoreAlert(titleKey: "wallpaper_import_success", messageKey: nil, detail: nil)
            } else if let failureDetail {
                alert = StoreAlert(titleKey: "wallpaper_import_failed", messageKey: nil, detail: failureDetail)
            }
        }
    }

    func delete(_ pack: WallpaperPack) {
        let directory = vaultRoot.appendingPathComponent(pack.id, isDirectory: true)
        do {
            if fm.fileExists(atPath: directory.path) {
                let preview = previews[pack.id]
                if !RecentlyDeletedManager.addWallpaper(pack: pack, directory: directory, previewImage: preview) {
                    try fm.removeItem(at: directory)
                }
            }
            previews.removeValue(forKey: pack.id)
            packs.removeAll { $0.id == pack.id }
            saveIndex()
        } catch {
            alert = StoreAlert(titleKey: "wallpaper_delete_error", messageKey: nil, detail: error.localizedDescription)
        }
    }

    /// Re-reads the vault after items were restored from «Недавно удалённые».
    func reloadFromDisk() {
        previews.removeAll()
        previewLoading.removeAll()
        loadIndex()
    }

    func install(_ pack: WallpaperPack, engine: Hotd0gEngine) {
        guard engine.isActive else {
            alert = StoreAlert(titleKey: "wallpaper_engine_needed", messageKey: nil, detail: nil)
            return
        }
        guard installingPackID == nil else { return }
        installingPackID = pack.id
        let vault = vaultRoot
        let core = engine.core
        let knownIDs = packs.flatMap { $0.installedDescriptorIDs }
        let knownGroups = packs.map { $0.installedDescriptorIDs }
        let replacingIDs = pack.installedDescriptorIDs
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<PosterInstallReport, Error> in
                Result {
                    try PosterBoardInstaller.install(
                        pack: pack,
                        vaultRoot: vault,
                        knownIDs: knownIDs,
                        knownGroups: knownGroups,
                        replacingIDs: replacingIDs,
                        engine: core
                    )
                }
            }.value
            installingPackID = nil
            switch result {
            case .success(let report):
                if let index = packs.firstIndex(where: { $0.id == pack.id }) {
                    packs[index].installedDescriptorIDs = report.ids
                    packs[index].installedExt = report.ext
                    packs[index].installedAt = Date()
                    saveIndex()
                }
                installGuide = InstallGuide(
                    name: pack.name,
                    descriptorCount: report.written,
                    provider: report.ext ?? "",
                    ids: report.ids,
                    justInstalled: true
                )
            case .failure(let error):
                alert = StoreAlert(titleKey: "wallpaper_apply_failed", messageKey: nil, detail: error.localizedDescription)
            }
        }
    }

    func showGuide(for pack: WallpaperPack) {
        installGuide = InstallGuide(
            name: pack.name,
            descriptorCount: pack.installedDescriptorIDs.count,
            provider: pack.installedExt ?? "",
            ids: pack.installedDescriptorIDs,
            justInstalled: false
        )
    }

    /// Guide shown from Settings without touching the global sheet state.
    func makeGuide(loc: Localizer) -> InstallGuide {
        if let pack = packs.first(where: { $0.isInstalled }) {
            return InstallGuide(
                name: pack.name,
                descriptorCount: pack.installedDescriptorIDs.count,
                provider: pack.installedExt ?? "",
                ids: pack.installedDescriptorIDs,
                justInstalled: false
            )
        }
        return InstallGuide(
            name: loc.t("wallpaper_guide_any_pack"),
            descriptorCount: 0,
            provider: "Collections",
            ids: [],
            justInstalled: false
        )
    }

    // MARK: - Catalog downloads

    func pack(for item: WallpaperCatalogItem) -> WallpaperPack? {
        packs.first { $0.sourceURL == item.fileURL.absoluteString }
    }

    /// Downloads a catalog .tendies file into the Jelly vault and adds it to
    /// the library. The returned pack is ready to install.
    func downloadCatalogItem(_ item: WallpaperCatalogItem) async -> Result<WallpaperPack, Error> {
        do {
            var request = URLRequest(url: item.fileURL)
            request.timeoutInterval = 60
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            guard !data.isEmpty else { throw URLError(.zeroByteResource) }

            let tempName = "\(UUID().uuidString).tendies"
            let tempURL = fm.temporaryDirectory.appendingPathComponent(tempName)
            try data.write(to: tempURL, options: .atomic)

            let vault = vaultRoot
            let result = await Task.detached(priority: .userInitiated) { () -> Result<WallpaperPack, Error> in
                defer { try? FileManager.default.removeItem(at: tempURL) }
                return Result {
                    try TendiesImporter.importPack(
                        from: tempURL,
                        vaultRoot: vault,
                        preferredName: item.name,
                        author: item.creator,
                        sourceURL: item.fileURL.absoluteString
                    )
                }
            }.value

            if case .success(let pack) = result {
                packs.insert(pack, at: 0)
                saveIndex()
            }
            return result
        } catch {
            return .failure(error)
        }
    }

    func localFileSize(for pack: WallpaperPack) -> Int64? {
        guard let attrs = try? fm.attributesOfItem(atPath: vaultFileURL(for: pack).path),
              let number = attrs[.size] as? NSNumber else { return nil }
        return number.int64Value
    }

    static func formattedSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    func deleteAll() {
        for pack in packs {
            let directory = vaultRoot.appendingPathComponent(pack.id, isDirectory: true)
            try? fm.removeItem(at: directory)
        }
        previews.removeAll()
        packs = []
        saveIndex()
    }
}
