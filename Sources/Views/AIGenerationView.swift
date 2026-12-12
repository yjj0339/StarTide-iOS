import SwiftUI

struct AIGenerationView: View {
    @Environment(\.dismiss) private var dismiss
    let onGenerated: (GeneratedUniverse) -> Void
    @State private var prompt = ""
    @State private var useCustom = false
    @AppStorage("custom-endpoint") private var endpoint = ""
    @AppStorage("custom-model") private var model = ""
    @State private var key = ""
    @State private var hasSavedKey = KeychainService.read() != nil
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: "wand.and.sparkles").font(.largeTitle).foregroundStyle(.cyan)
                        Text("把想象，变成星河").font(.title.bold())
                        Text("描述色彩、引力和气氛。AI 只生成场景参数，不会读取你的作品库。").foregroundStyle(.secondary)
                    }
                    Picker("生成方式", selection: $useCustom) { Text("Apple 智能").tag(false); Text("自建接口").tag(true) }.pickerStyle(.segmented)
                    if !useCustom { Label(SceneGenerationService.appleStatus, systemImage: "sparkles").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("你想创造怎样的宇宙？").font(.headline)
                        TextEditor(text: $prompt).frame(minHeight: 130).scrollContentBackground(.hidden).padding(10)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                            .overlay(alignment: .topLeading) { if prompt.isEmpty { Text("例如：玫瑰色星云被蓝色引力轻轻牵引，缓慢而宁静").foregroundStyle(.tertiary).padding(18).allowsHitTesting(false) } }
                            .accessibilityIdentifier("ai-prompt")
                    }
                    if useCustom {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("连接你的兼容接口").font(.headline)
                            TextField("完整 HTTPS 接口地址", text: $endpoint).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL).accessibilityIdentifier("ai-endpoint")
                            TextField("模型名称", text: $model).textInputAutocapitalization(.never).autocorrectionDisabled().accessibilityIdentifier("ai-model")
                            SecureField(hasSavedKey ? "已保存密钥；留空则继续使用" : "API Key（仅存入系统钥匙串）", text: $key).accessibilityIdentifier("ai-key")
                            Text("只发送上方描述和造景规则；密钥不会写入作品、日志或备份。").font(.caption).foregroundStyle(.secondary)
                            if hasSavedKey { Button("移除已保存的密钥", role: .destructive) { KeychainService.remove(); hasSavedKey = false; key = "" } }
                        }.padding(18).starGlass(cornerRadius: 22)
                    }
                    if let error { Label(error, systemImage: "exclamationmark.circle").foregroundStyle(.red).font(.footnote).fixedSize(horizontal: false, vertical: true) }
                    Button(action: generate) {
                        HStack { if busy { ProgressView().tint(.white) } else { Image(systemName: "sparkles") }; Text(busy ? "正在塑造星河…" : "生成星河").bold() }.frame(maxWidth: .infinity).padding(.vertical, 15)
                    }.buttonStyle(.borderedProminent).tint(.indigo).disabled(busy || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("ai-generate")
                }.padding(24)
            }.background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("AI 造景").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
        }
    }
    private func generate() {
        busy = true; error = nil
        if useCustom, !key.isEmpty {
            do { try KeychainService.save(key); hasSavedKey = true } catch { self.error = error.localizedDescription; busy = false; return }
        }
        let savedKey = key.isEmpty ? (KeychainService.read() ?? "") : key
        Task {
            do {
                let generated = try await SceneGenerationService.generate(prompt: prompt, useCustom: useCustom, endpoint: endpoint, model: model, apiKey: savedKey)
                await MainActor.run { onGenerated(generated); dismiss() }
            } catch { await MainActor.run { self.error = error.localizedDescription; busy = false } }
        }
    }
}
