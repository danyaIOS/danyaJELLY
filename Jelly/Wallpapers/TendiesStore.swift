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

    var isInstalled: Bool { !installedDescriptorIDs.isEmpty }
}

enum TendiesError: LocalizedError {
    case notArchive
    case noDescriptors
    case storageFailed(String)

    var errorDescription: String? {
        switch self {
        case .notArchive:
            return "The file is not a valid .tendies archive"
        case .noDescriptors:
            return "No wallpaper descriptors were found in the archive"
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

enum TendiesInspector {
    static let descriptorMarkerName = "com.apple.posterkit.provider.descriptor.identifier"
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

    static func findDescriptors(in root: URL) -> [URL] {
        let start = unwrap(root)
        var result: [URL] = []
        guard let walker = FileManager.default.enumerator(
            at: start,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }
        for case let item as URL in walker {
            guard !isJunk(item), isDirectory(item) else { continue }
            if isDescriptorFolder(item) {
                result.append(item)
                walker.skipDescendants()
            }
        }
        return result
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

    static func importPack(from url: URL, vaultRoot: URL) throws -> WallpaperPack {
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

            let descriptors = TendiesInspector.findDescriptors(in: unpacked)
            guard !descriptors.isEmpty else {
                throw TendiesError.noDescriptors
            }

            var previewName: String?
            if let previewData = TendiesInspector.makePreview(in: unpacked) {
                let name = "preview.jpg"
                try? previewData.write(to: directory.appendingPathComponent(name))
                previewName = name
            }

            let baseName = (originalName as NSString).deletingPathExtension
            return WallpaperPack(
                id: id,
                name: baseName.isEmpty ? "Wallpaper" : baseName,
                fileName: storedName,
                importedAt: Date(),
                descriptorCount: descriptors.count,
                previewFile: previewName,
                installedDescriptorIDs: [],
                installedExt: nil,
                installedAt: nil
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

    let vaultRoot: URL
    private let fm = FileManager.default
    private var indexURL: URL { vaultRoot.appendingPathComponent("index.json") }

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

    func previewImage(for pack: WallpaperPack) -> UIImage? {
        guard let previewFile = pack.previewFile else { return nil }
        let url = vaultRoot
            .appendingPathComponent(pack.id, isDirectory: true)
            .appendingPathComponent(previewFile)
        return UIImage(contentsOfFile: url.path)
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
                try fm.removeItem(at: directory)
            }
            packs.removeAll { $0.id == pack.id }
            saveIndex()
        } catch {
            alert = StoreAlert(titleKey: "wallpaper_delete_error", messageKey: nil, detail: error.localizedDescription)
        }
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
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<PosterInstallReport, Error> in
                Result { try PosterBoardInstaller.install(pack: pack, vaultRoot: vault, engine: core) }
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
                alert = StoreAlert(
                    titleKey: "wallpaper_apply_success",
                    messageKey: "wallpaper_apply_success_detail",
                    detail: nil
                )
            case .failure(let error):
                alert = StoreAlert(titleKey: "wallpaper_apply_failed", messageKey: nil, detail: error.localizedDescription)
            }
        }
    }
}
