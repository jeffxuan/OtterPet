import Foundation

struct LightIntentParser {
    func parse(_ input: String) -> LightIntent? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, looksLikeLightRequest(text) else { return nil }

        let compact = text
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "　", with: "")
        let lower = compact.lowercased()

        if containsAny(lower, ["列出房间", "有哪些房间", "读取房间", "房间信息", "灯光房间", "rooms", "listrooms"]) {
            return .listRooms
        }

        let turnOn: Bool?
        if containsAny(lower, ["全开", "打开", "开启", "开灯", "turnon", "poweron", "on"]) {
            turnOn = true
        } else if containsAny(lower, ["全关", "关闭", "关灯", "关掉", "turnoff", "poweroff", "off"]) {
            turnOn = false
        } else {
            turnOn = nil
        }

        guard let turnOn else { return nil }

        if containsAny(lower, ["全屋", "所有房间", "全部房间", "家里", "整屋", "house", "alllights", "all"]) {
            return .power(target: nil, type: .house, turnOn: turnOn)
        }

        if let room = extractRoomName(from: text) {
            return .power(target: room, type: .room, turnOn: turnOn)
        }

        if containsAny(lower, ["所有灯", "全部灯"]) {
            return .power(target: nil, type: .house, turnOn: turnOn)
        }

        return nil
    }

    private func looksLikeLightRequest(_ text: String) -> Bool {
        let lower = text.lowercased()
        return text.contains("灯") ||
            text.contains("房间") ||
            text.contains("全屋") ||
            lower.contains("yeelight") ||
            lower.contains("light") ||
            lower.contains("room")
    }

    private func containsAny(_ text: String, _ needles: [String]) -> Bool {
        needles.contains { text.localizedCaseInsensitiveContains($0) }
    }

    private func extractRoomName(from input: String) -> String? {
        var output = input
        let removeWords = [
            "把", "请", "帮我", "帮", "一下", "所有灯", "全部灯", "所有的灯", "灯光", "灯",
            "房间", "里的", "里面的", "的", "全开", "全关", "打开", "开启", "关闭", "关掉",
            "开灯", "关灯", "Yeelight", "yeelight", "light", "room", "turn on", "turn off", "on", "off"
        ]
        for word in removeWords {
            output = output.replacingOccurrences(of: word, with: "", options: [.caseInsensitive])
        }
        let punctuation = CharacterSet(charactersIn: "，。！？、,.!?：:「」『』《》\"'")
        let trimmed = output
            .components(separatedBy: punctuation)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
