import SwiftUI

struct SettingsView: View {
    @ObservedObject var library: SceneLibraryStore
    @ObservedObject var universe: UniverseController
    let openAI: () -> Void
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("外观", selection: Binding(get: { library.settings.theme }, set: { library.updateSettings(AppSettings(theme: $0, showsHints: library.settings.showsHints, reducesEffects: library.settings.reducesEffects)) })) {
                        ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
                    }.accessibilityIdentifier("theme-picker")
                    Toggle("显示触摸提示", isOn: Binding(get: { library.settings.showsHints }, set: { library.updateSettings(AppSettings(theme: library.settings.theme, showsHints: $0, reducesEffects: library.settings.reducesEffects)) }))
                    Toggle("减弱闪烁与光晕", isOn: Binding(get: { library.settings.reducesEffects }, set: { library.updateSettings(AppSettings(theme: library.settings.theme, showsHints: library.settings.showsHints, reducesEffects: $0)); universe.renderer?.reducedEffects = $0 }))
                } header: { Text("视觉与交互") } footer: { Text("浅色模式使用冰蓝背景与高对比文字；支持 Liquid Glass 的系统自动启用原生玻璃，旧系统使用清晰的分层材质。") }
                Section("AI 造景") {
                    Button { openAI() } label: { Label("用中文描述一片星河", systemImage: "wand.and.sparkles") }.accessibilityIdentifier("settings-ai")
                    Label(SceneGenerationService.appleStatus, systemImage: "info.circle").font(.footnote).foregroundStyle(.secondary)
                    Text("自建接口的密钥仅存入系统钥匙串，不包含在作品库或备份中。").font(.footnote).foregroundStyle(.secondary)
                }
                Section("数据与安全") {
                    Button { library.createBackup() } label: { Label("立即创建安全备份", systemImage: "externaldrive.badge.checkmark") }.accessibilityIdentifier("backup-now")
                    NavigationLink { BackupsView(library: library, recoveryMode: false, onRestored: nil) } label: { Label("安全备份与旧数据找回", systemImage: "arrow.clockwise.icloud") }.accessibilityIdentifier("manage-backups")
                    Text("每次启动后的首次修改前自动备份。写入后重新读取并校验；主库损坏时会保留原始文件，不会用空库替换。").font(.footnote).foregroundStyle(.secondary)
                }
                Section("关于星潮") {
                    LabeledContent("渲染", value: "Metal · GPU 实时模拟")
                    LabeledContent("版本", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                    Text("为触摸与想象而造。无广告，不收集个人笔记，不上传作品。AI 请求只包含你主动填写的造景描述。").font(.footnote).foregroundStyle(.secondary)
                }
            }.navigationTitle("设置").safeAreaInset(edge: .bottom) { Color.clear.frame(height: 85) }
        }
    }
}
