import Foundation
import CryptoKit

struct LibraryPayload: Codable, Equatable {
    var scenes: [StarScene]
    var settings: AppSettings
}

struct LibraryArchive: Codable, Equatable {
    static let currentVersion = 1
    var version: Int
    var savedAt: Date
    var payload: LibraryPayload
    var checksum: String
}

struct BackupInfo: Identifiable, Equatable {
    let id: String
    let url: URL
    let savedAt: Date
    let sceneCount: Int
}

final class LibraryStorage {
    let root: URL
    var activeURL: URL { root.appendingPathComponent("library.json") }
    var backupsURL: URL { root.appendingPathComponent("Backups", isDirectory: true) }
    var recoveryURL: URL { root.appendingPathComponent("Recovery", isDirectory: true) }
    private let manager: FileManager
    private var backedUpThisLaunch = false

    init(root: URL, manager: FileManager = .default) {
        self.root = root
        self.manager = manager
    }

    static func production() -> LibraryStorage {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return LibraryStorage(root: base.appendingPathComponent("StarTide", isDirectory: true))
    }

    private func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
    private func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
    private func encodedArchive(_ payload: LibraryPayload, date: Date = Date()) throws -> Data {
        var archive = LibraryArchive(version: LibraryArchive.currentVersion, savedAt: date, payload: payload, checksum: "")
        let canonical = try encoder().encode(payload)
        archive.checksum = SHA256.hash(data: canonical).map { String(format: "%02x", $0) }.joined()
        return try encoder().encode(archive)
    }
    @discardableResult
    func validate(_ url: URL) throws -> LibraryArchive {
        let data = try Data(contentsOf: url)
        let archive = try decoder().decode(LibraryArchive.self, from: data)
        guard archive.version == LibraryArchive.currentVersion else { throw StarTideError.corruptBackup }
        let canonical = try encoder().encode(archive.payload)
        let checksum = SHA256.hash(data: canonical).map { String(format: "%02x", $0) }.joined()
        guard checksum == archive.checksum else { throw StarTideError.corruptBackup }
        return archive
    }
    func load() throws -> LibraryPayload? {
        guard manager.fileExists(atPath: activeURL.path) else { return nil }
        return try validate(activeURL).payload
    }
    func save(_ payload: LibraryPayload) throws {
        if !backedUpThisLaunch, manager.fileExists(atPath: activeURL.path) {
            try backupActive(reason: "升级与修改前")
        }
        try writeVerified(payload, to: activeURL)
        backedUpThisLaunch = true
        try pruneBackups()
    }
    private func writeVerified(_ payload: LibraryPayload, to url: URL) throws {
        try prepareDirectories()
        let data = try encodedArchive(payload)
        let pending = url.deletingPathExtension().appendingPathExtension("pending")
        try data.write(to: pending, options: .atomic)
        _ = try validate(pending)
        try data.write(to: url, options: .atomic)
        let readBack = try validate(url)
        let expectedPayload = try encoder().encode(payload)
        let verifiedPayload = try encoder().encode(readBack.payload)
        guard verifiedPayload == expectedPayload else { throw StarTideError.storageUnavailable("写入后的数据与原作不一致") }
        try? manager.setAttributes([.protectionKey: FileProtectionType.completeUnlessOpen], ofItemAtPath: url.path)
        try? manager.removeItem(at: pending)
    }
    private func prepareDirectories() throws {
        for directory in [root, backupsURL, recoveryURL] {
            try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }
    func backupNow(_ payload: LibraryPayload) throws -> BackupInfo {
        let date = Date()
        let url = backupsURL.appendingPathComponent(filename(prefix: "手动备份", date: date))
        try writeVerified(payload, to: url)
        return BackupInfo(id: url.lastPathComponent, url: url, savedAt: date, sceneCount: payload.scenes.count)
    }
    private func backupActive(reason: String) throws {
        let archive = try validate(activeURL)
        let url = backupsURL.appendingPathComponent(filename(prefix: reason, date: Date()))
        try writeVerified(archive.payload, to: url)
    }
    func preserveUnreadableActive() throws -> URL {
        try prepareDirectories()
        let target = recoveryURL.appendingPathComponent("原始数据-\(UUID().uuidString).json")
        if manager.fileExists(atPath: activeURL.path) {
            try manager.copyItem(at: activeURL, to: target)
            try? manager.setAttributes([.protectionKey: FileProtectionType.completeUnlessOpen], ofItemAtPath: target.path)
        }
        return target
    }
    func restore(from backup: URL) throws -> LibraryPayload {
        let archive = try validate(backup)
        if manager.fileExists(atPath: activeURL.path) { _ = try preserveUnreadableActive() }
        try writeVerified(archive.payload, to: activeURL)
        backedUpThisLaunch = true
        return archive.payload
    }
    func backups() -> [BackupInfo] {
        guard let urls = try? manager.contentsOfDirectory(at: backupsURL, includingPropertiesForKeys: nil) else { return [] }
        return urls.filter { $0.pathExtension == "json" }.compactMap { url in
            guard let archive = try? validate(url) else { return nil }
            return BackupInfo(id: url.lastPathComponent, url: url, savedAt: archive.savedAt, sceneCount: archive.payload.scenes.count)
        }.sorted { $0.savedAt > $1.savedAt }
    }
    private func filename(prefix: String, date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return "\(prefix)-\(formatter.string(from: date))-\(UUID().uuidString.prefix(6)).json"
    }
    private func pruneBackups() throws {
        let old = backups().dropFirst(12)
        for item in old { try manager.removeItem(at: item.url) }
    }
}
