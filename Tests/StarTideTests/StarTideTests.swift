import XCTest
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
        let scene = StarScene(name: "测试星云", parameters: .nebula)
        try storage.save(LibraryPayload(scenes: [scene], settings: AppSettings(theme: .light)))
        XCTAssertEqual(try storage.load()?.scenes, [scene])
        let backup = try storage.backupNow(LibraryPayload(scenes: [scene], settings: AppSettings()))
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
        let original = StarScene(name: "原始作品", parameters: .binary)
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
        let current = StarScene(name: "当前作品", parameters: .gallery)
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
    func testParticleAndUniformLayoutMatchMetal() {
        XCTAssertEqual(MemoryLayout<Particle>.stride, 40)
        XCTAssertEqual(MemoryLayout<Particle>.offset(of: \.color), 16)
        XCTAssertEqual(MemoryLayout<SimulationUniforms>.stride, 56)
        XCTAssertEqual(MemoryLayout<SimulationUniforms>.offset(of: \.touch), 24)
        XCTAssertEqual(MemoryLayout<RenderUniforms>.stride, 40)
    }
    @MainActor func testStoreDoesNotCommitWhileRecoveryIsRequired() {
        let store = SceneLibraryStore(storage: storage)
        XCTAssertEqual(store.state, .ready)
        try? Data("damaged".utf8).write(to: storage.activeURL)
        store.load()
        guard case .recoveryNeeded = store.state else { return XCTFail("应进入恢复状态") }
        store.saveScene(named: "不应覆盖", parameters: .gallery)
        XCTAssertTrue(store.scenes.isEmpty)
        XCTAssertThrowsError(try storage.load())
    }
}
