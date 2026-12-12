import SwiftUI

struct CreationView: View {
    @ObservedObject var universe: UniverseController
    @ObservedObject var library: SceneLibraryStore
    @Binding var sceneName: String
    @Binding var showPhysics: Bool
    @Binding var showAI: Bool
    @Binding var showSave: Bool
    var body: some View {
        ZStack {
            UniverseView(controller: universe).ignoresSafeArea()
            LinearGradient(colors: [.clear, .clear, Color(uiColor: .systemBackground).opacity(0.15), Color(uiColor: .systemBackground).opacity(0.65)], startPoint: .center, endPoint: .bottom).ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("星潮").font(.system(size: 46, weight: .bold, design: .rounded)).tracking(3)
                        Text("触摸引力，塑造宇宙").font(.subheadline).foregroundStyle(.secondary).tracking(1)
                    }
                    Spacer()
                    Button { showPhysics = true } label: { Image(systemName: "slider.horizontal.3").font(.system(size: 19, weight: .semibold)).frame(width: 44, height: 44) }
                        .starGlass(cornerRadius: 22).accessibilityLabel("调节引力与时间").accessibilityIdentifier("physics-button")
                }
                Spacer()
                if library.settings.showsHints {
                    Label("按住星河，牵引光尘", systemImage: "hand.draw").font(.footnote).padding(.horizontal, 15).padding(.vertical, 9).starGlass(cornerRadius: 20).padding(.bottom, 16).allowsHitTesting(false)
                }
                controlPanel.padding(.bottom, 94)
            }.padding(.horizontal, 20)
        }
    }
    private var controlPanel: some View {
        VStack(spacing: 15) {
            HStack(spacing: 0) {
                ForEach(SceneKind.allCases) { kind in
                    Button {
                        universe.parameters = .preset(kind); sceneName = kind.title
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } label: {
                        VStack(spacing: 7) { Image(systemName: kind.symbol).font(.system(size: 18)); Text(kind.title).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8) }
                            .frame(maxWidth: .infinity).padding(.vertical, 9)
                            .background(universe.parameters.kind == kind ? Color.cyan.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(universe.parameters.kind == kind ? Color.cyan : Color.primary)
                    }.buttonStyle(.plain).accessibilityIdentifier("preset-\(kind.rawValue)")
                }
            }
            Divider().opacity(0.3)
            HStack(spacing: 16) {
                Button { universe.isPlaying.toggle() } label: { Image(systemName: universe.isPlaying ? "pause.fill" : "play.fill").font(.title3).frame(width: 44, height: 44) }
                    .starGlass(cornerRadius: 22).accessibilityLabel(universe.isPlaying ? "暂停星河" : "播放星河").accessibilityIdentifier("play-pause")
                VStack(spacing: 3) {
                    HStack { Text("引力强度").font(.caption).foregroundStyle(.secondary); Spacer(); Text("\(Int(universe.parameters.gravity / 2.5 * 100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
                    Slider(value: $universe.parameters.gravity, in: 0.15...2.5).tint(.cyan).accessibilityIdentifier("gravity-slider")
                }
                Button { showAI = true } label: { Image(systemName: "wand.and.sparkles").font(.title3).frame(width: 44, height: 44) }
                    .starGlass(cornerRadius: 22).accessibilityLabel("AI 造景").accessibilityIdentifier("ai-button")
                Button { showSave = true } label: { Image(systemName: "plus").font(.title3.weight(.semibold)).frame(width: 38, height: 44) }
                    .accessibilityLabel("保存作品").accessibilityIdentifier("save-button")
            }
        }.padding(16).starGlass(cornerRadius: 30)
    }
}

struct PhysicsView: View {
    @ObservedObject var universe: UniverseController
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("引力与运动") {
                    LabeledSlider(title: "引力", value: $universe.parameters.gravity, range: 0.15...2.5)
                    LabeledSlider(title: "旋涡", value: $universe.parameters.swirl, range: 0...2.5)
                    LabeledSlider(title: "星尘扰动", value: $universe.parameters.turbulence, range: 0...1)
                    LabeledSlider(title: "时间流速", value: $universe.parameters.speed, range: 0.1...2)
                    Picker("触摸行为", selection: $universe.parameters.isAttracting) { Text("吸引星尘").tag(true); Text("排斥星尘").tag(false) }
                }
                Section("光与色彩") {
                    LabeledSlider(title: "色谱偏移", value: $universe.parameters.hue, range: 0...1)
                    Picker("星尘数量", selection: $universe.parameters.particleCount) { Text("16,384 · 轻盈").tag(16_384); Text("32,768 · 平衡").tag(32_768); Text("48,000 · 丰盈").tag(48_000); Text("65,536 · 极致").tag(65_536) }
                    Text("数量变化会重新播种星河；真机性能取决于设备与散热。模拟器帧率不代表真机表现。").font(.footnote).foregroundStyle(.secondary)
                }
                Section {
                    Button("播放 / 暂停") { universe.isPlaying.toggle() }
                    Button("恢复当前预设", role: .destructive) { universe.parameters = .preset(universe.parameters.kind) }
                } footer: { Text("所有计算都在本机进行。没有网络也能创造、触摸与保存。") }
            }.navigationTitle("引力与时间").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() }.accessibilityIdentifier("physics-done") } }
        }
    }
}

struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var body: some View {
        VStack(alignment: .leading) { HStack { Text(title); Spacer(); Text(value, format: .number.precision(.fractionLength(2))).monospacedDigit().foregroundStyle(.secondary) }; Slider(value: $value, in: range) }
    }
}

struct SaveSceneView: View {
    @Binding var name: String
    let save: () -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing: 26) {
                Image(systemName: "sparkles.rectangle.stack").font(.system(size: 54)).foregroundStyle(.cyan).padding(.top, 28)
                Text("为这片星河留下名字").font(.title2.bold())
                TextField("作品名称", text: $name).textFieldStyle(.roundedBorder).padding(.horizontal).accessibilityIdentifier("scene-name")
                Text("作品和参数只保存在本机。每次首次修改前都会自动创建安全备份。").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 30)
                Button { save(); dismiss() } label: { Text("保存到我的星海").bold().frame(maxWidth: .infinity).padding() }.buttonStyle(.borderedProminent).tint(.indigo).padding(.horizontal).accessibilityIdentifier("confirm-save")
                Spacer()
            }.navigationTitle("保存作品").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
        }.presentationDetents([.medium])
    }
}
