//
//  WalletInstaller.swift
//  Jelly
//
//  Replaces the artwork of Apple Wallet passes stored in the system Passes
//  directory through the hotd0g engine. Original artwork is backed up in the
//  app and can be restored; rendered card caches are removed so Wallet draws
//  the new card from scratch.
//

import Foundation
import UIKit

enum WalletInstallError: LocalizedError {
    case cardMissing
    case noBackup
    case engine(String)

    var errorDescription: String? {
        switch self {
        case .cardMissing: return "Wallet card files were not found"
        case .noBackup: return "No backup of the original artwork"
        case .engine(let message): return message
        }
    }
}

struct WalletBackupFile: Identifiable {
    let name: String
    let url: URL
    var id: String { name }
}

enum WalletInstaller {
    static let cardsRoot = "/private/var/mobile/Library/Passes/Cards"
    static let artworkNames = [
        "cardBackgroundCombined@3x.png",
        "cardBackgroundCombined@2x.png"
    ]
    private static let cacheLeaves = ["FrontFace", "PlaceHolder", "Preview"]
    private static let cacheSuffixes = [".cache", ".pkcache"]
    private static let fm = FileManager.default

    private struct BackupEntry: Codable {
        let name: String
        let hadOriginal: Bool
    }

    private struct BackupManifest: Codable {
        var entries: [BackupEntry]
    }

    private static var backupRoot: URL {
        let base = (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return base.appendingPathComponent("Jelly", isDirectory: true).appendingPathComponent("WalletBackup", isDirectory: true)
    }

    private static func backupDir(_ cardID: String) -> URL {
        backupRoot.appendingPathComponent(cardID, isDirectory: true)
    }

    private static func loadManifest(cardID: String) -> BackupManifest? {
        let url = backupDir(cardID).appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(BackupManifest.self, from: data)
    }

    private static func saveManifest(_ manifest: BackupManifest, cardID: String) {
        if let data = try? JSONEncoder().encode(manifest) {
            try? data.write(to: backupDir(cardID).appendingPathComponent("manifest.json"), options: .atomic)
        }
    }

    static func backupInfo(cardID: String) -> (customized: Bool, count: Int) {
        guard let manifest = loadManifest(cardID: cardID), !manifest.entries.isEmpty else {
            return (false, 0)
        }
        let count = manifest.entries.reduce(0) { $0 + ($1.hadOriginal ? 1 : 0) }
        return (true, count)
    }

    static func backupFiles(cardID: String) -> [WalletBackupFile] {
        guard let manifest = loadManifest(cardID: cardID) else { return [] }
        let dir = backupDir(cardID)
        return manifest.entries.compactMap { entry in
            guard entry.hadOriginal else { return nil }
            let url = dir.appendingPathComponent(entry.name)
            guard fm.fileExists(atPath: url.path) else { return nil }
            return WalletBackupFile(name: entry.name, url: url)
        }
    }

    /// Moves one original artwork backup into «Недавно удалённые».
    @discardableResult
    static func moveBackupToTrash(cardID: String, cardName: String, name: String) -> Bool {
        guard var manifest = loadManifest(cardID: cardID),
              let index = manifest.entries.firstIndex(where: { $0.name == name && $0.hadOriginal }) else {
            return false
        }
        let url = backupDir(cardID).appendingPathComponent(name)
        guard fm.fileExists(atPath: url.path) else { return false }
        guard RecentlyDeletedManager.addWalletBackup(cardID: cardID, cardName: cardName, name: name, fileURL: url) else {
            return false
        }
        manifest.entries[index] = BackupEntry(name: name, hadOriginal: false)
        saveManifest(manifest, cardID: cardID)
        return true
    }

    static func restoreBackupFile(cardID: String, name: String, sourceURL: URL) throws {
        let dir = backupDir(cardID)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let destination = dir.appendingPathComponent(name)
        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }
        try fm.moveItem(at: sourceURL, to: destination)
        var manifest = loadManifest(cardID: cardID) ?? BackupManifest(entries: [])
        if let index = manifest.entries.firstIndex(where: { $0.name == name }) {
            manifest.entries[index] = BackupEntry(name: name, hadOriginal: true)
        } else {
            manifest.entries.append(BackupEntry(name: name, hadOriginal: true))
        }
        saveManifest(manifest, cardID: cardID)
    }

    /// Reads the card's current artwork PNG (the highest resolution one that
    /// exists) so it can be saved as a design in «Мои карты».
    static func readArtwork(cardID: String, core: Hotd0gCore) -> Data? {
        let dir = cardsRoot + "/" + cardID + ".pkpass"
        for name in artworkNames {
            if let data = try? core.readFile(dir + "/" + name), !data.isEmpty {
                return data
            }
        }
        return nil
    }

    @discardableResult
    static func apply(png: Data, cardID: String, core: Hotd0gCore) throws -> Int {
        let dir = cardsRoot + "/" + cardID + ".pkpass"
        guard core.itemExists(dir) else { throw WalletInstallError.cardMissing }
        _ = try? core.ensureAccess(to: dir, writable: true)

        let backup = backupDir(cardID)
        try? fm.createDirectory(at: backup, withIntermediateDirectories: true)
        var manifest = loadManifest(cardID: cardID) ?? BackupManifest(entries: [])
        var known = Set(manifest.entries.map { $0.name })

        for name in artworkNames where !known.contains(name) {
            if let original = try? core.readFile(dir + "/" + name) {
                try? original.write(to: backup.appendingPathComponent(name), options: .atomic)
                manifest.entries.append(BackupEntry(name: name, hadOriginal: true))
            } else {
                manifest.entries.append(BackupEntry(name: name, hadOriginal: false))
            }
            known.insert(name)
            saveManifest(manifest, cardID: cardID)
        }

        var written = 0
        for name in artworkNames {
            do {
                try core.writeFile(dir + "/" + name, data: png)
                written += 1
            } catch {
                throw WalletInstallError.engine(error.localizedDescription)
            }
        }
        invalidateCache(cardID: cardID, core: core)
        saveManifest(manifest, cardID: cardID)
        return written
    }

    @discardableResult
    static func restore(cardID: String, core: Hotd0gCore) throws -> Int {
        guard let manifest = loadManifest(cardID: cardID), !manifest.entries.isEmpty else {
            throw WalletInstallError.noBackup
        }
        let dir = cardsRoot + "/" + cardID + ".pkpass"
        guard core.itemExists(dir) else { throw WalletInstallError.cardMissing }
        _ = try? core.ensureAccess(to: dir, writable: true)

        let backup = backupDir(cardID)
        var restored = 0
        for entry in manifest.entries {
            let destination = dir + "/" + entry.name
            if entry.hadOriginal, let original = try? Data(contentsOf: backup.appendingPathComponent(entry.name)) {
                do {
                    try core.writeFile(destination, data: original)
                    restored += 1
                } catch {
                    throw WalletInstallError.engine(error.localizedDescription)
                }
            } else if core.itemExists(destination) {
                try? core.removeItem(destination)
            }
        }
        invalidateCache(cardID: cardID, core: core)
        try? fm.removeItem(at: backup)
        return restored
    }

    private static func invalidateCache(cardID: String, core: Hotd0gCore) {
        for suffix in cacheSuffixes {
            let cacheDir = cardsRoot + "/" + cardID + suffix
            guard core.itemExists(cacheDir) else { continue }
            _ = try? core.ensureAccess(to: cacheDir, writable: true)
            for leaf in cacheLeaves {
                let path = cacheDir + "/" + leaf
                if core.itemExists(path) {
                    try? core.removeItem(path)
                }
            }
        }
    }
}
