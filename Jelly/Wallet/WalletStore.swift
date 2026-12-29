//
//  WalletStore.swift
//  Jelly
//
//  Lists Apple Wallet cards stored in the system Passes directory with their
//  pass metadata and current artwork, applies custom card artwork, restores
//  the original and bakes the editor's crop into the 1536×969 card image.
//

import Foundation
import UIKit
import SwiftUI
import ImageIO

struct WalletCard: Identifiable {
    let id: String
    var name: String
    var subtitle: String
    var passType: String
    var artwork: UIImage?
    var isCustomized: Bool
    var backupCount: Int
}

struct WalletGuide: Identifiable {
    let id = UUID()
    let cardName: String
}

enum WalletCardScanner {
    static func scan(core: Hotd0gCore) -> [WalletCard] {
        let root = WalletInstaller.cardsRoot
        guard let entries = try? core.listDirectory(root) else { return [] }
        var result: [WalletCard] = []
        for entry in entries where entry.hasSuffix(".pkpass") {
            let id = String(entry.dropLast(".pkpass".count))
            let dir = root + "/" + entry
            var name = ""
            var subtitle = ""
            var passType = ""
            if let data = try? core.readFile(dir + "/pass.json"),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let description = (json["description"] as? String)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let organization = (json["organizationName"] as? String)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let logoText = (json["logoText"] as? String)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                name = description.isEmpty ? (logoText.isEmpty ? organization : logoText) : description
                subtitle = organization
                passType = (json["passTypeIdentifier"] as? String) ?? ""
            }
            if name.isEmpty { name = String(id.prefix(6)) }
            var artwork: UIImage?
            for file in WalletInstaller.artworkNames {
                if let data = try? core.readFile(dir + "/" + file),
                   let image = thumbnail(from: data, maxPixel: 720) {
                    artwork = image
                    break
                }
            }
            let backup = WalletInstaller.backupInfo(cardID: id)
            result.append(
                WalletCard(
                    id: id,
                    name: name,
                    subtitle: subtitle,
                    passType: passType,
                    artwork: artwork,
                    isCustomized: backup.customized,
                    backupCount: backup.count
                )
            )
        }
        return result.sorted { lhs, rhs in
            let leftPayment = lhs.passType.contains("paymentpass")
            let rightPayment = rhs.passType.contains("paymentpass")
            if leftPayment != rightPayment { return leftPayment }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    static func thumbnail(from data: Data, maxPixel: CGFloat) -> UIImage? {
        if let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixel
            ]
            if let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                return UIImage(cgImage: cg)
            }
        }
        return UIImage(data: data)
    }

    static func thumbnailFile(at url: URL, maxPixel: CGFloat) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return UIImage(contentsOfFile: url.path)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        if let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            return UIImage(cgImage: cg)
        }
        return UIImage(contentsOfFile: url.path)
    }
}

enum WalletArtworkRenderer {
    static let cardSize = CGSize(width: 1536, height: 969)
    static let cardAspect: CGFloat = 1536.0 / 969.0

    /// Bakes the editor's zoom and pan into the final card artwork. The
    /// picture always covers the whole card — no empty field can appear.
    @MainActor
    static func renderPNG(image: UIImage, zoom: CGFloat, offset: CGSize) -> Data? {
        guard image.size.width > 0, image.size.height > 0 else { return nil }
        let size = cardSize
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(red: 0.06, green: 0.06, blue: 0.07, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let imageAspect = image.size.width / image.size.height
            let cardAspect = size.width / size.height
            let fillW: CGFloat
            let fillH: CGFloat
            if imageAspect > cardAspect {
                fillW = imageAspect / cardAspect
                fillH = 1
            } else {
                fillW = 1
                fillH = cardAspect / imageAspect
            }
            let safeZoom = max(1, zoom)
            let maxX = max(0, (fillW * safeZoom - 1) / 2)
            let maxY = max(0, (fillH * safeZoom - 1) / 2)
            let ox = min(max(offset.width, -maxX), maxX)
            let oy = min(max(offset.height, -maxY), maxY)
            let drawWidth = size.width * fillW * safeZoom
            let drawHeight = size.height * fillH * safeZoom
            let rect = CGRect(
                x: size.width / 2 + ox * size.width - drawWidth / 2,
                y: size.height / 2 + oy * size.height - drawHeight / 2,
                width: drawWidth,
                height: drawHeight
            )
            image.draw(in: rect)
        }
        return rendered.pngData()
    }
}

@MainActor
final class WalletStore: ObservableObject {
    @Published var cards: [WalletCard] = []
    @Published var isLoading = false
    @Published var applying = false
    @Published var alert: StoreAlert?
    @Published var guide: WalletGuide?

    func reload(engine: Hotd0gEngine, showAlert: Bool = false) {
        guard !isLoading else { return }
        guard engine.isActive else {
            cards = []
            if showAlert {
                alert = StoreAlert(titleKey: "wallet_engine_needed", messageKey: nil, detail: nil)
            }
            return
        }
        isLoading = true
        let core = engine.core
        Task {
            let scanned = await Task.detached(priority: .userInitiated) {
                WalletCardScanner.scan(core: core)
            }.value
            withAnimation(.easeInOut(duration: 0.28)) {
                cards = scanned
                isLoading = false
            }
            if showAlert && scanned.isEmpty {
                alert = StoreAlert(titleKey: "wallet_empty", messageKey: "wallet_empty_sub", detail: nil)
            }
        }
    }

    func refreshBackup(cardID: String) {
        guard let index = cards.firstIndex(where: { $0.id == cardID }) else { return }
        let backup = WalletInstaller.backupInfo(cardID: cardID)
        cards[index].isCustomized = backup.customized
        cards[index].backupCount = backup.count
    }

    func apply(png: Data, to card: WalletCard, engine: Hotd0gEngine) async -> Bool {
        guard engine.isActive else {
            alert = StoreAlert(titleKey: "wallet_engine_needed", messageKey: nil, detail: nil)
            return false
        }
        guard !applying else { return false }
        applying = true
        let core = engine.core
        let cardID = card.id
        let result = await Task.detached(priority: .userInitiated) { () -> Result<Int, Error> in
            Result { try WalletInstaller.apply(png: png, cardID: cardID, core: core) }
        }.value
        applying = false
        switch result {
        case .success:
            JellyHaptics.success()
            if let index = cards.firstIndex(where: { $0.id == cardID }) {
                cards[index].artwork = WalletCardScanner.thumbnail(from: png, maxPixel: 720)
                let backup = WalletInstaller.backupInfo(cardID: cardID)
                cards[index].isCustomized = backup.customized
                cards[index].backupCount = backup.count
            }
            guide = WalletGuide(cardName: card.name)
            return true
        case .failure(let error):
            JellyHaptics.error()
            alert = StoreAlert(titleKey: "wallet_apply_failed", messageKey: nil, detail: error.localizedDescription)
            return false
        }
    }

    func restore(card: WalletCard, engine: Hotd0gEngine) async -> Bool {
        guard engine.isActive else {
            alert = StoreAlert(titleKey: "wallet_engine_needed", messageKey: nil, detail: nil)
            return false
        }
        guard WalletInstaller.backupInfo(cardID: card.id).customized else {
            alert = StoreAlert(titleKey: "wallet_restore", messageKey: "wallet_no_backup", detail: nil)
            return false
        }
        guard !applying else { return false }
        applying = true
        let core = engine.core
        let cardID = card.id
        let result = await Task.detached(priority: .userInitiated) { () -> Result<Int, Error> in
            Result { try WalletInstaller.restore(cardID: cardID, core: core) }
        }.value
        applying = false
        switch result {
        case .success:
            JellyHaptics.success()
            let scanned = await Task.detached(priority: .userInitiated) {
                WalletCardScanner.scan(core: core)
            }.value
            cards = scanned
            alert = StoreAlert(titleKey: "wallet_restored", messageKey: "wallet_restored_message", detail: nil)
            return true
        case .failure(let error):
            JellyHaptics.error()
            alert = StoreAlert(titleKey: "wallet_restore_failed", messageKey: nil, detail: error.localizedDescription)
            return false
        }
    }
}
