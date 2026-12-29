//
//  PasscodeEditor.swift
//  Jelly
//
//  Custom passcode theme editor helpers: photo picker, background removal
//  (Vision, iOS 17+) and theme rendering that turns a chosen picture into
//  either a mosaic of circular key slices or full-picture keys, then packs
//  them into a .passthm archive ready to be applied.
//

import SwiftUI
import UIKit
import PhotosUI
import Vision
import CoreImage
import ZIPFoundation

struct PhotoPicker: UIViewControllerRepresentable {
    let onPick: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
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

        init(onPick: @escaping (UIImage?) -> Void) {
            self.onPick = onPick
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider,
                  provider.canLoadObject(ofClass: UIImage.self) else {
                onPick(nil)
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

enum PasscodeBackgroundRemover {
    static var isAvailable: Bool {
        if #available(iOS 17.0, *) { return true }
        return false
    }

    static func removeBackground(from image: UIImage) async -> UIImage? {
        guard #available(iOS 17.0, *) else { return nil }
        return await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let cg = normalizedCGImage(from: image) else { return nil }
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

enum PasscodeThemeRenderer {
    static let keySize: CGFloat = 180

    static func keyImages(from image: UIImage, sliced: Bool) -> [String: Data] {
        let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
        let canvas = sliced ? canvasImage(from: image, size: CGSize(width: 540, height: 720)) : image
        var result: [String: Data] = [:]
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let rect = CGRect(x: 0, y: 0, width: keySize, height: keySize)
        let renderer = UIGraphicsImageRenderer(size: rect.size, format: format)
        for digit in digits {
            let data = renderer.image { context in
                let cg = context.cgContext
                cg.setFillColor(UIColor(white: 0.12, alpha: 0.94).cgColor)
                cg.fillEllipse(in: rect)
                cg.saveGState()
                cg.addEllipse(in: rect)
                cg.clip()
                if sliced {
                    let position = gridPosition(for: digit)
                    let drawRect = CGRect(
                        x: -CGFloat(position.col) * keySize,
                        y: -CGFloat(position.row) * keySize,
                        width: keySize * 3,
                        height: keySize * 4
                    )
                    canvas.draw(in: drawRect)
                } else {
                    let scale = min(keySize / canvas.size.width, keySize / canvas.size.height)
                    let width = canvas.size.width * scale
                    let height = canvas.size.height * scale
                    canvas.draw(in: CGRect(
                        x: (keySize - width) / 2,
                        y: (keySize - height) / 2,
                        width: width,
                        height: height
                    ))
                }
                cg.restoreGState()
                let paragraph = NSMutableParagraphStyle()
                paragraph.alignment = .center
                let attributes: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 62, weight: .semibold),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.95),
                    .paragraphStyle: paragraph
                ]
                let string = NSAttributedString(string: digit, attributes: attributes)
                let textSize = string.size()
                string.draw(at: CGPoint(
                    x: (keySize - textSize.width) / 2,
                    y: (keySize - textSize.height) / 2 - 2
                ))
            }.pngData()
            if let data { result[digit] = data }
        }
        return result
    }

    static func previewImage(keys: [String: Data]) -> Data? {
        let size = CGSize(width: 360, height: 480)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            UIColor(white: 0.055, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let keySide: CGFloat = 84
            let spacing: CGFloat = 14
            let startX = (size.width - (keySide * 3 + spacing * 2)) / 2
            let startY: CGFloat = 60
            for digit in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"] {
                guard let data = keys[digit], let image = UIImage(data: data) else { continue }
                let position = gridPosition(for: digit)
                let x = startX + CGFloat(position.col) * (keySide + spacing)
                let y = startY + CGFloat(position.row) * (keySide + spacing + 8)
                image.draw(in: CGRect(x: x, y: y, width: keySide, height: keySide))
            }
        }.pngData()
    }

    private static func gridPosition(for digit: String) -> (row: Int, col: Int) {
        if digit == "0" { return (3, 1) }
        let value = (Int(digit) ?? 1) - 1
        return (value / 3, value % 3)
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
    /// Renders the chosen picture into key images, packs them into a
    /// .passthm archive and saves the result as a custom theme.
    func createCustomTheme(
        name: String,
        image: UIImage,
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
                    let keys = PasscodeThemeRenderer.keyImages(from: image, sliced: sliced)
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
                    if let preview = PasscodeThemeRenderer.previewImage(keys: keys) {
                        try? preview.write(to: dir.appendingPathComponent("preview.png"), options: .atomic)
                    }
                    let archiveName = "theme.passthm"
                    let archiveURL = dir.appendingPathComponent(archiveName)
                    if fm.fileExists(atPath: archiveURL.path) { try fm.removeItem(at: archiveURL) }
                    try fm.zipItem(at: staging, to: archiveURL, shouldKeepParent: false)
                    return PasscodeTheme(
                        id: id,
                        name: cleanedName.isEmpty ? "My theme" : cleanedName,
                        author: nil,
                        summary: nil,
                        archiveFile: archiveName,
                        previewFile: "preview.png",
                        keyFiles: keyFiles,
                        importedAt: Date(),
                        isImported: true
                    )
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
