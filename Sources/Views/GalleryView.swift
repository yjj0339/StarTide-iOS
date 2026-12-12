import SwiftUI

struct GalleryView: View {
    @ObservedObject var library: SceneLibraryStore
    let open: (StarScene) -> Void
    @State private var selected: StarScene?
    var body: some View {
        NavigationStack {
            Group {
                if library.scenes.isEmpty {
                    VStack(spacing: 20) {
                        ZStack { Circle().stroke(.cyan.opacity(0.25), lineWidth: 1).frame(width: 140); Circle().stroke(.indigo.opacity(0.2), lineWidth: 1).frame(width: 100).rotationEffect(.degrees(50)); Image(systemName: "sparkles").font(.system(size: 40)).foregroundStyle(.cyan) }
                        Text("把第一片星光留在这里").font(.title2.bold())
                        Text("创造一片星河，再点按保存。\n作品仅保存在这台设备。").foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.padding()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 18) {
                            ForEach(library.scenes) { scene in
                                Button { open(scene) } label: {
                                    ZStack(alignment: .bottomLeading) {
                                        MiniGalaxy(kind: scene.parameters.kind, hue: scene.parameters.hue).frame(height: 210).background(Color(red: 0.008, green: 0.014, blue: 0.04))
                                        LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .center, endPoint: .bottom)
                                        HStack {
                                            VStack(alignment: .leading, spacing: 5) { Text(scene.name).font(.title2.bold()); Text("\(scene.parameters.kind.title) · \(scene.parameters.particleCount.formatted()) 星尘").font(.caption).opacity(0.75) }
                                            Spacer(); Image(systemName: "arrow.up.right.circle.fill").font(.title2)
                                        }.foregroundStyle(.white).padding(20)
                                    }.clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 26).stroke(.white.opacity(0.12)))
                                }.buttonStyle(.plain).contextMenu { Button(role: .destructive) { selected = scene } label: { Label("移除作品", systemImage: "trash") } }
                                .accessibilityIdentifier("scene-card-\(scene.id.uuidString)")
                            }
                        }.padding(20).padding(.bottom, 105)
                    }
                }
            }.background(Color(uiColor: .systemGroupedBackground)).navigationTitle("我的星海")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Text("\(library.scenes.count) 个作品").font(.caption).foregroundStyle(.secondary) } }
            .confirmationDialog("移除「\(selected?.name ?? "")」？", isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } }), titleVisibility: .visible) {
                Button("移除作品", role: .destructive) {
                    if let scene = selected, let index = library.scenes.firstIndex(of: scene) { library.delete(at: IndexSet([index])) }
                    selected = nil
                }
                Button("取消", role: .cancel) { selected = nil }
            } message: { Text("作品会从当前库移除；之前的安全备份不会被删除。") }
        }
    }
}
