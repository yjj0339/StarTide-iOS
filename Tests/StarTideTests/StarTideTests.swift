import XCTest
import Metal
import MetalKit
import simd
@testable import StarTide

final class StarTideTests: XCTestCase {
    var root: URL!
    var storage: LibraryStorage!
    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("StarTideTests-\(UUID().uuidString)")
        storage = LibraryStorage(root: root)
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }
    func testSceneRoundTripAndIndependentBackup() throws {
        let scene = StarScene(name: "测试星云", parameters: .nebula, createdAt: Date(timeIntervalSince1970: 1_700_000_000), updatedAt: Date(timeIntervalSince1970: 1_700_000_000))
        try storage.save(LibraryPayload(scenes: [scene], settings: AppSettings(theme: .light)))
        XCTAssertEqual(try storage.load()?.scenes, [scene])
        let backup = try storage.backupNow(LibraryPayload(scenes: [scene], settings: AppSettings(theme: .light)))
        try storage.save(LibraryPayload(scenes: [], settings: AppSettings()))
        let recovered = try storage.restore(from: backup.url)
        XCTAssertEqual(recovered.scenes.first?.name, "测试星云")
        XCTAssertEqual(try storage.load()?.settings.theme, .light)
    }
    func testCorruptMainFileIsNeverSilentlyReplaced() throws {
        try storage.save(LibraryPayload(scenes: [StarScene(name: "不可丢失", parameters: .halo)], settings: AppSettings()))
        let before = try Data(contentsOf: storage.activeURL)
        try Data("损坏数据".utf8).write(to: storage.activeURL)
        XCTAssertThrowsError(try storage.load())
        let preserved = try storage.preserveUnreadableActive()
        XCTAssertEqual(try Data(contentsOf: preserved), Data("损坏数据".utf8))
        XCTAssertNotEqual(try Data(contentsOf: storage.activeURL), before)
        XCTAssertThrowsError(try storage.load())
        XCTAssertEqual(storage.backups().count, 0)
    }
    func testRestoreValidBackupPreservesCorruptOriginal() throws {
        let original = StarScene(name: "原始作品", parameters: .binary, createdAt: Date(timeIntervalSince1970: 1_700_000_100), updatedAt: Date(timeIntervalSince1970: 1_700_000_100))
        try storage.save(LibraryPayload(scenes: [original], settings: AppSettings()))
        let backup = try storage.backupNow(LibraryPayload(scenes: [original], settings: AppSettings()))
        try Data("bad-main".utf8).write(to: storage.activeURL)
        let restored = try storage.restore(from: backup.url)
        XCTAssertEqual(restored.scenes, [original])
        let recovery = try FileManager.default.contentsOfDirectory(at: storage.recoveryURL, includingPropertiesForKeys: nil)
        XCTAssertEqual(recovery.count, 1)
        XCTAssertEqual(try Data(contentsOf: recovery[0]), Data("bad-main".utf8))
    }
    func testChecksumRejectsTamperingWithoutOverwritingCurrentLibrary() throws {
        let current = StarScene(name: "当前作品", parameters: .gallery, createdAt: Date(timeIntervalSince1970: 1_700_000_200), updatedAt: Date(timeIntervalSince1970: 1_700_000_200))
        try storage.save(LibraryPayload(scenes: [current], settings: AppSettings()))
        let backup = try storage.backupNow(LibraryPayload(scenes: [current], settings: AppSettings()))
        let data = try Data(contentsOf: backup.url)
        let text = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "当前作品", with: "被篡改作品")
        try Data(text.utf8).write(to: backup.url)
        XCTAssertThrowsError(try storage.restore(from: backup.url))
        XCTAssertEqual(try storage.load()?.scenes, [current])
    }
    func testAllPresetsRemainWithinPerformanceBounds() {
        for kind in SceneKind.allCases {
            var parameters = UniverseParameters.preset(kind)
            parameters.gravity = 999; parameters.particleCount = 999_999; parameters.speed = -1
            parameters.clamp()
            XCTAssertLessThanOrEqual(parameters.gravity, 2.5)
            XCTAssertEqual(parameters.particleCount, 65_536)
            XCTAssertEqual(parameters.speed, 0.1)
        }
    }
    func testMetalComputeInitializesAndAppliesTouchGravity() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let library = try XCTUnwrap(device.makeDefaultLibrary())
        let function = try XCTUnwrap(library.makeFunction(name: "simulate"))
        let pipeline = try device.makeComputePipelineState(function: function)
        let queue = try XCTUnwrap(device.makeCommandQueue())
        let buffer = try XCTUnwrap(device.makeBuffer(length: MemoryLayout<Particle>.stride * 4096, options: .storageModeShared))
        let command = try XCTUnwrap(queue.makeCommandBuffer())
        var uniforms = SimulationUniforms(dt: 1.0 / 60.0, time: 0, gravity: 1.2, swirl: 1.3, turbulence: 0.1, count: 4096, touch: SIMD2<Float>(0.4, 0.2), secondary: .zero, touchStrength: 1, interacting: 0, kind: 0, reset: 1)
        func encode() throws {
            let encoder = try XCTUnwrap(command.makeComputeCommandEncoder())
            encoder.setComputePipelineState(pipeline)
            encoder.setBuffer(buffer, offset: 0, index: 0)
            withUnsafePointer(to: &uniforms) { encoder.setBytes($0, length: MemoryLayout<SimulationUniforms>.stride, index: 1) }
            encoder.dispatchThreads(MTLSize(width: 4096, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 256, height: 1, depth: 1))
            encoder.endEncoding()
        }
        try encode()
        uniforms.reset = 0; uniforms.interacting = 1
        try encode()
        command.commit(); command.waitUntilCompleted()
        XCTAssertEqual(command.status, .completed)
        let particles = buffer.contents().bindMemory(to: Particle.self, capacity: 4096)
        for index in stride(from: 0, to: 4096, by: 97) {
            XCTAssertTrue(particles[index].position.x.isFinite)
            XCTAssertTrue(particles[index].position.y.isFinite)
            XCTAssertGreaterThan(length(particles[index].velocity), 0)
            XCTAssertLessThanOrEqual(abs(particles[index].position.x), 1.31)
        }
    }
    func testParticleAndUniformLayoutMatchMetal() {
        XCTAssertEqual(MemoryLayout<Particle>.stride, 48)
        XCTAssertEqual(MemoryLayout<Particle>.offset(of: \.color), 16)
        XCTAssertEqual(MemoryLayout<Particle>.offset(of: \.size), 32)
        XCTAssertEqual(MemoryLayout<Particle>.offset(of: \.seed), 36)
        XCTAssertEqual(MemoryLayout<SimulationUniforms>.stride, 56)
        XCTAssertEqual(MemoryLayout<SimulationUniforms>.offset(of: \.touch), 24)
        XCTAssertEqual(MemoryLayout<RenderUniforms>.stride, 40)
    }
    @MainActor func testAttachedRendererReceivesControlChanges() throws {
        let view = MTKView(frame: CGRect(x: 0, y: 0, width: 320, height: 640), device: MTLCreateSystemDefaultDevice())
        let controller = UniverseController()
        let renderer = try XCTUnwrap(controller.attach(view))
        controller.parameters = .nebula
        controller.isPlaying = false
        controller.isLight = true
        XCTAssertTrue(controller.renderer === renderer)
        XCTAssertEqual(renderer.parameters, .nebula)
        XCTAssertFalse(renderer.isPlaying)
        XCTAssertTrue(renderer.isLight)
    }
    @MainActor func testStoreDoesNotCommitWhileRecoveryIsRequired() throws {
        try storage.save(LibraryPayload(scenes: [StarScene(name: "旧作品", parameters: .gallery)], settings: AppSettings()))
        let store = SceneLibraryStore(storage: storage)
        XCTAssertEqual(store.state, .ready)
        try? Data("damaged".utf8).write(to: storage.activeURL)
        store.load()
        guard case .recoveryNeeded = store.state else { return XCTFail("应进入恢复状态") }
        store.saveScene(named: "不应覆盖", parameters: .gallery)
        XCTAssertEqual(store.scenes.map(\.name), ["旧作品"])
        XCTAssertEqual(store.message, "请先处理旧数据恢复，不会覆盖旧作品库。")
        XCTAssertEqual(try Data(contentsOf: storage.activeURL), Data("damaged".utf8))
        XCTAssertThrowsError(try storage.load())
    }
}
