//
//  RecentlyDeleted.swift
//  Jelly
//
//  «Недавно удалённые»: deleted wallpapers, passcode themes and Wallet backup
//  originals are kept here with a preview, their source and enough data to
//  put them back into their own storage.
//

import Foundation
import UIKit
import ImageIO

enum TrashKind: String, Codable {
    case wallpaper
    case passcode
    case walletBackup
    case walletDesign

    var sourceKey: String {
        switch self {
        case .wallpaper: return "trash_source_wallpaper"
        case .passcode: return "trash_source_passcode"
        case .walletBackup: return "trash_source_wallet"
        case .walletDesign: return "trash_source_wallet_design"
        }
    }

    var icon: String {
        switch self {
        case .wallpaper: return "photo.stack.fill"
        case .passcode: return "circle.grid.3x3.fill"
        case .walletBackup: return "creditcard.fill"
        case .walletDesign: return "rectangle.stack.fill"
        }
    }
}

struct TrashItem: Codable, Identifiable, Equatable {
    let id: String
    let kind: TrashKind
    let title: String
    let subtitle: String
    let deletedAt: Date
    var wallpaper: WallpaperPack?
    var passcode: PasscodeTheme?
    var walletCardID: String?
    var walletBackupName: String?
    var walletCardName: String?
    var walletDesign: WalletSavedCard?
}

enum RecentlyDeletedManager {
    private static let fm = FileManager.default

    private static var appSupport: URL {
        (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
    }

    static var root: URL {
        appSupport
            .appendingPathComponent("Jelly", isDirectory: true)
            .appendingPathComponent("RecentlyDeleted", isDirectory: true)
    }

    static func items() -> [TrashItem] {
        guard let dirs = try? fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        var result: [TrashItem] = []
        for dir in dirs {
            let meta = dir.appendingPathComponent("item.json")
            if let data = try? Data(contentsOf: meta),
               let item = try? JSONDecoder().decode(TrashItem.self, from: data) {
                result.append(item)
            }
        }
        return result.sorted { $0.deletedAt > $1.deletedAt }
    }

    static func count() -> Int {
        items().count
    }

    static func directory(for id: String) -> URL {
        root.appendingPathComponent(id, isDirectory: true)
    }

    static func previewURL(for item: TrashItem) -> URL {
        directory(for: item.id).appendingPathComponent("preview.png")
    }

    static func loadPreview(for item: TrashItem) -> UIImage? {
        UIImage(contentsOfFile: previewURL(for: item).path)
    }

    // MARK: - Adding

    static func addWallpaper(pack: WallpaperPack, directory: URL, previewImage: UIImage?) -> Bool {
        let id = UUID().uuidString
        let itemDir = self.directory(for: id)
        do {
            try fm.createDirectory(at: itemDir, withIntermediateDirectories: true)
            let payload = itemDir.appendingPathComponent("payload", isDirectory: true)
            if fm.fileExists(atPath: directory.path) {
                try fm.moveItem(at: directory, to: payload)
            } else {
                try fm.createDirectory(at: payload, withIntermediateDirectories: true)
            }
            var preview = previewImage
            if preview == nil, let name = pack.previewFile {
                preview = thumbnailImage(at: payload.appendingPathComponent(name))
            }
            writePreview(preview, to: itemDir)
            let item = TrashItem(
                id: id,
                kind: .wallpaper,
                title: pack.name,
                subtitle: pack.author ?? "",
                deletedAt: Date(),
                wallpaper: pack
            )
            try save(item, in: itemDir)
            return true
        } catch {
            try? fm.removeItem(at: itemDir)
            return false
        }
    }

    static func addPasscode(theme: PasscodeTheme, directory: URL, previewImage: UIImage?) -> Bool {
        let id = UUID().uuidString
        let itemDir = self.directory(for: id)
        do {
            try fm.createDirectory(at: itemDir, withIntermediateDirectories: true)
            let payload = itemDir.appendingPathComponent("payload", isDirectory: true)
            if fm.fileExists(atPath: directory.path) {
                try fm.moveItem(at: directory, to: payload)
            } else {
                try fm.createDirectory(at: payload, withIntermediateDirectories: true)
            }
            var preview = previewImage
            if preview == nil, let name = theme.previewFile {
                preview = thumbnailImage(at: payload.appendingPathComponent(name))
            }
            if preview == nil, let digit = theme.keyFiles["5"] {
                preview = thumbnailImage(at: payload.appendingPathComponent(digit))
            }
            writePreview(preview, to: itemDir)
            let item = TrashItem(
                id: id,
                kind: .passcode,
                title: theme.name,
                subtitle: theme.author ?? "",
                deletedAt: Date(),
                passcode: theme
            )
            try save(item, in: itemDir)
            return true
        } catch {
            try? fm.removeItem(at: itemDir)
            return false
        }
    }

    static func addWalletBackup(cardID: String, cardName: String, name: String, fileURL: URL) -> Bool {
        guard fm.fileExists(atPath: fileURL.path) else { return false }
        let id = UUID().uuidString
        let itemDir = self.directory(for: id)
        do {
            try fm.createDirectory(at: itemDir, withIntermediateDirectories: true)
            let payload = itemDir.appendingPathComponent("payload", isDirectory: true)
            try fm.createDirectory(at: payload, withIntermediateDirectories: true)
            let destination = payload.appendingPathComponent(name)
            try fm.moveItem(at: fileURL, to: destination)
            writePreview(thumbnailImage(at: destination), to: itemDir)
            let item = TrashItem(
                id: id,
                kind: .walletBackup,
                title: cardName.isEmpty ? name : cardName,
                subtitle: name,
                deletedAt: Date(),
                walletCardID: cardID,
                walletBackupName: name,
                walletCardName: cardName
            )
            try save(item, in: itemDir)
            return true
        } catch {
            try? fm.removeItem(at: itemDir)
            return false
        }
    }

    static func addWalletDesign(design: WalletSavedCard, fileURL: URL, previewImage: UIImage?) -> Bool {
        guard fm.fileExists(atPath: fileURL.path) else { return false }
        let id = UUID().uuidString
        let itemDir = self.directory(for: id)
        do {
            try fm.createDirectory(at: itemDir, withIntermediateDirectories: true)
            let payload = itemDir.appendingPathComponent("payload", isDirectory: true)
            try fm.createDirectory(at: payload, withIntermediateDirectories: true)
            let destination = payload.appendingPathComponent(design.fileName)
            try fm.moveItem(at: fileURL, to: destination)
            var preview = previewImage
            if preview == nil {
                preview = thumbnailImage(at: destination)
            }
            writePreview(preview, to: itemDir)
            let item = TrashItem(
                id: id,
                kind: .walletDesign,
                title: design.name,
                subtitle: "",
                deletedAt: Date(),
                walletDesign: design
            )
            try save(item, in: itemDir)
            return true
        } catch {
            try? fm.removeItem(at: itemDir)
            return false
        }
    }

    // MARK: - Restore / delete

    static func restore(_ item: TrashItem) throws {
        let itemDir = directory(for: item.id)
        let payload = itemDir.appendingPathComponent("payload", isDirectory: true)
        switch item.kind {
        case .wallpaper:
            guard let pack = item.wallpaper else { return }
            let vault = appSupport
                .appendingPathComponent("Jelly", isDirectory: true)
                .appendingPathComponent("TendiesVault", isDirectory: true)
            try fm.createDirectory(at: vault, withIntermediateDirectories: true)
            let destination = vault.appendingPathComponent(pack.id, isDirectory: true)
            if fm.fileExists(atPath: destination.path) {
                try fm.removeItem(at: destination)
            }
            if fm.fileExists(atPath: payload.path) {
                try fm.moveItem(at: payload, to: destination)
            }
            let indexURL = vault.appendingPathComponent("index.json")
            var list: [WallpaperPack] = []
            if let data = try? Data(contentsOf: indexURL),
               let decoded = try? JSONDecoder().decode([WallpaperPack].self, from: data) {
                list = decoded
            }
            if !list.contains(where: { $0.id == pack.id }) {
                list.insert(pack, at: 0)
            }
            if let data = try? JSONEncoder().encode(list) {
                try? data.write(to: indexURL, options: .atomic)
            }
        case .passcode:
            guard let theme = item.passcode else { return }
            let vault = appSupport
                .appendingPathComponent("Jelly", isDirectory: true)
                .appendingPathComponent("PasscodeVault", isDirectory: true)
            try fm.createDirectory(at: vault, withIntermediateDirectories: true)
            let destination = vault.appendingPathComponent(theme.id, isDirectory: true)
            if fm.fileExists(atPath: destination.path) {
                try fm.removeItem(at: destination)
            }
            if fm.fileExists(atPath: payload.path) {
                try fm.moveItem(at: payload, to: destination)
            }
            let indexURL = vault.appendingPathComponent("index.json")
            var list: [PasscodeTheme] = []
            if let data = try? Data(contentsOf: indexURL),
               let decoded = try? JSONDecoder().decode([PasscodeTheme].self, from: data) {
                list = decoded
            }
            if !list.contains(where: { $0.id == theme.id }) {
                list.insert(theme, at: 0)
            }
            if let data = try? JSONEncoder().encode(list) {
                try? data.write(to: indexURL, options: .atomic)
            }
        case .walletBackup:
            guard let cardID = item.walletCardID, let name = item.walletBackupName else { return }
            let source = payload.appendingPathComponent(name)
            guard fm.fileExists(atPath: source.path) else {
                throw NSError(domain: "JellyTrash", code: 1, userInfo: [NSLocalizedDescriptionKey: "Backup file is missing"])
            }
            try WalletInstaller.restoreBackupFile(cardID: cardID, name: name, sourceURL: source)
        case .walletDesign:
            guard let design = item.walletDesign else { return }
            let vault = appSupport
                .appendingPathComponent("Jelly", isDirectory: true)
                .appendingPathComponent("WalletMyCards", isDirectory: true)
            try fm.createDirectory(at: vault, withIntermediateDirectories: true)
            let destination = vault.appendingPathComponent(design.fileName)
            if fm.fileExists(atPath: destination.path) {
                try fm.removeItem(at: destination)
            }
            let source = payload.appendingPathComponent(design.fileName)
            if fm.fileExists(atPath: source.path) {
                try fm.moveItem(at: source, to: destination)
            }
            let indexURL = vault.appendingPathComponent("index.json")
            var list: [WalletSavedCard] = []
            if let data = try? Data(contentsOf: indexURL),
               let decoded = try? JSONDecoder().decode([WalletSavedCard].self, from: data) {
                list = decoded
            }
            if !list.contains(where: { $0.id == design.id }) {
                list.insert(design, at: 0)
            }
            if let data = try? JSONEncoder().encode(list) {
                try? data.write(to: indexURL, options: .atomic)
            }
        }
        try? fm.removeItem(at: itemDir)
    }

    static func deletePermanently(id: String) {
        try? fm.removeItem(at: directory(for: id))
    }

    static func deleteAll() {
        try? fm.removeItem(at: root)
    }

    // MARK: - Helpers

    private static func save(_ item: TrashItem, in dir: URL) throws {
        let data = try JSONEncoder().encode(item)
        try data.write(to: dir.appendingPathComponent("item.json"), options: .atomic)
    }

    static func thumbnailImage(at url: URL, maxPixel: CGFloat = 420) -> UIImage? {
        guard fm.fileExists(atPath: url.path) else { return nil }
        if let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixel
            ]
            if let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                return UIImage(cgImage: cg)
            }
        }
        return UIImage(contentsOfFile: url.path)
    }

    private static func writePreview(_ image: UIImage?, to dir: URL) {
        guard let image, image.size.width > 0, image.size.height > 0 else { return }
        let maxSide: CGFloat = 420
        let largest = max(image.size.width, image.size.height)
        let factor = largest > maxSide ? maxSide / largest : 1
        let target = CGSize(
            width: max(1, (image.size.width * factor).rounded()),
            height: max(1, (image.size.height * factor).rounded())
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: target, format: format).image { context in
            UIColor(white: 0.06, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: target))
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        if let data = rendered.pngData() {
            try? data.write(to: dir.appendingPathComponent("preview.png"), options: .atomic)
        }
    }
}
