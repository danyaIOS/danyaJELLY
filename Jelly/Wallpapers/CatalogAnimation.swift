//
//  CatalogAnimation.swift
//  Jelly
//
//  Lightweight animated preview playback for the wallpaper catalog.
//  GIF previews are decoded once into a small set of downscaled frames and
//  played by Core Animation on a single layer (CAKeyframeAnimation on
//  `contents`), so the grid stays smooth and SwiftUI never redraws per frame.
//

import UIKit
import ImageIO
import QuartzCore
import SwiftUI

final class CatalogAnimation {
    let frames: [CGImage]
    let keyTimes: [NSNumber]
    let duration: TimeInterval
    let pixelSize: CGSize
    let cost: Int

    init?(frames: [CGImage], durations: [Double]) {
        guard !frames.isEmpty else { return nil }
        self.frames = frames
        let safeDurations = durations.map { max(0.02, min($0, 1.0)) }
        let total = max(0.05, safeDurations.reduce(0, +))
        self.duration = min(total, 12.0)
        var cumulative: [NSNumber] = []
        var running = 0.0
        for value in safeDurations {
            // Discrete keyframes use the start time of each frame, so the last
            // frame stays visible for its own share of the loop.
            cumulative.append(NSNumber(value: min(0.999, running / total)))
            running += value
        }
        self.keyTimes = cumulative
        self.pixelSize = CGSize(width: frames[0].width, height: frames[0].height)
        var bytes = 0
        for frame in frames {
            bytes += frame.bytesPerRow * frame.height
        }
        self.cost = max(bytes, 1)
    }
}

private final class CatalogAnimationBox {
    let animation: CatalogAnimation

    init(_ animation: CatalogAnimation) {
        self.animation = animation
    }
}

/// Limits how many preview GIFs download and decode at the same time.
private actor CatalogLoadGate {
    static let shared = CatalogLoadGate(limit: 3)
    private let limit: Int
    private var active = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(limit: Int) {
        self.limit = limit
    }

    func acquire() async {
        if active < limit {
            active += 1
            return
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            waiters.append(continuation)
        }
    }

    func release() {
        if waiters.isEmpty {
            active = max(0, active - 1)
        } else {
            let next = waiters.removeFirst()
            next.resume()
        }
    }
}

@MainActor
final class CatalogAnimationLoader {
    static let shared = CatalogAnimationLoader()

    private let cache = NSCache<NSString, CatalogAnimationBox>()
    private var inFlight: [String: Task<CatalogAnimation?, Never>] = [:]

    private init() {
        cache.countLimit = 80
        cache.totalCostLimit = 80 * 1024 * 1024
    }

    func cachedAnimation(for url: URL, maxPixel: CGFloat, maxFrames: Int) -> CatalogAnimation? {
        cache.object(forKey: cacheKey(url, maxPixel, maxFrames) as NSString)?.animation
    }

    func animation(for url: URL, maxPixel: CGFloat, maxFrames: Int) async -> CatalogAnimation? {
        let key = cacheKey(url, maxPixel, maxFrames)
        if let cached = cache.object(forKey: key as NSString)?.animation {
            return cached
        }
        if let task = inFlight[key] {
            return await task.value
        }
        let task = Task<CatalogAnimation?, Never> { [weak self] in
            await CatalogLoadGate.shared.acquire()
            let data = await Self.fetch(url)
            var decoded: CatalogAnimation?
            if let data {
                decoded = await Task.detached(priority: .utility) {
                    Self.decode(data: data, maxPixel: maxPixel, maxFrames: maxFrames)
                }.value
            }
            await CatalogLoadGate.shared.release()
            if let decoded, let self {
                self.cache.setObject(CatalogAnimationBox(decoded), forKey: key as NSString, cost: decoded.cost)
            }
            return decoded
        }
        inFlight[key] = task
        let result = await task.value
        inFlight[key] = nil
        return result
    }

    private func cacheKey(_ url: URL, _ maxPixel: CGFloat, _ maxFrames: Int) -> String {
        "\(url.absoluteString)|\(Int(maxPixel))|\(maxFrames)"
    }

    private nonisolated static func fetch(_ url: URL) async -> Data? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              !data.isEmpty else { return nil }
        return data
    }

    private nonisolated static func decode(data: Data, maxPixel: CGFloat, maxFrames: Int) -> CatalogAnimation? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else { return nil }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: false,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]

        if count == 1 {
            guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
            return CatalogAnimation(frames: [cg], durations: [1.0])
        }

        let chosen: [Int]
        if count <= maxFrames {
            chosen = Array(0..<count)
        } else {
            var indices = Set<Int>()
            for i in 0..<maxFrames {
                let index = min(count - 1, Int(Double(i) * Double(count) / Double(maxFrames)))
                indices.insert(index)
            }
            chosen = indices.sorted()
        }

        var frames: [CGImage] = []
        var durations: [Double] = []
        let baseGap = max(1, count / max(maxFrames, 1))
        for (position, index) in chosen.enumerated() {
            guard let cg = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) else { continue }
            frames.append(cg)
            let nextIndex = position + 1 < chosen.count ? chosen[position + 1] : min(count, index + baseGap)
            let gap = max(1, nextIndex - index)
            durations.append(frameDuration(source: source, index: index) * Double(gap))
        }
        guard !frames.isEmpty else { return nil }
        return CatalogAnimation(frames: frames, durations: durations)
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

// MARK: - Core Animation powered view

/// Plays a sequence of decoded frames as a continuous crossfade: the bottom
/// layer steps through the source frames while a second layer holds the next
/// frame and fades in linearly over the whole frame interval. Core Animation
/// composites the blend at the display refresh rate (up to 120Hz on ProMotion
/// iPhones), so playback stays completely smooth even when the preview GIF
/// only has 10–20 frames per second.
final class GIFLayerView: UIView {
    private let baseLayer = CALayer()
    private let fadeLayer = CALayer()

    private let baseKey = "jelly.catalog.base"
    private let fadeContentsKey = "jelly.catalog.fade.contents"
    private let fadeOpacityKey = "jelly.catalog.fade.opacity"

    private var currentKey: String?
    private var currentAnimation: CatalogAnimation?
    private var currentFill = true

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = true
        isUserInteractionEnabled = false
        baseLayer.masksToBounds = true
        fadeLayer.masksToBounds = true
        fadeLayer.opacity = 0
        layer.addSublayer(baseLayer)
        layer.addSublayer(fadeLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        baseLayer.frame = bounds
        fadeLayer.frame = bounds
        CATransaction.commit()
    }

    func setAnimation(_ animation: CatalogAnimation?, fill: Bool) {
        let key: String?
        if let animation, let first = animation.frames.first {
            key = "\(ObjectIdentifier(first).hashValue)-\(animation.frames.count)-\(fill)"
        } else {
            key = nil
        }
        if key == currentKey { return }
        currentKey = key
        currentAnimation = animation
        currentFill = fill
        apply()
    }

    private func removeAnimations() {
        baseLayer.removeAnimation(forKey: baseKey)
        fadeLayer.removeAnimation(forKey: fadeContentsKey)
        fadeLayer.removeAnimation(forKey: fadeOpacityKey)
    }

    private func apply() {
        removeAnimations()
        let gravity: CALayerContentsGravity = currentFill ? .resizeAspectFill : .resizeAspect
        baseLayer.contentsGravity = gravity
        fadeLayer.contentsGravity = gravity
        fadeLayer.opacity = 0
        guard let animation = currentAnimation, let first = animation.frames.first else {
            baseLayer.contents = nil
            fadeLayer.contents = nil
            return
        }
        let frames = animation.frames
        baseLayer.contents = first
        fadeLayer.contents = frames.count > 1 ? frames[1] : first
        guard frames.count > 1, window != nil else { return }

        // Bottom layer: current source frame held for its time slot.
        let baseAnimation = CAKeyframeAnimation(keyPath: "contents")
        baseAnimation.values = frames
        baseAnimation.keyTimes = animation.keyTimes
        baseAnimation.duration = animation.duration
        baseAnimation.repeatCount = .infinity
        baseAnimation.calculationMode = .discrete
        baseAnimation.isRemovedOnCompletion = false
        baseLayer.add(baseAnimation, forKey: baseKey)

        // Top layer: next source frame (wraps to the first frame at the end).
        var shifted = Array(frames.dropFirst())
        shifted.append(first)
        let fadeContents = CAKeyframeAnimation(keyPath: "contents")
        fadeContents.values = shifted
        fadeContents.keyTimes = animation.keyTimes
        fadeContents.duration = animation.duration
        fadeContents.repeatCount = .infinity
        fadeContents.calculationMode = .discrete
        fadeContents.isRemovedOnCompletion = false
        fadeLayer.add(fadeContents, forKey: fadeContentsKey)

        // Opacity ramps from 0 to 1 during every frame interval and snaps back
        // at the frame boundary, producing a continuous crossfade between the
        // current and the next frame at the display refresh rate.
        let starts = animation.keyTimes.map { $0.doubleValue }
        let epsilon = 0.00008
        var times: [NSNumber] = []
        var values: [NSNumber] = []
        for index in starts.indices {
            let start = starts[index]
            let nextStart = index + 1 < starts.count ? starts[index + 1] : 1.0
            times.append(NSNumber(value: start))
            values.append(0)
            let rampEnd = max(start, min(1.0, nextStart - epsilon))
            times.append(NSNumber(value: rampEnd))
            values.append(1)
        }
        times.append(NSNumber(value: 1.0))
        values.append(1)

        let opacity = CAKeyframeAnimation(keyPath: "opacity")
        opacity.values = values
        opacity.keyTimes = times
        opacity.duration = animation.duration
        opacity.repeatCount = .infinity
        opacity.calculationMode = .linear
        opacity.isRemovedOnCompletion = false
        fadeLayer.add(opacity, forKey: fadeOpacityKey)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            removeAnimations()
        } else if baseLayer.animation(forKey: baseKey) == nil {
            apply()
        }
    }
}

struct CatalogGIFView: UIViewRepresentable {
    let animation: CatalogAnimation?
    var fill: Bool = true

    func makeUIView(context: Context) -> GIFLayerView {
        let view = GIFLayerView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: GIFLayerView, context: Context) {
        uiView.setAnimation(animation, fill: fill)
    }
}
