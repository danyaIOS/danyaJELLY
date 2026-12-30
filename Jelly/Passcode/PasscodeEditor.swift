//
//  PasscodeEditor.swift
//  Jelly
//
//  Custom passcode theme helpers: photo picker, photo preparation, background
//  removal (Vision, iOS 17+) and theme rendering in the format TelephonyUI
//  expects — square-ish key tiles for 1–9 and the full-width bottom row for 0,
//  with no digits baked in (the system draws the digits itself).
//

import SwiftUI
import UIKit
import PhotosUI
import Vision
import CoreImage
import ZIPFoundation

struct PhotoPicker: UIViewControllerRepresentable {
    let onPick: (UIImage?) -> Void
    let onDismiss: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick, onDismiss: onDismiss)
    }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let onPick: (UIImage?) -> Void
        let onDismiss: () -> Void

        init(onPick: @escaping (UIImage?) -> Void, onDismiss: @escaping () -> Void) {
            self.onPick = onPick
            self.onDismiss = onDismiss
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            // SwiftUI owns the sheet; calling dismiss on the picker as well
            // could take the presenting screen down with it.
            DispatchQueue.main.async { self.onDismiss() }
            guard let provider = results.first?.itemProvider,
                  provider.canLoadObject(ofClass: UIImage.self) else {
                DispatchQueue.main.async { self.onPick(nil) }
                return
            }
            provider.loadObject(ofClass: UIImage.self) { object, _ in
                DispatchQueue.main.async {
                    self.onPick(object as? UIImage)
                }
            }
        }
    }
}

enum PasscodeImageTools {
    /// Downscales a picked photo so drawing and slicing stay fast and light.
    @MainActor
    static func prepare(_ image: UIImage, maxDimension: CGFloat = 1600) -> UIImage {
        let width = image.size.width
        let height = image.size.height
        let largest = max(width, height)
        guard largest > 0 else { return image }
        let factor = min(1, maxDimension / largest)
        let target = CGSize(
            width: max(1, (width * factor).rounded()),
            height: max(1, (height * factor).rounded())
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// Key "0" is stored as the whole bottom keypad row (three keys wide).
    /// For the in-app preview we show just the middle key slice.
    static func previewKeyImage(data: Data, digit: String) -> UIImage? {
        guard let image = UIImage(data: data) else { return nil }
        return previewKeyImage(image, digit: digit)
    }

    static func previewKeyImage(_ image: UIImage, digit: String) -> UIImage? {
        guard digit == "0", image.size.height > 0, image.size.width > image.size.height * 1.8,
              let cg = image.cgImage else { return image }
        let width = CGFloat(cg.width)
        let height = CGFloat(cg.height)
        let cropWidth = min(width, height * 305.0 / 287.0)
        let rect = CGRect(x: (width - cropWidth) / 2, y: 0, width: cropWidth, height: height)
        guard let cropped = cg.cropping(to: rect) else { return image }
        return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
    }

    /// Aspect ratio of the interactive preview card and the sliced keypad
    /// canvas. Zoom and pan in the preview are expressed in this canvas.
    static let keypadAspect: CGFloat = 915.0 / 1148.0

    /// Bakes the preview transform (pinch zoom around the center and a
    /// normalized pan offset) into the picture, on a keypad-aspect canvas
    /// with a transparent background.
    @MainActor
    static func baked(_ image: UIImage, zoom: CGFloat, offset: CGSize) -> UIImage {
        guard image.size.width > 0, image.size.height > 0 else { return image }
        let outputWidth: CGFloat = 1220
        let size = CGSize(width: outputWidth, height: (outputWidth / keypadAspect).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            let fillScale = max(size.width / image.size.width, size.height / image.size.height)
            let baseWidth = image.size.width * fillScale
            let baseHeight = image.size.height * fillScale
            let drawWidth = baseWidth * zoom
            let drawHeight = baseHeight * zoom
            let rect = CGRect(
                x: size.width / 2 + offset.width * size.width - drawWidth / 2,
                y: size.height / 2 + offset.height * size.height - drawHeight / 2,
                width: drawWidth,
                height: drawHeight
            )
            image.draw(in: rect)
        }
    }
}

enum PasscodeBackgroundRemover {
    static var isAvailable: Bool {
        if #available(iOS 17.0, *) { return true }
        return false
    }

    @MainActor
    static func removeBackground(from image: UIImage) async -> UIImage? {
        guard #available(iOS 17.0, *) else { return nil }
        guard let cg = normalizedCGImage(from: image) else { return nil }
        return await Task.detached(priority: .userInitiated) { () -> UIImage? in
            let request = VNGenerateForegroundInstanceMaskRequest()
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            do {
                try handler.perform([request])
            } catch {
                return nil
            }
            guard let observation = request.results?.first else { return nil }
            guard let maskBuffer = try? observation.generateScaledMaskForImage(
                forInstances: observation.allInstances,
                from: handler
            ) else { return nil }

            let input = CIImage(cgImage: cg)
            let mask = CIImage(cvPixelBuffer: maskBuffer)
            let clear = CIImage(color: .clear).cropped(to: input.extent)
            guard let filter = CIFilter(
                name: "CIBlendWithMask",
                parameters: [
                    kCIInputImageKey: input,
                    kCIInputBackgroundImageKey: clear,
                    kCIInputMaskImageKey: mask
                ]
            ), let output = filter.outputImage else { return nil }
            let context = CIContext()
            guard let outCG = context.createCGImage(output, from: input.extent) else { return nil }
            return UIImage(cgImage: outCG)
        }.value
    }

    @MainActor
    private static func normalizedCGImage(from image: UIImage) -> CGImage? {
        if image.imageOrientation == .up, let cg = image.cgImage { return cg }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        let upright = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        return upright.cgImage
    }
}

@MainActor
enum PasscodeThemeRenderer {
    /// One key button image as used by TelephonyUI (305×287 @3x).
    static let keySize = CGSize(width: 305, height: 287)
    /// The bottom keypad row (empty, 0, delete) is a single wide image.
    static let bottomRowSize = CGSize(width: 915, height: 287)

    /// Renders the chosen picture into TelephonyUI key images. In sliced mode
    /// the picture is split across the keypad grid; in full mode every key
    /// shows the whole picture. No digits are drawn — iOS renders them.
    /// The tiles stay transparent, so a picture with its background removed
    /// keeps a real transparent background on the phone.
    static func keyImages(from image: UIImage, sliced: Bool) -> [String: Data] {
        let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
        guard image.size.width > 0, image.size.height > 0 else { return [:] }
        var result: [String: Data] = [:]
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false

        if sliced {
            let canvasSize = CGSize(width: keySize.width * 3, height: keySize.height * 4)
            let canvas = canvasImage(from: image, size: canvasSize)
            for digit in digits {
                let size = digit == "0" ? bottomRowSize : keySize
                let renderer = UIGraphicsImageRenderer(size: size, format: format)
                let data = renderer.image { _ in
                    if digit == "0" {
                        canvas.draw(in: CGRect(
                            x: 0,
                            y: -keySize.height * 3,
                            width: canvasSize.width,
                            height: canvasSize.height
                        ))
                    } else {
                        let position = gridPosition(for: digit)
                        canvas.draw(in: CGRect(
                            x: -CGFloat(position.col) * keySize.width,
                            y: -CGFloat(position.row) * keySize.height,
                            width: canvasSize.width,
                            height: canvasSize.height
                        ))
                    }
                }.pngData()
                if let data { result[digit] = data }
            }
        } else {
            for digit in digits {
                let size = digit == "0" ? bottomRowSize : keySize
                let renderer = UIGraphicsImageRenderer(size: size, format: format)
                let data = renderer.image { _ in
                    if digit == "0" {
                        drawFit(image, in: CGRect(x: keySize.width, y: 0, width: keySize.width, height: keySize.height))
                    } else {
                        drawFit(image, in: CGRect(origin: .zero, size: size))
                    }
                }.pngData()
                if let data { result[digit] = data }
            }
        }
        return result
    }

    /// Rebuilds the full keypad-aspect artwork from a theme's key images so a
    /// catalog theme can be loaded into the draft editor for cropping/re-slicing.
    static func composeCanvas(keys: [String: UIImage]) -> UIImage? {
        guard !keys.isEmpty else { return nil }
        let size = CGSize(width: keySize.width * 3, height: keySize.height * 4)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            for digit in ["1", "2", "3", "4", "5", "6", "7", "8", "9"] {
                guard let image = keys[digit] else { continue }
                let position = gridPosition(for: digit)
                let rect = CGRect(
                    x: CGFloat(position.col) * keySize.width,
                    y: CGFloat(position.row) * keySize.height,
                    width: keySize.width,
                    height: keySize.height
                )
                drawFill(image, in: rect)
            }
            if let zero = keys["0"] {
                if zero.size.height > 0, zero.size.width > zero.size.height * 1.8 {
                    drawFill(zero, in: CGRect(x: 0, y: keySize.height * 3, width: size.width, height: keySize.height))
                } else {
                    drawFill(zero, in: CGRect(
                        x: keySize.width,
                        y: keySize.height * 3,
                        width: keySize.width,
                        height: keySize.height
                    ))
                }
            }
        }
    }

    /// Preview picture for the library tile: a small keypad with the theme.
    /// Sliced themes are tiled edge to edge like TelephonyUI draws them, so a
    /// photo theme stays one whole picture instead of being cut into circles.
    static func previewImage(keys: [String: Data], sliced: Bool = true) -> Data? {
        let width: CGFloat = 360
        let size = CGSize(width: width, height: (width / PasscodeImageTools.keypadAspect).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            let cg = context.cgContext
            UIColor(white: 0.055, alpha: 1).setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            if sliced {
                let cellW = size.width / 3
                let cellH = size.height / 4
                for digit in ["1", "2", "3", "4", "5", "6", "7", "8", "9"] {
                    guard let data = keys[digit],
                          let image = UIImage(data: data) else { continue }
                    let position = gridPosition(for: digit)
                    let rect = CGRect(
                        x: CGFloat(position.col) * cellW,
                        y: CGFloat(position.row) * cellH,
                        width: cellW,
                        height: cellH
                    )
                    drawFill(image, in: rect)
                }
                if let zeroData = keys["0"], let zero = UIImage(data: zeroData) {
                    if zero.size.height > 0, zero.size.width > zero.size.height * 1.8 {
                        // The 0 row is one wide strip spanning all three columns.
                        drawFill(zero, in: CGRect(x: 0, y: 3 * cellH, width: size.width, height: cellH))
                    } else {
                        drawFill(zero, in: CGRect(x: cellW, y: 3 * cellH, width: cellW, height: cellH))
                    }
                }
            } else {
                let keySide: CGFloat = 84
                let spacing: CGFloat = 14
                let startX = (size.width - (keySide * 3 + spacing * 2)) / 2
                let startY: CGFloat = 40
                for digit in ["1", "2", "3", "4", "5", "6", "7", "8", "9"] {
                    guard let data = keys[digit],
                          let image = PasscodeImageTools.previewKeyImage(data: data, digit: digit) else { continue }
                    let position = gridPosition(for: digit)
                    let rect = CGRect(
                        x: startX + CGFloat(position.col) * (keySide + spacing),
                        y: startY + CGFloat(position.row) * (keySide + spacing),
                        width: keySide,
                        height: keySide
                    )
                    drawCircular(image, in: rect, context: cg)
                }
                if let zeroData = keys["0"],
                   let zeroImage = PasscodeImageTools.previewKeyImage(data: zeroData, digit: "0") {
                    let rect = CGRect(
                        x: startX + (keySide + spacing),
                        y: startY + 3 * (keySide + spacing),
                        width: keySide,
                        height: keySide
                    )
                    drawCircular(zeroImage, in: rect, context: cg)
                }
            }
        }.pngData()
    }

    private static func gridPosition(for digit: String) -> (row: Int, col: Int) {
        if digit == "0" { return (3, 1) }
        let value = (Int(digit) ?? 1) - 1
        return (value / 3, value % 3)
    }

    private static func drawFill(_ image: UIImage, in rect: CGRect) {
        guard image.size.width > 0, image.size.height > 0 else { return }
        let scale = max(rect.width / image.size.width, rect.height / image.size.height)
        let width = image.size.width * scale
        let height = image.size.height * scale
        image.draw(in: CGRect(
            x: rect.midX - width / 2,
            y: rect.midY - height / 2,
            width: width,
            height: height
        ))
    }

    private static func drawFit(_ image: UIImage, in rect: CGRect) {
        let scale = min(rect.width / image.size.width, rect.height / image.size.height)
        let width = image.size.width * scale
        let height = image.size.height * scale
        image.draw(in: CGRect(
            x: rect.minX + (rect.width - width) / 2,
            y: rect.minY + (rect.height - height) / 2,
            width: width,
            height: height
        ))
    }

    private static func drawCircular(_ image: UIImage, in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.addEllipse(in: rect)
        context.clip()
        let scale = max(rect.width / image.size.width, rect.height / image.size.height)
        let width = image.size.width * scale
        let height = image.size.height * scale
        image.draw(in: CGRect(
            x: rect.midX - width / 2,
            y: rect.midY - height / 2,
            width: width,
            height: height
        ))
        context.restoreGState()
    }

    private static func canvasImage(from image: UIImage, size: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            let scale = max(size.width / image.size.width, size.height / image.size.height)
            let width = image.size.width * scale
            let height = image.size.height * scale
            image.draw(in: CGRect(
                x: (size.width - width) / 2,
                y: (size.height - height) / 2,
                width: width,
                height: height
            ))
        }
    }
}

extension PasscodeStore {
    /// Packs already rendered key images into a .passthm archive and saves
    /// the result as a custom theme.
    func createCustomTheme(
        name: String,
        keys: [String: Data],
        previewData: Data?,
        backgroundData: Data?,
        sliced: Bool
    ) async -> Result<PasscodeTheme, Error> {
        let vault = vaultRoot
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let result = await Task.detached(priority: .userInitiated) { () -> Result<PasscodeTheme, Error> in
            Result {
                let fm = FileManager.default
                let id = UUID().uuidString
                let dir = vault.appendingPathComponent(id, isDirectory: true)
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                do {
                    guard !keys.isEmpty else { throw PasscodeInstallError.noKeyImages }
                    var keyFiles: [String: String] = [:]
                    let staging = fm.temporaryDirectory.appendingPathComponent("jelly-custom-\(UUID().uuidString)", isDirectory: true)
                    let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
                    let suffix = major >= 18 ? "10" : (major >= 16 ? "9" : "8")
                    let bundleDir = staging.appendingPathComponent("TelephonyUI-\(suffix)", isDirectory: true)
                    try fm.createDirectory(at: bundleDir, withIntermediateDirectories: true)
                    defer { try? fm.removeItem(at: staging) }
                    for (digit, data) in keys {
                        let keyFile = "key-\(digit).png"
                        try data.write(to: dir.appendingPathComponent(keyFile), options: .atomic)
                        keyFiles[digit] = keyFile
                        try data.write(to: bundleDir.appendingPathComponent("en-\(digit)---white.png"), options: .atomic)
                    }
                    var previewFile: String?
                    if let previewData {
                        try? previewData.write(to: dir.appendingPathComponent("preview.png"), options: .atomic)
                        previewFile = "preview.png"
                    }
                    var backgroundFile: String?
                    if let backgroundData {
                        try? backgroundData.write(to: dir.appendingPathComponent("background.png"), options: .atomic)
                        backgroundFile = "background.png"
                    }
                    let archiveName = "theme.passthm"
                    let archiveURL = dir.appendingPathComponent(archiveName)
                    if fm.fileExists(atPath: archiveURL.path) { try fm.removeItem(at: archiveURL) }
                    try fm.zipItem(at: staging, to: archiveURL, shouldKeepParent: false)
                    let theme = PasscodeTheme(
                        id: id,
                        name: cleanedName.isEmpty ? "My theme" : cleanedName,
                        author: nil,
                        summary: nil,
                        archiveFile: archiveName,
                        previewFile: previewFile,
                        keyFiles: keyFiles,
                        importedAt: Date(),
                        isImported: true,
                        backgroundFile: backgroundFile,
                        slicedKeys: sliced
                    )
                    if let meta = try? JSONEncoder().encode(theme) {
                        try? meta.write(to: dir.appendingPathComponent("meta.json"), options: .atomic)
                    }
                    return theme
                } catch {
                    try? fm.removeItem(at: dir)
                    throw error
                }
            }
        }.value
        if case .success(let theme) = result {
            addTheme(theme, makeSelected: true)
        }
        return result
    }
}
