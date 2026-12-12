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
            .environment(\.locale, Locale(identifier: "zh_CN"))
            .toolbar { if !recoveryMode { ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } } } }
            .onAppear { backups = library.storage.backups() }
            .sheet(item: $selected) { backup in
                RestoreConfirmationView(backup: backup, cancel: { selected = nil }, restore: {
                    library.restore(backup)
                    selected = nil
                    if library.state == .ready { onRestored?() }
                })
            }
            .sheet(item: $exportURL) { url in ShareSheet(items: [url]) }
        }
    }
}

private struct RestoreConfirmationView: View {
    let backup: BackupInfo
    let cancel: () -> Void
    let restore: () -> Void
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 24) {
                Image(systemName: "checkmark.shield.fill").font(.system(size: 54)).foregroundStyle(.indigo).padding(.top, 22)
                VStack(alignment: .leading, spacing: 10) {
                    Text("恢复这片星海").font(.largeTitle.bold())
                    Text("将重新校验 \(backup.sceneCount) 个作品及完整性摘要，校验通过后才会恢复。").foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 9) {
                    Label("原始文件另行保留", systemImage: "externaldrive.fill")
                    Text("当前作品库会先复制到找回目录，不会因恢复而直接消失。未通过校验时，不会覆盖现有文件。").font(.footnote).foregroundStyle(.secondary)
                }.padding(18).starGlass(cornerRadius: 22)
                Spacer()
                VStack(spacing: 12) {
                    Button(action: restore) { Label("校验并恢复", systemImage: "checkmark.shield").frame(maxWidth: .infinity).padding(.vertical, 6) }
                        .buttonStyle(.borderedProminent).controlSize(.large).tint(.indigo).accessibilityIdentifier("confirm-restore")
                    Button("取消", role: .cancel, action: cancel).frame(maxWidth: .infinity).accessibilityIdentifier("cancel-restore")
                }
            }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("确认恢复").navigationBarTitleDisplayMode(.inline)
            .environment(\.locale, Locale(identifier: "zh_CN"))
        }.presentationDetents([.medium, .large])
    }
}

extension URL: Identifiable { public var id: String { absoluteString } }

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.view.accessibilityIdentifier = "share-sheet"
        controller.view.accessibilityLabel = "系统分享"
        return controller
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
