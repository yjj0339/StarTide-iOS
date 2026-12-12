import Foundation
import SwiftUI

enum SceneKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case galaxy, nebula, binary, halo
    var id: String { rawValue }
    var title: String {
        switch self {
        case .galaxy: "银河之心"
        case .nebula: "星云"
        case .binary: "双星"
        case .halo: "光环"
        }
    }
    var symbol: String {
        switch self {
        case .galaxy: "sparkles"
        case .nebula: "cloud.fill"
        case .binary: "circle.circle.fill"
        case .halo: "circle.hexagongrid.fill"
        }
    }
}

struct UniverseParameters: Codable, Equatable, Sendable {
    var kind: SceneKind = .galaxy
    var gravity: Double = 1.15
    var swirl: Double = 1.3
    var turbulence: Double = 0.16
    var speed: Double = 0.75
    var hue: Double = 0.08
    var particleCount: Int = 48_000
    var isAttracting: Bool = true

    static let gallery = UniverseParameters()
    static let nebula = UniverseParameters(kind: .nebula, gravity: 0.55, swirl: 0.55, turbulence: 0.75, speed: 0.45, hue: 0.58, particleCount: 56_000)
    static let binary = UniverseParameters(kind: .binary, gravity: 1.65, swirl: 1.55, turbulence: 0.12, speed: 0.95, hue: 0.12, particleCount: 52_000)
    static let halo = UniverseParameters(kind: .halo, gravity: 1.25, swirl: 1.75, turbulence: 0.08, speed: 0.6, hue: 0.36, particleCount: 48_000)
    static func preset(_ kind: SceneKind) -> UniverseParameters {
        switch kind {
        case .galaxy: .gallery
        case .nebula: .nebula
        case .binary: .binary
        case .halo: .halo
        }
    }
    mutating func clamp() {
        gravity = min(2.5, max(0.15, gravity))
        swirl = min(2.5, max(0, swirl))
        turbulence = min(1, max(0, turbulence))
        speed = min(2, max(0.1, speed))
        hue = min(1, max(0, hue))
        particleCount = min(65_536, max(8_192, particleCount))
    }
}

struct StarScene: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var name: String
    var parameters: UniverseParameters
    let createdAt: Date
    var updatedAt: Date
    init(id: UUID = UUID(), name: String, parameters: UniverseParameters, createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.parameters = parameters
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

enum AppTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { self == .system ? "跟随系统" : self == .light ? "浅色" : "深色" }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct AppSettings: Codable, Equatable, Sendable {
    var theme: AppTheme = .system
    var showsHints: Bool = true
    var reducesEffects: Bool = false
}

enum LibraryState: Equatable {
    case loading, ready, recoveryNeeded(String)
}

enum StarTideError: LocalizedError, Equatable {
    case missingBackup, corruptBackup, storageUnavailable(String), invalidResponse, serviceUnavailable, invalidConfiguration(String)
    var errorDescription: String? {
        switch self {
        case .missingBackup: "没有找到可用的安全备份。"
        case .corruptBackup: "备份无法通过完整性检查，旧数据没有被修改。"
        case .storageUnavailable(let message): "作品库暂时不可用：\(message)"
        case .invalidResponse: "返回内容不符合星潮场景格式，请调整后重试。"
        case .serviceUnavailable: "当前设备或服务暂不可用，你仍可以手动造景。"
        case .invalidConfiguration(let message): message
        }
    }
}
