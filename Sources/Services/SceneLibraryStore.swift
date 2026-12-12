import Foundation
import SwiftUI

@MainActor
final class SceneLibraryStore: ObservableObject {
    @Published private(set) var scenes: [StarScene] = []
    @Published private(set) var settings = AppSettings()
    @Published private(set) var state: LibraryState = .loading
    @Published var message: String?
    let storage: LibraryStorage

    init(storage: LibraryStorage = .production()) {
        self.storage = storage
        load()
    }
    func load() {
        state = .loading
        do {
            if let payload = try storage.load() {
                scenes = payload.scenes
                settings = payload.settings
            } else {
                scenes = []
                settings = AppSettings()
                if ProcessInfo.processInfo.environment["STARTIDE_UI_TEST"] == "1" {
                    scenes = [StarScene(name: "极光之舞", parameters: .nebula), StarScene(name: "月蚀回响", parameters: .halo)]
                    try storage.save(LibraryPayload(scenes: scenes, settings: settings))
                }
            }
            state = .ready
        } catch {
            state = .recoveryNeeded(error.localizedDescription)
        }
    }
    func saveScene(named rawName: String, parameters: UniverseParameters) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let scene = StarScene(name: name.isEmpty ? parameters.kind.title : name, parameters: parameters)
        commit(scenes: [scene] + scenes, settings: settings, success: "已保存「\(scene.name)」")
    }
    func delete(at offsets: IndexSet) {
        var updated = scenes
        for index in offsets.sorted(by: >) { guard updated.indices.contains(index) else { continue }; updated.remove(at: index) }
        commit(scenes: updated, settings: settings, success: "作品已移除，自动备份仍可恢复")
    }
    func updateSettings(_ settings: AppSettings) {
        commit(scenes: scenes, settings: settings, success: nil)
    }
    func createBackup() {
        do {
            let backup = try storage.backupNow(LibraryPayload(scenes: scenes, settings: settings))
            message = "已备份 \(backup.sceneCount) 个作品，并通过完整性校验。"
        } catch { message = error.localizedDescription }
    }
    func restore(_ backup: BackupInfo) {
        do {
            let payload = try storage.restore(from: backup.url)
            scenes = payload.scenes
            settings = payload.settings
            state = .ready
            message = "恢复完成，已核对 \(payload.scenes.count) 个作品。原数据另行保留。"
        } catch {
            state = .recoveryNeeded(error.localizedDescription)
        }
    }
    func preserveAndReport() -> URL? {
        do {
            let url = try storage.preserveUnreadableActive()
            message = "原始数据已完整保留，可用于找回。"
            return url
        } catch { message = error.localizedDescription; return nil }
    }
    private func commit(scenes: [StarScene], settings: AppSettings, success: String?) {
        guard state == .ready else { message = "请先处理旧数据恢复，不会覆盖旧作品库。"; return }
        let oldScenes = self.scenes
        let oldSettings = self.settings
        self.scenes = scenes
        self.settings = settings
        do {
            try storage.save(LibraryPayload(scenes: scenes, settings: settings))
            if let success { message = success }
        } catch {
            self.scenes = oldScenes
            self.settings = oldSettings
            state = .recoveryNeeded(error.localizedDescription)
        }
    }
}
