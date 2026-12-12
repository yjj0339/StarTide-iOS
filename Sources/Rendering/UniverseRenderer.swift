import Foundation
import Metal
import MetalKit
import simd

struct Particle {
    var position: SIMD2<Float>
    var velocity: SIMD2<Float>
    var color: SIMD4<Float>
    var size: Float
    var seed: Float
}

struct SimulationUniforms {
    var dt: Float = 0
    var time: Float = 0
    var gravity: Float = 1
    var swirl: Float = 1
    var turbulence: Float = 0
    var count: UInt32 = 0
    var touch = SIMD2<Float>(repeating: 0)
    var secondary = SIMD2<Float>(repeating: 0)
    var touchStrength: Float = 1
    var interacting: UInt32 = 0
    var kind: UInt32 = 0
    var reset: UInt32 = 0
}

struct RenderUniforms {
    var viewport = SIMD2<Float>(repeating: 1)
    var time: Float = 0
    var aspect: Float = 0.5
    var hue: Float = 0
    var bloom: Float = 1
    var pointScale: Float = 2
    var isLight: Float = 0
    var reducedEffects: Float = 0
    var kind: UInt32 = 0
}

final class UniverseRenderer: NSObject, MTKViewDelegate {
    static let maximumParticleCount = 65_536
    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let particleBuffer: MTLBuffer
    private let simulationBuffers: [MTLBuffer]
    private let renderBuffers: [MTLBuffer]
    private let simulationPipeline: MTLComputePipelineState
    private let backgroundPipeline: MTLRenderPipelineState
    private let additivePipeline: MTLRenderPipelineState
    private let standardPipeline: MTLRenderPipelineState
    private let frameSemaphore = DispatchSemaphore(value: 3)
    private var frameIndex = 0
    private var lastTimestamp: CFTimeInterval = 0
    private var elapsed: Float = 0
    private var needsReset = true
    private(set) var parameters = UniverseParameters()
    var isPlaying = true
    var isLight = false
    var reducedEffects = false
    var isInteracting = false
    var touch = SIMD2<Float>(repeating: 0)

    init?(metalView: MTKView) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let simulate = library.makeFunction(name: "simulate"),
              let starVertex = library.makeFunction(name: "starVertex"),
              let starFragment = library.makeFunction(name: "starFragment"),
              let backgroundVertex = library.makeFunction(name: "backgroundVertex"),
              let backgroundFragment = library.makeFunction(name: "backgroundFragment"),
              let particleBuffer = device.makeBuffer(length: MemoryLayout<Particle>.stride * Self.maximumParticleCount, options: .storageModeShared) else { return nil }
        do {
            let simulation = try device.makeComputePipelineState(function: simulate)
            func stars(_ additive: Bool) throws -> MTLRenderPipelineState {
                let descriptor = MTLRenderPipelineDescriptor()
                descriptor.label = additive ? "星光 · 深色" : "星光 · 浅色"
                descriptor.vertexFunction = starVertex
                descriptor.fragmentFunction = starFragment
                let attachment = descriptor.colorAttachments[0]!
                attachment.pixelFormat = metalView.colorPixelFormat
                attachment.isBlendingEnabled = true
                attachment.rgbBlendOperation = .add
                attachment.alphaBlendOperation = .add
                attachment.sourceRGBBlendFactor = .one
                attachment.sourceAlphaBlendFactor = .one
                attachment.destinationRGBBlendFactor = additive ? .one : .oneMinusSourceAlpha
                attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
                return try device.makeRenderPipelineState(descriptor: descriptor)
            }
            let background = MTLRenderPipelineDescriptor()
            background.label = "宇宙背景"
            background.vertexFunction = backgroundVertex
            background.fragmentFunction = backgroundFragment
            background.colorAttachments[0].pixelFormat = metalView.colorPixelFormat
            self.device = device
            self.queue = queue
            self.particleBuffer = particleBuffer
            self.simulationPipeline = simulation
            self.additivePipeline = try stars(true)
            self.standardPipeline = try stars(false)
            self.backgroundPipeline = try device.makeRenderPipelineState(descriptor: background)
            self.simulationBuffers = try (0..<3).map { index in
                guard let buffer = device.makeBuffer(length: MemoryLayout<SimulationUniforms>.stride, options: .storageModeShared) else { throw StarTideError.serviceUnavailable }
                buffer.label = "模拟参数 \(index)"
                return buffer
            }
            self.renderBuffers = try (0..<3).map { index in
                guard let buffer = device.makeBuffer(length: MemoryLayout<RenderUniforms>.stride, options: .storageModeShared) else { throw StarTideError.serviceUnavailable }
                buffer.label = "渲染参数 \(index)"
                return buffer
            }
            super.init()
            metalView.device = device
            metalView.framebufferOnly = false
            metalView.preferredFramesPerSecond = 60
            metalView.isPaused = false
            metalView.enableSetNeedsDisplay = false
            metalView.delegate = self
            configure(UniverseParameters(), reset: true)
        } catch {
            return nil
        }
    }

    func configure(_ parameters: UniverseParameters, reset: Bool = false) {
        let kindChanged = parameters.kind != self.parameters.kind || parameters.particleCount != self.parameters.particleCount
        self.parameters = parameters
        if reset || kindChanged { needsReset = true }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        frameSemaphore.wait()
        defer {
            // The completion handler below balances this wait for every submitted frame.
        }
        guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
              let command = queue.makeCommandBuffer() else {
            frameSemaphore.signal()
            return
        }
        command.addCompletedHandler { [frameSemaphore] _ in frameSemaphore.signal() }
        let now = CACurrentMediaTime()
        let delta = lastTimestamp == 0 ? 1.0 / 60.0 : min(now - lastTimestamp, 0.05)
        lastTimestamp = now
        if isPlaying { elapsed += Float(delta) * Float(parameters.speed) }
        var simulation = SimulationUniforms(
            dt: isPlaying ? Float(delta) * Float(parameters.speed) : 0,
            time: elapsed,
            gravity: Float(parameters.gravity),
            swirl: Float(parameters.swirl),
            turbulence: Float(parameters.turbulence),
            count: UInt32(parameters.particleCount),
            touch: touch,
            touchStrength: Float(parameters.isAttracting ? 1 : -1),
            interacting: UInt32(isInteracting ? 1 : 0),
            kind: UInt32(parameters.kind.index),
            reset: UInt32(needsReset ? 1 : 0)
        )
        let index = frameIndex % 3
        simulationBuffers[index].contents().copyMemory(from: &simulation, byteCount: MemoryLayout<SimulationUniforms>.stride)
        let scale = Float(view.contentScaleFactor)
        var render = RenderUniforms(
            viewport: SIMD2(Float(view.drawableSize.width), Float(view.drawableSize.height)),
            time: elapsed,
            aspect: Float(view.bounds.width / max(view.bounds.height, 1)),
            hue: Float(parameters.hue),
            bloom: reducedEffects ? 0.5 : 1,
            pointScale: max(1.5, scale * 1.25),
            isLight: isLight ? 1 : 0,
            reducedEffects: reducedEffects ? 1 : 0,
            kind: UInt32(parameters.kind.index)
        )
        renderBuffers[index].contents().copyMemory(from: &render, byteCount: MemoryLayout<RenderUniforms>.stride)
        if let encoder = command.makeComputeCommandEncoder() {
            encoder.label = "引力模拟"
            encoder.setComputePipelineState(simulationPipeline)
            encoder.setBuffer(particleBuffer, offset: 0, index: 0)
            encoder.setBuffer(simulationBuffers[index], offset: 0, index: 1)
            let threads = MTLSize(width: parameters.particleCount, height: 1, depth: 1)
            let width = min(256, simulationPipeline.maxTotalThreadsPerThreadgroup)
            encoder.dispatchThreads(threads, threadsPerThreadgroup: MTLSize(width: width, height: 1, depth: 1))
            encoder.endEncoding()
            needsReset = false
        }
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0.003, 0.006, 0.018, 1)
        if let encoder = command.makeRenderCommandEncoder(descriptor: pass) {
            encoder.label = "星潮绘制"
            encoder.setRenderPipelineState(backgroundPipeline)
            encoder.setFragmentBuffer(renderBuffers[index], offset: 0, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.setRenderPipelineState(isLight ? standardPipeline : additivePipeline)
            encoder.setVertexBuffer(particleBuffer, offset: 0, index: 0)
            encoder.setVertexBuffer(renderBuffers[index], offset: 0, index: 1)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: parameters.particleCount)
            encoder.endEncoding()
        }
        command.present(drawable)
        command.commit()
        frameIndex += 1
    }
}

extension SceneKind {
    var index: Int {
        switch self { case .galaxy: 0; case .nebula: 1; case .binary: 2; case .halo: 3 }
    }
}

@MainActor
final class UniverseController: ObservableObject {
    @Published var parameters = UniverseParameters() {
        didSet { renderer?.configure(parameters, reset: oldValue.kind != parameters.kind) }
    }
    @Published var isPlaying = true { didSet { renderer?.isPlaying = isPlaying } }
    @Published var isLight = false { didSet { renderer?.isLight = isLight } }
    @Published var statusMessage: String?
    private(set) var renderer: UniverseRenderer?
    init(view: MTKView? = nil) {
        if let view {
            renderer = UniverseRenderer(metalView: view)
            if renderer == nil { statusMessage = "此设备无法启动 Metal。你仍可浏览与恢复作品；动态创作需要支持 Metal 的设备。" }
        } else {
            renderer = nil
        }
    }
    func attach(_ view: MTKView) -> UniverseRenderer? {
        let renderer = UniverseRenderer(metalView: view)
        self.renderer = renderer
        renderer?.configure(parameters, reset: true)
        renderer?.isPlaying = isPlaying
        renderer?.isLight = isLight
        return renderer
    }
}
