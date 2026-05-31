import Foundation

struct ChatSettings {
    private static let apiKeyAccount = "openai-api-key"
    private static let keychain = KeychainStore(service: "local.otterpet.desktop")

    @AppStorageBacked("openaiModel", defaultValue: "gpt-5-mini")
    var model: String

    var apiKey: String? {
        get {
            let value = try? Self.keychain.read(account: Self.apiKeyAccount)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let value, !value.isEmpty else { return nil }
            return value
        }
        nonmutating set {
            let trimmed = newValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if trimmed.isEmpty {
                try? Self.keychain.delete(account: Self.apiKeyAccount)
            } else {
                try? Self.keychain.write(trimmed, account: Self.apiKeyAccount)
            }
        }
    }

    var effectiveAPIKey: String? {
        if let apiKey {
            return apiKey
        }
        let env = ProcessInfo.processInfo.environment["OPENAI_API_KEY"]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return env?.isEmpty == false ? env : nil
    }

    var effectiveModel: String {
        let env = ProcessInfo.processInfo.environment["OPENAI_MODEL"]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if env?.isEmpty == false {
            return env!
        }
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "gpt-5-mini" : trimmed
    }

    var apiKeySource: ChatAPIKeySource {
        if apiKey != nil {
            return .keychain
        }
        if Self.environmentAPIKey != nil {
            return .environment
        }
        return .missing
    }

    static var environmentAPIKey: String? {
        let env = ProcessInfo.processInfo.environment["OPENAI_API_KEY"]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return env?.isEmpty == false ? env : nil
    }
}

enum ChatAPIKeySource {
    case keychain
    case environment
    case missing

    var statusText: String {
        switch self {
        case .keychain:
            "OpenAI API Key 已保存到 Keychain。"
        case .environment:
            "已从 OPENAI_API_KEY 读取，双击 App 时可在这里保存到 Keychain。"
        case .missing:
            "未配置 API Key，聊天和文档深度任务会使用本地 fallback。"
        }
    }
}

@propertyWrapper
struct AppStorageBacked<Value> {
    private let key: String
    private let defaultValue: Value
    private let defaults: UserDefaults

    init(_ key: String, defaultValue: Value, defaults: UserDefaults = .standard) {
        self.key = key
        self.defaultValue = defaultValue
        self.defaults = defaults
    }

    var wrappedValue: Value {
        get {
            defaults.object(forKey: key) as? Value ?? defaultValue
        }
        nonmutating set {
            defaults.set(newValue, forKey: key)
        }
    }
}
