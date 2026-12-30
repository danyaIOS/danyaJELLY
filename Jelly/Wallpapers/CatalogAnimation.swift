//
//  CatalogAnimation.swift
//  Jelly
//
//  High-quality animated previews for the wallpaper catalog.
//  A streaming player decodes GIF frames one by one in the background, uploads
//  each frame into a GPU texture and renders the preview with Metal at the
//  display refresh rate (up to 120Hz on ProMotion iPhones). Every pair of
//  consecutive source frames is crossfaded on the GPU, and the render is
//  sharpened at the view's native pixel resolution (up to 4K-class drawables
//  on iPad), so previews stay smooth and crisp without keeping every frame in
//  memory.
//

import UIKit
import ImageIO
import Metal
import MetalKit
import SwiftUI

// MARK: - GIF metadata

final class CatalogGIF {
    let data: Data
    /// Reused ImageIO source — parsing the GIF container once instead of
    /// creating a new source for every decoded frame.
    let source: CGImageSource
    let pixelSize: CGSize
    let frameCount: Int
    let delays: [Double]
    let totalDuration: Double
    /// First frame at display size — shown underneath the Metal player so
    /// previews stay visible even if the GPU view cannot draw.
    let stillImage: UIImage?

    init?(data: Data) {
        guard !data.isEmpty else { return nil }
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else { return nil }

        var width = 0
        var height = 0
        if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
            height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        }
        if width == 0 || height == 0,
           let first = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCache: false] as CFDictionary) {
            width = first.width
            height = first.height
        }
        guard width > 0, height > 0 else { return nil }

        var rawDelays: [Double] = []
        if count == 1 {
            rawDelays = [1.0]
        } else {
            rawDelays.reserveCapacity(count)
            for index in 0..<count {
                var delay = 0.1
                if let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
                   let gif = properties[kCGImagePropertyGIFDictionary] as? [CFString: Any] {
                    let unclamped = (gif[kCGImagePropertyGIFUnclampedDelayTime] as? NSNumber)?.doubleValue
                    let clamped = (gif[kCGImagePropertyGIFDelayTime] as? NSNumber)?.doubleValue
                    delay = unclamped ?? clamped ?? 0.1
                }
                rawDelays.append(delay < 0.02 ? 0.1 : delay)
            }
        }

        let total = rawDelays.reduce(0, +)
        let maxDuration = 12.0
        if total > maxDuration, total > 0 {
            let scale = maxDuration / total
            rawDelays = rawDelays.map { max(0.02, $0 * scale) }
        }

        self.data = data
        self.source = source
        self.pixelSize = CGSize(width: width, height: height)
        self.frameCount = count
        self.delays = rawDelays
        self.totalDuration = rawDelays.reduce(0, +)
        let stillOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 600
        ]
        if let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, stillOptions as CFDictionary) {
            self.stillImage = UIImage(cgImage: cg)
        } else {
            self.stillImage = nil
        }
    }

    private let decodeLock = NSLock()

    /// Decodes a frame from the shared source; the lock keeps concurrent
    /// players of the same GIF safe.
    func image(at index: Int) -> CGImage? {
        decodeLock.lock()
        defer { decodeLock.unlock() }
        return CGImageSourceCreateImageAtIndex(source, index, [kCGImageSourceShouldCache: false] as CFDictionary)
    }
}

private final class CatalogGIFBox {
    let gif: CatalogGIF

    init(_ gif: CatalogGIF) {
        self.gif = gif
    }
}

/// Limits how many preview GIFs download at the same time.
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
final class CatalogGIFLoader {
    static let shared = CatalogGIFLoader()

    private let cache = NSCache<NSString, CatalogGIFBox>()
    private var inFlight: [String: Task<CatalogGIF?, Never>] = [:]

    private init() {
        cache.countLimit = 64
        cache.totalCostLimit = 64 * 1024 * 1024
    }

    func cachedGIF(for url: URL) -> CatalogGIF? {
        cache.object(forKey: url.absoluteString as NSString)?.gif
    }

    func gif(for url: URL) async -> CatalogGIF? {
        let key = url.absoluteString
        if let cached = cache.object(forKey: key as NSString)?.gif {
            return cached
        }
        if let task = inFlight[key] {
            return await task.value
        }
        let task = Task<CatalogGIF?, Never> { [weak self] in
            await CatalogLoadGate.shared.acquire()
            let data = await Self.fetch(url)
            var gif: CatalogGIF?
            if let data {
                gif = await Task.detached(priority: .utility) {
                    CatalogGIF(data: data)
                }.value
            }
            await CatalogLoadGate.shared.release()
            if let gif, let self {
                let stillCost = gif.stillImage.map { Int($0.size.width * $0.size.height * 4) } ?? 0
                self.cache.setObject(CatalogGIFBox(gif), forKey: key as NSString, cost: gif.data.count + stillCost)
            }
            return gif
        }
        inFlight[key] = task
        let result = await task.value
        inFlight[key] = nil
        return result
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
}

// MARK: - Metal pipeline

final class CatalogMetal {
    static let shared: CatalogMetal? = CatalogMetal()

    let device: MTLDevice
    let queue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState
    let sampler: MTLSamplerState

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue() else { return nil }
        let shaderSource = """
        #include <metal_stdlib>
        using namespace metal;

        struct VOut {
            float4 position [[position]];
            float2 uv;
        };

        struct Uniforms {
            float phase;
            float hasNext;
            float2 texSize;
            float2 uvScale;
            float fitMode;
            float pad;
        };

        vertex VOut catalogVertex(uint vid [[vertex_id]]) {
            float2 pos = float2((vid == 1) ? 3.0 : -1.0, (vid == 2) ? 3.0 : -1.0);
            VOut out;
            out.position = float4(pos, 0.0, 1.0);
            out.uv = float2((pos.x + 1.0) * 0.5, 1.0 - (pos.y + 1.0) * 0.5);
            return out;
        }

        float4 sharpenedSample(texture2d<float> tex, sampler s, float2 uv, float2 px) {
            float4 c = tex.sample(s, uv);
            float4 n = tex.sample(s, uv + float2(px.x, 0.0));
            float4 p = tex.sample(s, uv - float2(px.x, 0.0));
            float4 q = tex.sample(s, uv + float2(0.0, px.y));
            float4 r = tex.sample(s, uv - float2(0.0, px.y));
            float4 blur = (n + p + q + r) * 0.25;
            return clamp(c + (c - blur) * 0.35, 0.0, 1.0);
        }

        fragment float4 catalogFragment(VOut in [[stage_in]],
                                        constant Uniforms &u [[buffer(0)]],
                                        texture2d<float> texA [[texture(0)]],
                                        texture2d<float> texB [[texture(1)]],
                                        sampler samp [[sampler(0)]]) {
            float2 uv = in.uv;
            if (u.fitMode > 0.5) {
                uv = 0.5 + (uv - 0.5) / u.uvScale;
                if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
                    return float4(0.0, 0.0, 0.0, 0.0);
                }
            } else {
                uv = 0.5 + (uv - 0.5) * u.uvScale;
            }
            float2 px = 1.0 / u.texSize;
            float4 a = sharpenedSample(texA, samp, uv, px);
            float4 result = a;
            if (u.hasNext > 0.5) {
                float4 b = sharpenedSample(texB, samp, uv, px);
                result = mix(a, b, clamp(u.phase, 0.0, 1.0));
            }
            return result;
        }
        """
        guard let library = try? device.makeLibrary(source: shaderSource, options: nil),
              let vertexFunction = library.makeFunction(name: "catalogVertex"),
              let fragmentFunction = library.makeFunction(name: "catalogFragment") else { return nil }

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        descriptor.colorAttachments[0].isBlendingEnabled = true
        descriptor.colorAttachments[0].rgbBlendOperation = .add
        descriptor.colorAttachments[0].alphaBlendOperation = .add
        descriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        descriptor.colorAttachments[0].sourceAlphaBlendFactor = .one
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor) else { return nil }

        let samplerDescriptor = MTLSamplerDescriptor()
        samplerDescriptor.minFilter = .linear
        samplerDescriptor.magFilter = .linear
        samplerDescriptor.mipFilter = .notMipmapped
        samplerDescriptor.sAddressMode = .clampToEdge
        samplerDescriptor.tAddressMode = .clampToEdge
        guard let sampler = device.makeSamplerState(descriptor: samplerDescriptor) else { return nil }

        self.device = device
        self.queue = queue
        self.pipeline = pipeline
        self.sampler = sampler
    }
}

private struct CatalogUniforms {
    var phase: Float
    var hasNext: Float
    var texWidth: Float
    var texHeight: Float
    var uvScaleX: Float
    var uvScaleY: Float
    var fitMode: Float
    var pad: Float = 0
}

// MARK: - Streaming player view

final class CatalogPlayerView: MTKView, MTKViewDelegate {
    private var gif: CatalogGIF?
    private var fill = true
    private var generation = 0
    private var visible = true
    private var appActive = true
    private var observers: [NSObjectProtocol] = []

    private let decodeQueue = DispatchQueue(label: "jelly.catalog.gif.decode", qos: .userInitiated)
    private var uploadBuffer = [UInt8]()

    private var textures: [MTLTexture?] = [nil, nil]
    private var currentSlot = 0
    private var nextSlot = 1
    private var currentIndex = 0
    private var nextIndex = 0
    private var currentReady = false
    private var nextReady = false
    private var decodeInFlight = false
    private var frameStart: CFTimeInterval = 0
    private var phase: Float = 0

    override init(frame: CGRect, device: MTLDevice?) {
        super.init(frame: frame, device: device)
        framebufferOnly = true
        presentsWithTransaction = false
        isOpaque = false
        backgroundColor = .clear
        clearColor = MTLClearColorMake(0, 0, 0, 0)
        colorPixelFormat = .bgra8Unorm
        enableSetNeedsDisplay = false
        isPaused = true
        preferredFramesPerSecond = ProcessInfo.processInfo.isLowPowerModeEnabled ? 24 : 30
        autoResizeDrawable = true
        delegate = self
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.appActive = false
            self?.updatePaused()
        })
        observers.append(center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.appActive = true
            self?.updatePaused()
        })
        observers.append(center.addObserver(forName: Notification.Name.NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            self?.preferredFramesPerSecond = ProcessInfo.processInfo.isLowPowerModeEnabled ? 24 : 30
        })
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    private func updatePaused() {
        isPaused = !(gif != nil && window != nil && visible && appActive)
    }

    func setVisible(_ newVisible: Bool) {
        guard visible != newVisible else { return }
        visible = newVisible
        updatePaused()
    }

    func setGIF(_ newGIF: CatalogGIF?, fill: Bool) {
        if self.gif === newGIF {
            if self.fill != fill {
                self.fill = fill
                updatePaused()
            }
            return
        }
        self.gif = newGIF
        self.fill = fill
        generation += 1
        let gen = generation
        textures = [nil, nil]
        currentSlot = 0
        nextSlot = 1
        currentIndex = 0
        nextIndex = 0
        currentReady = false
        nextReady = false
        decodeInFlight = false
        phase = 0
        guard let newGIF, newGIF.frameCount > 0 else {
            updatePaused()
            return
        }
        let startIndex = 0
        requestDecode(index: startIndex, slot: 0, asCurrent: true, generation: gen, sourceGIF: newGIF)
        updatePaused()
    }

    func shutdown() {
        generation += 1
        gif = nil
        textures = [nil, nil]
        currentReady = false
        nextReady = false
        updatePaused()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil, gif != nil, !currentReady, !decodeInFlight {
            let gen = generation
            requestDecode(index: 0, slot: 0, asCurrent: true, generation: gen, sourceGIF: gif)
        }
        updatePaused()
    }

    private func requestDecode(index: Int, slot: Int, asCurrent: Bool, generation gen: Int, sourceGIF: CatalogGIF?) {
        guard let gif = sourceGIF, let device = device, !decodeInFlight else { return }
        decodeInFlight = true
        let targetIndex = max(0, min(index, gif.frameCount - 1))
        let reusable = textures[slot]

        decodeQueue.async { [weak self] in
            guard let self else { return }
            var texture: MTLTexture?
            if let cgImage = gif.image(at: targetIndex) {
                texture = self.makeTexture(from: cgImage, device: device, reusing: reusable)
            }
            DispatchQueue.main.async {
                guard self.generation == gen else { return }
                self.decodeInFlight = false
                guard let texture else {
                    if asCurrent {
                        self.currentReady = false
                    }
                    return
                }
                self.textures[slot] = texture
                if asCurrent {
                    self.currentIndex = targetIndex
                    self.currentSlot = slot
                    self.currentReady = true
                    self.frameStart = CACurrentMediaTime()
                    self.phase = 0
                    if gif.frameCount > 1 {
                        let upcoming = (targetIndex + 1) % gif.frameCount
                        self.nextIndex = upcoming
                        self.nextSlot = 1 - slot
                        self.nextReady = false
                        self.requestDecode(index: upcoming, slot: self.nextSlot, asCurrent: false, generation: gen, sourceGIF: gif)
                    }
                } else {
                    self.nextReady = true
                }
            }
        }
    }

    private func makeTexture(from image: CGImage, device: MTLDevice, reusing existing: MTLTexture?) -> MTLTexture? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else { return nil }
        let bytesPerRow = width * 4
        let needed = bytesPerRow * height
        if uploadBuffer.count < needed {
            uploadBuffer = [UInt8](repeating: 0, count: needed)
        }
        let drawn: Bool = uploadBuffer.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }

        let texture: MTLTexture
        if let existing, existing.width == width, existing.height == height {
            texture = existing
        } else {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .rgba8Unorm,
                width: width,
                height: height,
                mipmapped: false
            )
            descriptor.usage = .shaderRead
            descriptor.storageMode = .shared
            guard let made = device.makeTexture(descriptor: descriptor) else { return nil }
            texture = made
        }
        uploadBuffer.withUnsafeBytes { buffer in
            if let base = buffer.baseAddress {
                texture.replace(
                    region: MTLRegionMake2D(0, 0, width, height),
                    mipmapLevel: 0,
                    withBytes: base,
                    bytesPerRow: bytesPerRow
                )
            }
        }
        return texture
    }

    // MARK: MTKViewDelegate

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let metal = CatalogMetal.shared,
              let gif = gif,
              currentReady,
              let passDescriptor = currentRenderPassDescriptor,
              let drawable = currentDrawable else { return }

        let now = CACurrentMediaTime()
        let delay = gif.delays[min(currentIndex, max(gif.delays.count - 1, 0))]
        var elapsed = now - frameStart
        if elapsed >= delay {
            if gif.frameCount > 1 && nextReady {
                currentIndex = nextIndex
                currentSlot = nextSlot
                nextSlot = 1 - currentSlot
                nextReady = false
                frameStart = now
                elapsed = 0
                phase = 0
                let upcoming = (currentIndex + 1) % gif.frameCount
                nextIndex = upcoming
                requestDecode(index: upcoming, slot: nextSlot, asCurrent: false, generation: generation, sourceGIF: gif)
            } else {
                phase = 0
                elapsed = 0
            }
        }
        if let currentTexture = textures[currentSlot] {
            let texA: MTLTexture = currentTexture
            let texB: MTLTexture = nextReady ? (textures[nextSlot] ?? texA) : texA
            if nextReady && gif.frameCount > 1 {
                phase = Float(min(1.0, max(0.0, elapsed / max(delay, 0.02))))
            } else {
                phase = 0
            }

            guard let commandBuffer = metal.queue.makeCommandBuffer(),
                  let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDescriptor) else { return }
            encoder.setRenderPipelineState(metal.pipeline)
            encoder.setFragmentTexture(texA, index: 0)
            encoder.setFragmentTexture(texB, index: 1)
            encoder.setFragmentSamplerState(metal.sampler, index: 0)

            let drawableWidth = max(Float(drawableSize.width), 1)
            let drawableHeight = max(Float(drawableSize.height), 1)
            let viewAspect = drawableWidth / drawableHeight
            let texAspect = Float(texA.width) / Float(max(texA.height, 1))
            var scaleX: Float = 1
            var scaleY: Float = 1
            if fill {
                if viewAspect > texAspect {
                    scaleY = texAspect / viewAspect
                } else {
                    scaleX = viewAspect / texAspect
                }
            } else {
                if viewAspect > texAspect {
                    scaleX = texAspect / viewAspect
                } else {
                    scaleY = viewAspect / texAspect
                }
            }
            var uniforms = CatalogUniforms(
                phase: phase,
                hasNext: (nextReady && gif.frameCount > 1) ? 1 : 0,
                texWidth: Float(texA.width),
                texHeight: Float(texA.height),
                uvScaleX: scaleX,
                uvScaleY: scaleY,
                fitMode: fill ? 0 : 1
            )
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<CatalogUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            commandBuffer.present(drawable)
            commandBuffer.commit()
        } else {
            passDescriptor.colorAttachments[0].loadAction = .clear
            if let commandBuffer = metal.queue.makeCommandBuffer(),
               let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDescriptor) {
                encoder.endEncoding()
                commandBuffer.present(drawable)
                commandBuffer.commit()
            }
        }
    }
}

struct CatalogGIFView: UIViewRepresentable {
    let gif: CatalogGIF?
    var fill: Bool = true
    var isVisible: Bool = true

    func makeUIView(context: Context) -> CatalogPlayerView {
        CatalogPlayerView(frame: .zero, device: CatalogMetal.shared?.device)
    }

    func updateUIView(_ uiView: CatalogPlayerView, context: Context) {
        uiView.setGIF(gif, fill: fill)
        uiView.setVisible(isVisible)
    }

    static func dismantleUIView(_ uiView: CatalogPlayerView, coordinator: ()) {
        uiView.shutdown()
    }
}

/// Catalog preview: the still first frame stays underneath while the Metal
/// player animates the GIF above it, so a picture is always visible.
struct CatalogPreview: View {
    let gif: CatalogGIF?
    var fill: Bool = true
    var isVisible: Bool = true

    var body: some View {
        ZStack {
            if let image = gif?.stillImage {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: fill ? .fill : .fit)
            }
            if CatalogMetal.shared != nil {
                CatalogGIFView(gif: gif, fill: fill, isVisible: isVisible)
            }
        }
    }
}
