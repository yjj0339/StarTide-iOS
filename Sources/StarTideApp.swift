import SwiftUI

struct RecoveryPresentation: Identifiable {
    let id = UUID()
    let reason: String
}

@MainActor
struct ContentView: View {
    @ObservedObject var library: SceneLibraryStore
    @StateObject private var universe = UniverseController()
    @State private var tab = 0
    @State private var sceneName = SceneKind.galaxy.title
    @State private var showPhysics = false
    @State private var showAI = false
    @State private var showSave = false
    @State private var recovery: RecoveryPresentation?
    var body: some View {
        ZStack(alignment: .bottom) {
            switch tab {
            case 0: CreationView(universe: universe, library: library, sceneName: $sceneName, showPhysics: $showPhysics, showAI: $showAI, showSave: $showSave)
            case 1: GalleryView(library: library) { scene in universe.parameters = scene.parameters; sceneName = scene.name; tab = 0 }
            default: SettingsView(library: library, universe: universe, openAI: { showAI = true })
            }
            HStack(spacing: 0) {
                tabButton("创作", symbol: "sparkles", index: 0)
                tabButton("作品", symbol: "square.stack", index: 1)
                tabButton("设置", symbol: "gearshape", index: 2)
            }.padding(.horizontal, 26).padding(.vertical, 11).starGlass(cornerRadius: 30).padding(.horizontal, 24).padding(.bottom, 6)
        }
        .preferredColorScheme(library.settings.theme.colorScheme)
        .onAppear { universe.renderer?.reducedEffects = library.settings.reducesEffects; checkRecovery() }
        .onChange(of: library.state) { _, newState in
            if case .recoveryNeeded(let reason) = newState { recovery = RecoveryPresentation(reason: reason) }
            else if newState == .ready { recovery = nil }
        }
        .fullScreenCover(item: $recovery) { item in BackupsView(library: library, recoveryMode: true, onRestored: { recovery = nil }) }
        .sheet(isPresented: $showPhysics) { PhysicsView(universe: universe) }
        .sheet(isPresented: $showAI) { AIGenerationView { generated in universe.parameters = generated.parameters; sceneName = generated.name; tab = 0 } }
        .sheet(isPresented: $showSave) { SaveSceneView(name: $sceneName) { library.saveScene(named: sceneName, parameters: universe.parameters) } }
        .alert("星潮", isPresented: Binding(get: { library.message != nil }, set: { if !$0 { library.message = nil } })) { Button("好", role: .cancel) { library.message = nil } } message: { Text(library.message ?? "") }
    }
    private func tabButton(_ title: String, symbol: String, index: Int) -> some View {
        Button { tab = index } label: {
            VStack(spacing: 5) { Image(systemName: symbol).font(.system(size: 20, weight: .medium)); Text(title).font(.caption.weight(.medium)) }
                .frame(maxWidth: .infinity).foregroundStyle(tab == index ? Color.cyan : Color.secondary)
        }.accessibilityIdentifier("tab-\(index)")
    }
    private func checkRecovery() {
        if case .recoveryNeeded(let reason) = library.state { recovery = RecoveryPresentation(reason: reason) }
    }
}

enum AppBootstrap {
    static func storage() -> LibraryStorage {
        let environment = ProcessInfo.processInfo.environment
        guard environment["STARTIDE_UI_TEST"] == "1" else { return .production() }
        let isRecovery = environment["STARTIDE_RECOVERY_TEST"] == "1"
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(isRecovery ? "StarTideRecoveryFixture" : "StarTideUIFixture", isDirectory: true)
        try? FileManager.default.removeItem(at: root)
        let storage = LibraryStorage(root: root)
        if isRecovery {
            let payload = LibraryPayload(scenes: [StarScene(name: "待找回的星河", parameters: .gallery)], settings: AppSettings())
            try? storage.save(payload)
            _ = try? storage.backupNow(payload)
            try? Data("刻意损坏的独立测试数据".utf8).write(to: storage.activeURL, options: .atomic)
        }
        return storage
    }
}

@main
struct StarTideApp: App {
    @StateObject private var library: SceneLibraryStore
    init() { _library = StateObject(wrappedValue: SceneLibraryStore(storage: AppBootstrap.storage())) }
    var body: some Scene { WindowGroup { ContentView(library: library) } }
}
