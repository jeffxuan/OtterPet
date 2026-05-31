import Foundation

enum AIChatServiceError: LocalizedError {
    case missingAPIKey
    case invalidResponse
    case requestFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "没有找到 OPENAI_API_KEY，已使用本地 fallback。"
        case .invalidResponse:
            "模型返回格式无法解析。"
        case .requestFailed(let detail):
            "模型请求失败：\(detail)"
        }
    }
}

struct AIChatService {
    private let endpoint = URL(string: "https://api.openai.com/v1/responses")!

    func reply(to userInput: String, context: ChatContext, apiKey: String, model: String) async throws -> String {
        var instructions = """
        你是一个 macOS 桌面海獭 pet 助手。回答要简洁、中文优先、行动导向。
        你可以帮助用户理解拖入的文档、规划任务、控制音乐，但不要声称已经执行未执行的外部动作。
        """

        if let name = context.currentDocumentName,
           let text = context.currentDocumentText,
           !text.isEmpty {
            instructions += "\n当前文档：\(name)\n文档摘录：\(String(text.prefix(6000)))"
        }

        let transcript = context.messages.suffix(12)
            .map { "\($0.role.transcriptName): \($0.text)" }
            .joined(separator: "\n")

        let body: [String: Any] = [
            "model": model,
            "instructions": instructions,
            "input": """
            最近对话：
            \(transcript)

            用户最新输入：
            \(userInput)
            """
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let detail = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw AIChatServiceError.requestFailed(detail)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AIChatServiceError.invalidResponse
        }

        if let text = json["output_text"] as? String, !text.isEmpty {
            return text
        }

        if let output = json["output"] as? [[String: Any]] {
            let texts = output.flatMap { item -> [String] in
                guard let content = item["content"] as? [[String: Any]] else { return [] }
                return content.compactMap { contentItem in
                    contentItem["text"] as? String
                }
            }
            let combined = texts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !combined.isEmpty {
                return combined
            }
        }

        throw AIChatServiceError.invalidResponse
    }
}

private extension ChatRole {
    var transcriptName: String {
        switch self {
        case .user: "User"
        case .otter: "Otter"
        case .system: "System"
        }
    }
}
