import Foundation

struct TaskService {
    func summarize(text: String, fileName: String) -> String {
        let sentences = splitSentences(text)
        let sample = sentences.prefix(5).joined(separator: " ")
        let wordCount = text.split { $0.isWhitespace || $0.isNewline }.count
        let characterCount = text.count

        return """
        \(fileName)
        字数约 \(wordCount)，字符数约 \(characterCount)。
        摘要预览：\(sample.prefix(520))
        """
    }

    func perform(instruction: String, documentText: String, fileName: String) async throws -> String {
        try await Task.sleep(for: .milliseconds(650))

        let normalized = instruction.lowercased()
        if normalized.contains("翻译") || normalized.contains("translate") {
            return translateStub(documentText, fileName: fileName)
        }
        if normalized.contains("待办") || normalized.contains("todo") || normalized.contains("action") {
            return actionItems(documentText, fileName: fileName)
        }
        if normalized.contains("提纲") || normalized.contains("outline") {
            return outline(documentText, fileName: fileName)
        }
        return detailedSummary(documentText, fileName: fileName)
    }

    private func detailedSummary(_ text: String, fileName: String) -> String {
        let sentences = splitSentences(text)
        let bullets = sentences.prefix(8).map { "- \($0)" }.joined(separator: "\n")
        return """
        \(fileName) 的本地摘要：

        \(bullets)

        说明：这是第一版本地处理结果；后续接入模型 API 后可以升级成真正的开放式聊天、改写和深度问答。
        """
    }

    private func actionItems(_ text: String, fileName: String) -> String {
        let sentences = splitSentences(text)
        let candidates = sentences.filter { sentence in
            let lower = sentence.lowercased()
            return sentence.contains("需要") ||
                sentence.contains("必须") ||
                sentence.contains("建议") ||
                lower.contains("todo") ||
                lower.contains("must") ||
                lower.contains("should")
        }
        let items = (candidates.isEmpty ? Array(sentences.prefix(5)) : Array(candidates.prefix(8)))
            .enumerated()
            .map { index, item in "\(index + 1). \(item)" }
            .joined(separator: "\n")

        return """
        从 \(fileName) 提取的待办候选：

        \(items)
        """
    }

    private func outline(_ text: String, fileName: String) -> String {
        let paragraphs = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .prefix(8)

        let outline = paragraphs.enumerated().map { index, paragraph in
            "\(index + 1). \(paragraph.prefix(120))"
        }.joined(separator: "\n")

        return """
        \(fileName) 的结构提纲：

        \(outline)
        """
    }

    private func translateStub(_ text: String, fileName: String) -> String {
        let sample = splitSentences(text).prefix(5).joined(separator: " ")
        return """
        \(fileName) 的翻译任务已收到。

        第一版还没有接入翻译模型 API，所以我先截取待翻译内容：

        \(sample.prefix(900))
        """
    }

    private func splitSentences(_ text: String) -> [String] {
        text
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: CharacterSet(charactersIn: "。！？!?\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

