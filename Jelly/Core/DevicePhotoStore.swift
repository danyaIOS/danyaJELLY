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
        cache.countLimit = 12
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

    // MARK: - Official back photo

    /// Official Apple photo of the same iPhone's back (camera and Apple logo),
    /// cropped to the left half of the body so it peeks out from behind the
    /// front phone on the Home plaque.
    func backImage(for device: DeviceIdentity) -> UIImage? {
        let name = Self.bundledName(for: device.identifier)
        let key = "back:\(name)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        var image = loadBundledBack(named: name)
        if image == nil { image = loadBundledBack(named: "iPhone18_1") }
        if let image { cache.setObject(image, forKey: key) }
        return image
    }

    private func loadBundledBack(named name: String) -> UIImage? {
        let pngURL = Bundle.main.url(forResource: "back_\(name)", withExtension: "png", subdirectory: "DeviceBacks")
            ?? Bundle.main.url(forResource: "back_\(name)", withExtension: "png")
        let jpgURL = Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "DeviceBacks")
            ?? Bundle.main.url(forResource: name, withExtension: "jpg")
        guard let url = pngURL ?? jpgURL, let image = UIImage(contentsOfFile: url.path) else { return nil }
        return image.jellyExtractedBackHalf()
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
            var versions: [String] = []
            if let release = releaseFolder(for: device) {
                versions.append(release)
            }
            for fallback in cdnVersions(for: device.osVersion) where !versions.contains(fallback) {
                versions.append(fallback)
            }
            for version in versions {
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
        let folder = releaseFolder(for: device) ?? "latest"
        return "\(model)_\(color)_\(folder)"
    }

    /// Apple's image folder for the OS of the year the phone was released, so
    /// the plaque shows the wallpaper that shipped with that iPhone.
    func releaseFolder(for device: DeviceIdentity) -> String? {
        guard let year = device.year else { return nil }
        if year >= 2026 { return "\(year - 1999).0" }
        if year == 2025 { return "15.0" }
        if year >= 2014 { return "\(year - 2010).0" }
        return nil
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

    /// Takes an Apple lineup photo (several iPhone backs side by side on a
    /// transparent or white background), removes the background and returns
    /// the left half of the leftmost phone — the part that peeks out from
    /// behind the front phone on the Home plaque.
    func jellyExtractedBackHalf() -> UIImage {
        guard let cg = cgImage else { return self }
        let srcW = cg.width
        let srcH = cg.height
        guard srcW > 0, srcH > 0 else { return self }

        // Work at a moderate resolution: the source lineups are large.
        let scaleDown = min(1.0, 900.0 / Double(max(srcW, srcH)))
        let w = max(1, Int(Double(srcW) * scaleDown))
        let h = max(1, Int(Double(srcH) * scaleDown))
        let bytesPerRow = w * 4
        var pixels = [UInt8](repeating: 0, count: h * bytesPerRow)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

        let resultCG: CGImage? = pixels.withUnsafeMutableBytes { buffer -> CGImage? in
            guard let base = buffer.baseAddress,
                  let ctx = CGContext(
                    data: base,
                    width: w,
                    height: h,
                    bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow,
                    space: colorSpace,
                    bitmapInfo: bitmapInfo
                  ) else { return nil }
            ctx.interpolationQuality = .high
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            guard let data = buffer.bindMemory(to: UInt8.self).baseAddress else { return nil }

            // Transparent PNG lineup or opaque white-background JPG lineup?
            var transparentBorder = 0
            var borderSamples = 0
            for x in stride(from: 0, to: w, by: 2) {
                for y in [0, h - 1] {
                    borderSamples += 1
                    if data[y * bytesPerRow + x * 4 + 3] < 20 { transparentBorder += 1 }
                }
            }
            for y in stride(from: 0, to: h, by: 2) {
                for x in [0, w - 1] {
                    borderSamples += 1
                    if data[y * bytesPerRow + x * 4 + 3] < 20 { transparentBorder += 1 }
                }
            }
            let hasTransparentBackground = transparentBorder * 2 > borderSamples

            // Flood-fill the background from the borders.
            var visited = [Bool](repeating: false, count: w * h)
            var stack: [Int] = []
            stack.reserveCapacity(w * 2 + h * 2)
            func isBackground(_ index: Int) -> Bool {
                let o = index * 4
                let a = data[o + 3]
                if a < 20 { return true }
                if hasTransparentBackground { return false }
                return data[o] > 243 && data[o + 1] > 243 && data[o + 2] > 243
            }
            func push(_ index: Int) {
                if !visited[index] && isBackground(index) {
                    visited[index] = true
                    stack.append(index)
                }
            }
            for x in 0..<w {
                push(x)
                push((h - 1) * w + x)
            }
            for y in 0..<h {
                push(y * w)
                push(y * w + w - 1)
            }
            while let index = stack.popLast() {
                let o = index * 4
                data[o] = 0
                data[o + 1] = 0
                data[o + 2] = 0
                data[o + 3] = 0
                let x = index % w
                let y = index / w
                if x > 0 { push(index - 1) }
                if x < w - 1 { push(index + 1) }
                if y > 0 { push(index - w) }
                if y < h - 1 { push(index + w) }
            }

            // Leftmost content column, then about half a phone width from there.
            var startX = w
            for x in 0..<w {
                var hasContent = false
                for y in 0..<h where data[y * bytesPerRow + x * 4 + 3] > 24 {
                    hasContent = true
                    break
                }
                if hasContent {
                    startX = x
                    break
                }
            }
            guard startX < w else { return nil }
            let halfPhoneWidth = Int(Double(h) * 0.27)
            let cropW = min(w - startX, max(8, halfPhoneWidth))
            return ctx.makeImage()?.cropping(to: CGRect(x: startX, y: 0, width: cropW, height: h))
        }
        guard let resultCG else { return self }
        return UIImage(cgImage: resultCG, scale: scale, orientation: .up)
    }
}
