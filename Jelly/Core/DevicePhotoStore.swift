//
//  DevicePhotoStore.swift
//  Jelly
//
//  Official Apple iPhone product photos for the Home device plaque.
//  Every model from the iPhone 6 through the latest has its original photo
//  bundled in Resources/Devices (works offline). When the phone's exact
//  finish is known, the matching color photo (the same image the iOS
//  Settings app shows) is loaded from Apple's image CDN once and kept in the
//  caches folder, so later launches show it offline too.
//

import UIKit

final class DevicePhotoStore {
    static let shared = DevicePhotoStore()

    private let cache = NSCache<NSString, UIImage>()
    private let session = URLSession.shared
    private let cacheFolder: URL? = {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("JellyDeviceImages", isDirectory: true)
    }()

    private init() {
        cache.countLimit = 8
    }

    // MARK: - Bundled photos

    /// The bundled file name of the model's photo. Region variants share the
    /// same body, so they point at their model's representative image.
    static func bundledName(for identifier: String) -> String {
        switch identifier {
        case "iPhone9,3": return "iPhone9_1"
        case "iPhone9,4": return "iPhone9_2"
        case "iPhone10,3": return "iPhone10_6"
        case "iPhone10,4": return "iPhone10_1"
        case "iPhone10,5": return "iPhone10_2"
        case "iPhone11,4": return "iPhone11_6"
        case "iPhone19,7": return "iPhone19_3"
        default: return identifier.replacingOccurrences(of: ",", with: "_")
        }
    }

    func bundledImage(for device: DeviceIdentity) -> UIImage? {
        let name = Self.bundledName(for: device.identifier)
        let key = "bundle:\(name)" as NSString
        if let cached = cache.object(forKey: key) { return cached }

        var image = loadBundled(named: name)
        if image == nil {
            // Unknown newer model: an official iPhone photo stands in until
            // the model's own image arrives from Apple's CDN.
            image = loadBundled(named: "iPhone18_1")
        }
        if let image { cache.setObject(image, forKey: key) }
        return image
    }

    private func loadBundled(named name: String) -> UIImage? {
        let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Devices")
            ?? Bundle.main.url(forResource: name, withExtension: "png")
        guard let url, let image = UIImage(contentsOfFile: url.path) else { return nil }
        return image.jellyTrimmedTransparent()
    }

    // MARK: - Exact finish photo

    /// The finish photo kept from an earlier launch, if there is one.
    func cachedColoredImage(for device: DeviceIdentity) -> UIImage? {
        guard device.identifier.hasPrefix("iPhone") else { return nil }
        let key = cacheKey(for: device)
        let memoryKey = "color:\(key)" as NSString
        if let cached = cache.object(forKey: memoryKey) { return cached }
        guard let url = diskURL(for: key),
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data)?.jellyTrimmedTransparent() else { return nil }
        cache.setObject(image, forKey: memoryKey)
        return image
    }

    /// Loads the official photo in the phone's own finish from Apple's image
    /// CDN. Returns nil when the finish is unknown or the network fails.
    func loadColoredImage(for device: DeviceIdentity) async -> UIImage? {
        guard device.identifier.hasPrefix("iPhone") else { return nil }
        if let cached = cachedColoredImage(for: device) { return cached }

        let key = cacheKey(for: device)
        if let code = device.colorCode, !code.isEmpty {
            for version in cdnVersions(for: device.osVersion) {
                let urlString = "https://appleid.cdn-apple.com/static/deviceImages-\(version)/iPhone/\(device.identifier)-\(code)/online-infobox__3x.png"
                if let url = URL(string: urlString), let data = await fetchImageData(from: url) {
                    return storeColored(data: data, key: key)
                }
            }
        }

        // Unknown model without a bundled photo: Find My's image of that model.
        if loadBundled(named: Self.bundledName(for: device.identifier)) == nil {
            let urlString = "https://statici.icloud.com/fmipmobile/deviceImages-9.0/iPhone/\(device.identifier)/online-infobox__3x.png"
            if let url = URL(string: urlString), let data = await fetchImageData(from: url) {
                return storeColored(data: data, key: key)
            }
        }
        return nil
    }

    private func storeColored(data: Data, key: String) -> UIImage? {
        guard let image = UIImage(data: data)?.jellyTrimmedTransparent() else { return nil }
        cache.setObject(image, forKey: "color:\(key)" as NSString)
        if let folder = cacheFolder, let url = diskURL(for: key) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
        }
        return image
    }

    private func cacheKey(for device: DeviceIdentity) -> String {
        let model = device.identifier.replacingOccurrences(of: ",", with: "_")
        let color = (device.colorCode ?? "default").replacingOccurrences(of: ",", with: "_")
        return "\(model)_\(color)"
    }

    private func diskURL(for key: String) -> URL? {
        cacheFolder?.appendingPathComponent(key).appendingPathExtension("png")
    }

    /// Apple files device images by OS year: iOS 8–18 map to folder 4.0–14.0,
    /// iOS 26 to 15.0, and 2026 releases (iOS 27+) to their own major version.
    private func cdnVersions(for osVersion: String) -> [String] {
        let major = Int(osVersion.split(separator: ".").first.flatMap { Int($0) } ?? 0)
        var versions: [String] = []
        if major >= 27 {
            versions.append("\(major).0")
        } else if major == 26 {
            versions.append("15.0")
        } else if major >= 8 && major <= 18 {
            versions.append("\(major + 4).0")
        }
        for fallback in ["27.0", "15.0", "14.0"] where !versions.contains(fallback) {
            versions.append(fallback)
        }
        return versions
    }

    private func fetchImageData(from url: URL) async -> Data? {
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  http.mimeType?.hasPrefix("image/") ?? false,
                  !data.isEmpty else { return nil }
            return data
        } catch {
            return nil
        }
    }
}

extension UIImage {
    /// Crops the transparent margins so the photo fills the plaque's frame.
    func jellyTrimmedTransparent() -> UIImage {
        guard let cg = cgImage else { return self }
        let width = cg.width
        let height = cg.height
        guard width > 0, height > 0 else { return self }

        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) else { return }
            // An unflipped bitmap context draws a CGImage upright, and its
            // first row in memory is the image's top row, so the scan and the
            // crop rect share the same top-left pixel coordinates.
            context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        }

        var minX = width
        var maxX = -1
        var minY = height
        var maxY = -1
        for y in 0..<height {
            let row = y * bytesPerRow
            for x in 0..<width {
                if pixels[row + x * 4 + 3] > 12 {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }
        guard maxX >= minX, maxY >= minY else { return self }

        let pad = 2
        let cropX = max(0, minX - pad)
        let cropY = max(0, minY - pad)
        let cropWidth = min(width, maxX + pad + 1) - cropX
        let cropHeight = min(height, maxY + pad + 1) - cropY
        guard cropWidth > 0, cropHeight > 0,
              let cropped = cg.cropping(to: CGRect(x: cropX, y: cropY, width: cropWidth, height: cropHeight))
        else { return self }
        return UIImage(cgImage: cropped, scale: scale, orientation: .up)
    }
}
