import Foundation

enum MusicProvider: String, Equatable {
    case appleMusic
    case neteaseMusic
    case systemMedia
}

enum MusicIntent: Equatable {
    case diagnostics(provider: MusicProvider?)
    case open(provider: MusicProvider?)
    case play(provider: MusicProvider?)
    case pause(provider: MusicProvider?)
    case playPause(provider: MusicProvider?)
    case stop(provider: MusicProvider?)
    case next(provider: MusicProvider?)
    case previous(provider: MusicProvider?)
    case nowPlaying(provider: MusicProvider?)
    case search(provider: MusicProvider?, query: String, autoplay: Bool)
}

struct MusicIntentParser {
    func parse(_ input: String) -> MusicIntent? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        let provider = detectProvider(in: text)
        let lower = text.lowercased()
        let compact = text.replacingOccurrences(of: " ", with: "")

        if containsAny(compact, ["诊断音乐", "音乐诊断", "诊断网易云", "检查网易云", "测试网易云", "neteasediagnostics", "musicdiagnostics"]) {
            return .diagnostics(provider: provider ?? .neteaseMusic)
        }
        if containsAny(compact, ["现在播放", "正在播放", "什么歌", "哪首歌", "nowplaying"]) {
            return .nowPlaying(provider: provider)
        }
        if containsAny(compact, ["下一首", "下首", "切歌", "next"]) {
            return .next(provider: provider)
        }
        if containsAny(compact, ["上一首", "上首", "previous", "prev"]) {
            return .previous(provider: provider)
        }
        if containsAny(compact, ["停止", "stop"]) {
            return .stop(provider: provider)
        }
        if containsAny(compact, ["暂停", "pause", "停一下"]) {
            return .pause(provider: provider)
        }
        if containsAny(compact, ["播放", "play", "放歌", "来首", "听"]) {
            let query = extractQuery(from: text, removing: ["播放", "放一下", "放首", "来首", "听", "play", "搜索", "搜"])
            if !query.isEmpty, !isGenericMusicWord(query) {
                return .search(provider: provider, query: query, autoplay: true)
            }
            return .play(provider: provider)
        }
        if containsAny(compact, ["打开音乐", "打开网易云", "打开applemusic", "启动音乐", "启动网易云"]) {
            return .open(provider: provider)
        }
        if containsAny(compact, ["搜索", "搜歌", "找歌", "search"]) {
            let query = extractQuery(from: text, removing: ["搜索", "搜歌", "找歌", "搜", "search", "音乐", "歌曲"])
            if !query.isEmpty {
                return .search(provider: provider, query: query, autoplay: false)
            }
        }
        if lower.contains("music") || text.contains("音乐") || text.contains("网易云") || lower.contains("apple music") {
            return .open(provider: provider)
        }
        return nil
    }

    private func detectProvider(in text: String) -> MusicProvider? {
        let lower = text.lowercased()
        if text.contains("网易") || lower.contains("netease") || lower.contains("163") {
            return .neteaseMusic
        }
        if lower.contains("apple music") || text.contains("苹果音乐") || text.contains("音乐app") {
            return .appleMusic
        }
        if text.contains("系统媒体") || lower.contains("media key") {
            return .systemMedia
        }
        return nil
    }

    private func containsAny(_ text: String, _ needles: [String]) -> Bool {
        needles.contains { text.localizedCaseInsensitiveContains($0) }
    }

    private func extractQuery(from input: String, removing words: [String]) -> String {
        var output = input
        let providerWords = ["网易云音乐", "网易云", "Apple Music", "apple music", "苹果音乐", "音乐", "歌曲", "歌"]
        for word in words + providerWords {
            output = output.replacingOccurrences(of: word, with: "", options: [.caseInsensitive])
        }
        let punctuation = CharacterSet(charactersIn: "，。！？、,.!?：:「」『』《》\"'")
        return output
            .components(separatedBy: punctuation)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func isGenericMusicWord(_ query: String) -> Bool {
        let compact = query.replacingOccurrences(of: " ", with: "")
        return ["音乐", "歌曲", "歌", "一下"].contains(compact)
    }
}

let parser = MusicIntentParser()
let cases: [(String, MusicIntent)] = [
    ("网易云播放 晴天", .search(provider: .neteaseMusic, query: "晴天", autoplay: true)),
    ("Apple Music 搜索 Blackbird", .search(provider: .appleMusic, query: "Blackbird", autoplay: false)),
    ("下一首", .next(provider: nil)),
    ("上一首", .previous(provider: nil)),
    ("暂停音乐", .pause(provider: nil)),
    ("播放音乐", .play(provider: nil)),
    ("停止音乐", .stop(provider: nil)),
    ("现在播放什么歌", .nowPlaying(provider: nil)),
    ("打开网易云", .open(provider: .neteaseMusic)),
    ("诊断网易云", .diagnostics(provider: .neteaseMusic))
]

for (input, expected) in cases {
    let actual = parser.parse(input)
    guard actual == expected else {
        fatalError("Expected \(expected) for \(input), got \(String(describing: actual))")
    }
    print("ok \(input)")
}
