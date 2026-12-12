import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

struct GeneratedUniverse { var name: String; var parameters: UniverseParameters }

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
struct AppleUniverseDraft {
    @Guide(description: "A short poetic Chinese scene name, at most 12 Chinese characters")
    var name: String
    @Guide(description: "Exactly one of: galaxy, nebula, binary, halo")
    var kind: String
    var gravity: Double
    var swirl: Double
    var turbulence: Double
    var speed: Double
    var hue: Double
    var particleCount: Int
}
#endif

private struct UniverseDTO: Decodable {
    var name: String; var kind: String; var gravity: Double; var swirl: Double
    var turbulence: Double; var speed: Double; var hue: Double; var particleCount: Int
    enum CodingKeys: String, CodingKey { case name, kind, gravity, swirl, turbulence, speed, hue; case particleCount = "particle_count" }
    func generated() -> GeneratedUniverse {
        var parameters = UniverseParameters.preset(SceneKind(rawValue: kind.lowercased()) ?? .galaxy)
        parameters.gravity = gravity; parameters.swirl = swirl; parameters.turbulence = turbulence
        parameters.speed = speed; parameters.hue = hue; parameters.particleCount = particleCount
        parameters.clamp()
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return GeneratedUniverse(name: trimmed.isEmpty ? parameters.kind.title : String(trimmed.prefix(24)), parameters: parameters)
    }
}

enum SceneGenerationService {
    static let rules = """
    你是星潮的视觉导演。根据用户中文描述返回一个 JSON 对象，不要 Markdown。
    字段严格为：name（中文短名）、kind（只能是 galaxy、nebula、binary、halo）、gravity（0.15 到 2.5）、swirl（0 到 2.5）、turbulence（0 到 1）、speed（0.1 到 2）、hue（0 到 1）、particle_count（整数 8192 到 65536）。数值必须是数字，不要解释。
    """
    static var appleStatus: String {
        guard #available(iOS 26.0, *) else { return "需要 iOS 26 或更新版本；你也可以使用自建接口。" }
        #if canImport(FoundationModels)
        switch SystemLanguageModel.default.availability {
        case .available: return "此设备支持 Apple 智能，场景参数在本机生成。"
        case .unavailable(.deviceNotEligible): return "这台设备不符合 Apple 智能的硬件要求。"
        case .unavailable(.appleIntelligenceNotEnabled): return "请在系统设置中启用 Apple 智能，或选择自建接口。"
        case .unavailable(.modelNotReady): return "系统模型尚未准备好，请稍后再试。"
        case .unavailable: return "Apple 智能当前不可用，请检查系统语言和地区，或使用自建接口。"
        }
        #else
        return "此系统没有 Apple 智能框架，可使用自建接口。"
        #endif
    }
    static func generate(prompt: String, useCustom: Bool, endpoint: String, model: String, apiKey: String) async throws -> GeneratedUniverse {
        guard !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw StarTideError.invalidConfiguration("先描述你想看见的星河。") }
        if useCustom { return try await custom(prompt: prompt, endpoint: endpoint, model: model, apiKey: apiKey) }
        guard #available(iOS 26.0, *) else { throw StarTideError.serviceUnavailable }
        #if canImport(FoundationModels)
        guard SystemLanguageModel.default.availability == .available else { throw StarTideError.serviceUnavailable }
        let session = LanguageModelSession()
        let response = try await session.respond(to: rules + "\n用户描述：" + prompt, generating: AppleUniverseDraft.self)
        let draft = response.content
        let dto = UniverseDTO(name: draft.name, kind: draft.kind, gravity: draft.gravity, swirl: draft.swirl, turbulence: draft.turbulence, speed: draft.speed, hue: draft.hue, particleCount: draft.particleCount)
        return dto.generated()
        #else
        throw StarTideError.serviceUnavailable
        #endif
    }
    private static func custom(prompt: String, endpoint: String, model: String, apiKey: String) async throws -> GeneratedUniverse {
        guard let url = URL(string: endpoint.trimmingCharacters(in: .whitespacesAndNewlines)), url.scheme == "https", url.host != nil else {
            throw StarTideError.invalidConfiguration("请输入完整的 HTTPS 接口地址，例如服务商提供的 /chat/completions 地址。")
        }
        guard !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw StarTideError.invalidConfiguration("请填写模型名称。") }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"; request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty { request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }
        request.httpBody = try JSONSerialization.data(withJSONObject: ["model": model, "messages": [["role": "system", "content": rules], ["role": "user", "content": prompt]], "response_format": ["type": "json_object"], "temperature": 0.8])
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw StarTideError.invalidConfiguration("接口请求失败，请检查地址、模型和额度。密钥不会写入错误信息。") }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any], let choices = json["choices"] as? [[String: Any]], let message = choices.first?["message"] as? [String: Any], let content = message["content"] as? String else { throw StarTideError.invalidResponse }
        guard let start = content.firstIndex(of: "{"), let end = content.lastIndex(of: "}") else { throw StarTideError.invalidResponse }
        guard let contentData = String(content[start...end]).data(using: .utf8) else { throw StarTideError.invalidResponse }
        return try JSONDecoder().decode(UniverseDTO.self, from: contentData).generated()
    }
}
