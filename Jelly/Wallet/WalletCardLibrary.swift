//
//  WalletCardLibrary.swift
//  Jelly
//
//  «Мои карты»: saved Apple Wallet card artwork designs. Every design is a
//  1536×969 PNG in Application Support/Jelly/WalletMyCards with a small index
//  file, so it can be reused on any card or deleted to «Недавно удалённые».
//

import Foundation
import SwiftUI
import UIKit

struct WalletSavedCard: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    let createdAt: Date

    var fileName: String { "\(id).png" }
}

@MainActor
final class WalletCardLibrary: ObservableObject {
    @Published private(set) var designs: [WalletSavedCard] = []
    @Published private(set) var thumbs: [String: UIImage] = [:]

    private let fm = FileManager.default
    private var loadingThumbs: Set<String> = []

    static var rootURL: URL {
        let base = (try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return base
            .appendingPathComponent("Jelly", isDirectory: true)
            .appendingPathComponent("WalletMyCards", isDirectory: true)
    }

    static var indexURL: URL {
        rootURL.appendingPathComponent("index.json")
    }

    init() {
        load()
    }

    func reload() {
        thumbs = [:]
        loadingThumbs = []
        load()
    }

    private func load() {
        guard let data = try? Data(contentsOf: Self.indexURL),
              let list = try? JSONDecoder().decode([WalletSavedCard].self, from: data) else {
            designs = []
            return
        }
        designs = list.sorted { $0.createdAt > $1.createdAt }
        for design in designs {
            scheduleThumb(design)
        }
    }

    private func saveIndex() {
        try? fm.createDirectory(at: Self.rootURL, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(designs) {
            try? data.write(to: Self.indexURL, options: .atomic)
        }
    }

    func fileURL(for design: WalletSavedCard) -> URL {
        Self.rootURL.appendingPathComponent(design.fileName)
    }

    func data(for design: WalletSavedCard) -> Data? {
        try? Data(contentsOf: fileURL(for: design))
    }

    func image(for design: WalletSavedCard) -> UIImage? {
        if let cached = thumbs[design.id] { return cached }
        scheduleThumb(design)
        return nil
    }

    @discardableResult
    func save(png: Data, name: String) -> WalletSavedCard? {
        let design = WalletSavedCard(id: UUID().uuidString, name: name, createdAt: Date())
        do {
            try fm.createDirectory(at: Self.rootURL, withIntermediateDirectories: true)
            try png.write(to: fileURL(for: design), options: .atomic)
        } catch {
            return nil
        }
        designs.insert(design, at: 0)
        saveIndex()
        scheduleThumb(design)
        return design
    }

    /// Moves the design into «Недавно удалённые» and drops it from the list.
    @discardableResult
    func delete(_ design: WalletSavedCard) -> Bool {
        let url = fileURL(for: design)
        let preview = thumbs[design.id]
        if fm.fileExists(atPath: url.path) {
            if !RecentlyDeletedManager.addWalletDesign(design: design, fileURL: url, previewImage: preview) {
                try? fm.removeItem(at: url)
            }
        }
        designs.removeAll { $0.id == design.id }
        thumbs.removeValue(forKey: design.id)
        saveIndex()
        return true
    }

    private func scheduleThumb(_ design: WalletSavedCard) {
        guard thumbs[design.id] == nil, !loadingThumbs.contains(design.id) else { return }
        loadingThumbs.insert(design.id)
        let url = fileURL(for: design)
        let id = design.id
        Task {
            let image = await Task.detached(priority: .utility) {
                WalletCardScanner.thumbnailFile(at: url, maxPixel: 420)
            }.value
            loadingThumbs.remove(id)
            guard let image, designs.contains(where: { $0.id == id }) else { return }
            thumbs[id] = image
        }
    }
}
