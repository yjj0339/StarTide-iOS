import SwiftUI
import UIKit

struct BackupsView: View {
    @ObservedObject var library: SceneLibraryStore
    let recoveryMode: Bool
    let onRestored: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var selected: BackupInfo?
    @State private var exportURL: URL?
    @State private var backups: [BackupInfo] = []
    var body: some View {
        NavigationStack {
            List {
                if recoveryMode {
                    Section {
                        Label("旧数据需要你的处理", systemImage: "exclamationmark.shield").font(.headline).foregroundStyle(.orange)
                        Text("星潮没有替换或删除原始数据。请先保留故障文件，再选择通过校验的备份恢复。没有可用备份时，原始文件仍可导出给后续数据修复使用。").font(.footnote)
                        Button("保留并导出原始数据") { exportURL = library.preserveAndReport() }.accessibilityIdentifier("export-damaged")
                        Button("重新尝试读取") { library.load() }.accessibilityIdentifier("retry-library")
                    } header: { Text("作品库未打开") }
                }
                Section {
                    if backups.isEmpty { Text(recoveryMode ? "尚未找到通过校验的备份。请保留并导出原始数据，之后可用于数据修复。" : "尚未找到通过校验的备份。保存作品后，可在设置中手动备份。").foregroundStyle(.secondary) }
                    ForEach(backups) { backup in
                        HStack(spacing: 12) {
                            Button { selected = backup } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(backup.savedAt, format: .dateTime.year().month().day().hour().minute()).foregroundStyle(.primary)
                                        Text("\(backup.sceneCount) 个作品 · 完整性已校验").font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.counterclockwise.circle").foregroundStyle(.indigo)
                                }
                            }.accessibilityIdentifier("backup-\(backup.id)")
                            Button { exportURL = backup.url } label: { Image(systemName: "square.and.arrow.up").frame(width: 32, height: 32) }
                                .accessibilityLabel("导出这份备份").accessibilityIdentifier("export-\(backup.id)")
                        }
                    }
                } header: { Text("安全备份") } footer: { Text("恢复前会再次校验备份，并把当前原始文件另存到找回目录。不会在未校验时覆盖数据。") }
            }.navigationTitle(recoveryMode ? "找回我的星海" : "安全备份").navigationBarTitleDisplayMode(.inline)
            .toolbar { if !recoveryMode { ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } } } }
            .onAppear { backups = library.storage.backups() }
            .confirmationDialog("恢复这份备份？", isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })) {
                Button("校验并恢复") { if let backup = selected { library.restore(backup); if library.state == .ready { onRestored?() } }; selected = nil }
                Button("取消", role: .cancel) { selected = nil }
            } message: { Text("当前库会先完整保留，不会直接消失。") }
            .sheet(item: $exportURL) { url in ShareSheet(items: [url]) }
        }
    }
}

extension URL: Identifiable { public var id: String { absoluteString } }

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
