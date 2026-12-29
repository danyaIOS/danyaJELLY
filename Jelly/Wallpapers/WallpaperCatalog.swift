//
//  WallpaperCatalog.swift
//  Jelly
//
//  Animated .tendies wallpaper catalog built from open GitHub repositories:
//  Cowabunga (Nugget Wallpapers custom), Apple (Nugget Wallpapers Apple) and
//  CA Playground. A snapshot of every catalog ships with the app so it works
//  offline, and the live JSON is fetched and merged in when the network allows.
//

import Foundation
import UIKit
import ImageIO

enum WallpaperCatalogSource: String, CaseIterable, Identifiable {
    case cowabunga
    case apple
    case caPlayground

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cowabunga: return "Cowabunga"
        case .apple: return "Apple"
        case .caPlayground: return "CA Playground"
        }
    }

    var bundledName: String {
        switch self {
        case .cowabunga: return "cowabunga"
        case .apple: return "apple"
        case .caPlayground: return "caplayground"
        }
    }

    var baseURL: String {
        switch self {
        case .cowabunga, .apple:
            return "https://raw.githubusercontent.com/SerStars/Nugget-Wallpapers/main/"
        case .caPlayground:
            return "https://raw.githubusercontent.com/CAPlayground/wallpapers/main/"
        }
    }

    var remoteURL: URL {
        switch self {
        case .cowabunga:
            return URL(string: "https://raw.githubusercontent.com/SerStars/Nugget-Wallpapers/main/wallpapers-custom.json")!
        case .apple:
            return URL(string: "https://raw.githubusercontent.com/SerStars/Nugget-Wallpapers/main/wallpapers-apple.json")!
        case .caPlayground:
            return URL(string: "https://raw.githubusercontent.com/CAPlayground/wallpapers/main/wallpapers.json")!
        }
    }
}

struct WallpaperCatalogItem: Identifiable, Equatable {
    let id: String
    let source: WallpaperCatalogSource
    let name: String
    let creator: String
    let summary: String
    let fileURL: URL
    let previewURL: URL?
}

@MainActor
final class WallpaperCatalogStore: ObservableObject {
    @Published private(set) var items: [WallpaperCatalogItem] = []
    @Published private(set) var isRefreshing = false
    @Published private(set) var isOfflineCopy = false

    private var started = false

    func loadIfNeeded() {
        guard !started else { return }
        started = true
        items = Self.bundledItems()
        isOfflineCopy = items.isEmpty
        refresh()
    }

    func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true
        Task {
            let sources = WallpaperCatalogSource.allCases
            var remote: [WallpaperCatalogSource: [WallpaperCatalogItem]] = [:]
            await withTaskGroup(of: (WallpaperCatalogSource, [WallpaperCatalogItem]?).self) { group in
                for source in sources {
                    group.addTask {
                        let fetched = await Self.fetchRemote(source)
                        return (source, fetched)
                    }
                }
                for await (source, fetched) in group {
                    if let fetched, !fetched.isEmpty {
                        remote[source] = fetched
                    }
                }
            }
            var merged: [WallpaperCatalogItem] = []
            var missing = false
            for source in sources {
                if let fetched = remote[source] {
                    merged.append(contentsOf: fetched)
                } else {
                    let bundled = Self.bundledItems(for: source)
                    if bundled.isEmpty { missing = true }
                    merged.append(contentsOf: bundled)
                }
            }
            if !merged.isEmpty {
                items = merged.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            }
            isOfflineCopy = missing || remote.isEmpty
            isRefreshing = false
        }
    }

    // MARK: - Parsing

    static func bundledItems() -> [WallpaperCatalogItem] {
        WallpaperCatalogSource.allCases
            .flatMap { bundledItems(for: $0) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func bundledItems(for source: WallpaperCatalogSource) -> [WallpaperCatalogItem] {
        let url = Bundle.main.url(forResource: source.bundledName, withExtension: "json", subdirectory: "Catalog")
            ?? Bundle.main.url(forResource: source.bundledName, withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url) else { return [] }
        return parse(data: data, source: source)
    }

    private static func fetchRemote(_ source: WallpaperCatalogSource) async -> [WallpaperCatalogItem]? {
        var request = URLRequest(url: source.remoteURL)
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              !data.isEmpty else { return nil }
        let parsed = parse(data: data, source: source)
        return parsed.isEmpty ? nil : parsed
    }

    private static func parse(data: Data, source: WallpaperCatalogSource) -> [WallpaperCatalogItem] {
        guard let object = try? JSONSerialization.jsonObject(with: data) else { return [] }
        let base: String
        let entries: [[String: Any]]
        if let array = object as? [[String: Any]] {
            base = source.baseURL
            entries = array
        } else if let dictionary = object as? [String: Any],
                  let array = dictionary["wallpapers"] as? [[String: Any]] {
            base = (dictionary["base_url"] as? String) ?? source.baseURL
            entries = array
        } else {
            return []
        }

        var seen = Set<String>()
        var result: [WallpaperCatalogItem] = []
        for entry in entries {
            guard let name = string(entry["name"])?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty else { continue }
            let path = string(entry["url"]) ?? string(entry["file"]) ?? ""
            guard !path.isEmpty, let fileURL = resolve(base: base, path: path) else { continue }
            // The catalog only lists animated PosterBoard packs.
            guard fileURL.pathExtension.lowercased() == "tendies" else { continue }
            let previewPath = string(entry["preview"])
            let previewURL = previewPath.flatMap { resolve(base: base, path: $0) }
            let creator = string(entry["authors"]) ?? string(entry["creator"]) ?? source.title
            let summary = string(entry["description"]) ?? ""
            let rawId = entry["id"].map { String(describing: $0) } ?? path
            var id = "\(source.rawValue)-\(rawId)"
            if seen.contains(id) { id += "-\(result.count)" }
            seen.insert(id)
            result.append(
                WallpaperCatalogItem(
                    id: id,
                    source: source,
                    name: name,
                    creator: creator.trimmingCharacters(in: .whitespacesAndNewlines),
                    summary: summary.trimmingCharacters(in: .whitespacesAndNewlines),
                    fileURL: fileURL,
                    previewURL: previewURL
                )
            )
        }
        return result
    }

    private static func string(_ value: Any?) -> String? {
        if let text = value as? String { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    static func resolve(base: String, path: String) -> URL? {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("http://") || trimmed.lowercased().hasPrefix("https://") {
            let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: " #"))
            return URL(string: trimmed.addingPercentEncoding(withAllowedCharacters: allowed) ?? trimmed)
        }
        let baseClean = base.hasSuffix("/") ? base : base + "/"
        guard let baseURL = URL(string: baseClean) else { return nil }
        let encoded = trimmed.split(separator: "/").map { component -> String in
            let text = String(component)
            return text.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? text
        }.joined(separator: "/")
        return URL(string: encoded, relativeTo: baseURL)?.absoluteURL
    }
}

// MARK: - File size lookup

enum CatalogSizeLookup {
    /// Asks GitHub for the .tendies file's size without downloading it.
    static func size(for url: URL) async -> Int64? {
        var head = URLRequest(url: url)
        head.httpMethod = "HEAD"
        head.timeoutInterval = 15
        if let (_, response) = try? await URLSession.shared.data(for: head),
           let http = response as? HTTPURLResponse,
           (200..<300).contains(http.statusCode) {
            if http.expectedContentLength > 0 { return http.expectedContentLength }
            if let text = http.value(forHTTPHeaderField: "Content-Length"), let value = Int64(text), value > 0 {
                return value
            }
        }
        var range = URLRequest(url: url)
        range.setValue("bytes=0-0", forHTTPHeaderField: "Range")
        range.timeoutInterval = 15
        if let (_, response) = try? await URLSession.shared.data(for: range),
           let http = response as? HTTPURLResponse,
           let header = http.value(forHTTPHeaderField: "Content-Range"),
           let total = header.split(separator: "/").last.flatMap({ Int64($0) }),
           total > 0 {
            return total
        }
        return nil
    }
}

// MARK: - Preview loading (animated GIF frames)

@MainActor
final class CatalogImageLoader {
    static let shared = CatalogImageLoader()

    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 180
    }

    func cachedThumbnail(for url: URL) -> UIImage? {
        cache.object(forKey: "thumb:\(url.absoluteString)" as NSString)
    }

    /// First frame, downscaled: used by the catalog grid.
    func thumbnail(for url: URL) async -> UIImage? {
        let key = "thumb:\(url.absoluteString)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let data = await Self.fetchData(url) else { return nil }
        let image = await Task.detached(priority: .utility) {
            Self.decodeStatic(data: data, maxPixel: 420)
        }.value
        guard let image else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    /// Animated image for the wallpaper detail preview (GIF frames, capped).
    func animatedImage(for url: URL, maxPixel: CGFloat = 430, maxFrames: Int = 26) async -> UIImage? {
        guard let data = await Self.fetchData(url) else { return nil }
        return await Task.detached(priority: .userInitiated) {
            Self.decodeAnimated(data: data, maxPixel: maxPixel, maxFrames: maxFrames)
        }.value
    }

    private static func fetchData(_ url: URL) async -> Data? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              !data.isEmpty else { return nil }
        return data
    }

    private nonisolated static func decodeStatic(data: Data, maxPixel: CGFloat) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return UIImage(data: data)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        if let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            return UIImage(cgImage: cg)
        }
        return UIImage(data: data)
    }

    private nonisolated static func decodeAnimated(data: Data, maxPixel: CGFloat, maxFrames: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return UIImage(data: data)
        }
        let count = CGImageSourceGetCount(source)
        guard count > 1 else { return decodeStatic(data: data, maxPixel: maxPixel) }

        let step = max(1, count / maxFrames)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: false,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        var frames: [UIImage] = []
        var total: Double = 0
        var index = 0
        while index < count && frames.count < maxFrames {
            if let cg = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) {
                frames.append(UIImage(cgImage: cg))
                total += frameDuration(source: source, index: index) * Double(step)
            }
            index += step
        }
        guard !frames.isEmpty else { return UIImage(data: data) }
        guard frames.count > 1 else { return frames[0] }
        return UIImage.animatedImage(with: frames, duration: max(0.1, min(total, 8.0)))
    }

    private nonisolated static func frameDuration(source: CGImageSource, index: Int) -> Double {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let gif = properties[kCGImagePropertyGIFDictionary] as? [CFString: Any] else { return 0.1 }
        let unclamped = (gif[kCGImagePropertyGIFUnclampedDelayTime] as? NSNumber)?.doubleValue
        let clamped = (gif[kCGImagePropertyGIFDelayTime] as? NSNumber)?.doubleValue
        let delay = unclamped ?? clamped ?? 0.1
        return delay < 0.02 ? 0.1 : delay
    }
}
