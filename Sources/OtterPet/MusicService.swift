import AppKit
import Darwin
import Foundation

enum MusicServiceError: LocalizedError {
    case appleScriptFailed(String)
    case neteaseUnavailable
    case neteaseNotRunning
    case neteaseMenuCommandUnavailable(String)
    case accessibilityRecommended
    case mediaKeyFailed
    case mediaRemoteUnavailable
    case noAppleMusicResult(String)

    var errorDescription: String? {
        switch self {
        case .appleScriptFailed(let detail):
            "音乐控制失败：\(detail)"
        case .neteaseUnavailable:
            "没有找到网易云音乐。请确认已安装 NeteaseMusic.app。"
        case .neteaseNotRunning:
            "网易云音乐现在没有运行。为了不打断你，我不会自动弹出它；请先手动打开网易云，或使用“打开网易云”。"
        case .neteaseMenuCommandUnavailable(let command):
            "网易云菜单里没有找到命令：\(command)"
        case .accessibilityRecommended:
            "网易云控制需要系统媒体键权限。请在系统设置里给 OtterPet 辅助功能权限，然后再试一次。"
        case .mediaKeyFailed:
            "系统媒体键事件创建失败，没能把播放控制发给音乐软件。"
        case .mediaRemoteUnavailable:
            "MediaRemote 不可用，没能使用系统媒体控制通道。"
        case .noAppleMusicResult(let query):
            "Apple Music 资料库里没有搜到：\(query)"
        }
    }
}

struct MusicService {
    private let neteaseBundleIdentifiers = [
        "com.netease.163music",
        "com.netease.NeteaseMusic",
        "com.netease.cloudmusic"
    ]
    private let neteaseFallbackPaths = [
        "/Applications/NeteaseMusic.app",
        "/Applications/NetEaseMusic.app",
        "/Applications/网易云音乐.app",
        "\(NSHomeDirectory())/Applications/NeteaseMusic.app",
        "\(NSHomeDirectory())/Applications/NetEaseMusic.app",
        "\(NSHomeDirectory())/Applications/网易云音乐.app"
    ]

    var isAccessibilityTrusted: Bool {
        AXIsProcessTrusted()
    }

    func open(provider: MusicProvider) throws {
        switch provider {
        case .appleMusic:
            try runAppleScript("""
            tell application "Music"
              activate
            end tell
            """)
        case .neteaseMusic:
            try openNetEase()
        case .systemMedia:
            try sendSystemMediaCommand(.playPause)
        }
    }

    func playPause(provider: MusicProvider) throws {
        switch provider {
        case .appleMusic:
            try runAppleScript("""
            tell application "Music"
              playpause
            end tell
            """)
        case .neteaseMusic, .systemMedia:
            if provider == .neteaseMusic {
                try sendQuietNetEaseCommand(.playPause)
                return
            }
            try sendSystemMediaCommand(.playPause)
        }
    }

    func play(provider: MusicProvider) throws {
        switch provider {
        case .appleMusic:
            try runAppleScript("""
            tell application "Music"
              play
            end tell
            """)
        case .neteaseMusic, .systemMedia:
            if provider == .neteaseMusic {
                try sendQuietNetEaseCommand(.playPause)
                return
            }
            try sendSystemMediaCommand(.playPause)
        }
    }

    func pause(provider: MusicProvider) throws {
        switch provider {
        case .appleMusic:
            try runAppleScript("""
            tell application "Music"
              pause
            end tell
            """)
        case .neteaseMusic, .systemMedia:
            if provider == .neteaseMusic {
                try sendQuietNetEaseCommand(.playPause)
                return
            }
            try sendSystemMediaCommand(.playPause)
        }
    }

    func stop(provider: MusicProvider) throws {
        switch provider {
        case .appleMusic:
            try runAppleScript("""
            tell application "Music"
              stop
            end tell
            """)
        case .neteaseMusic, .systemMedia:
            if provider == .neteaseMusic {
                try sendQuietNetEaseCommand(.playPause)
                return
            }
            try sendSystemMediaCommand(.playPause)
        }
    }

    func next(provider: MusicProvider) throws {
        switch provider {
        case .appleMusic:
            try runAppleScript("""
            tell application "Music"
              next track
            end tell
            """)
        case .neteaseMusic, .systemMedia:
            if provider == .neteaseMusic {
                try sendQuietNetEaseCommand(.next)
                return
            }
            try sendSystemMediaCommand(.next)
        }
    }

    func previous(provider: MusicProvider) throws {
        switch provider {
        case .appleMusic:
            try runAppleScript("""
            tell application "Music"
              previous track
            end tell
            """)
        case .neteaseMusic, .systemMedia:
            if provider == .neteaseMusic {
                try sendQuietNetEaseCommand(.previous)
                return
            }
            try sendSystemMediaCommand(.previous)
        }
    }

    func search(provider: MusicProvider, query: String) throws {
        switch provider {
        case .appleMusic:
            try searchAppleMusic(query: query, autoplay: false)
        case .neteaseMusic:
            try openNetEaseSearch(query: query)
        case .systemMedia:
            throw MusicServiceError.accessibilityRecommended
        }
    }

    func searchAndPlay(provider: MusicProvider, query: String) throws {
        switch provider {
        case .appleMusic:
            try searchAppleMusic(query: query, autoplay: true)
        case .neteaseMusic:
            try openNetEaseSearch(query: query)
        case .systemMedia:
            try sendSystemMediaCommand(.playPause)
        }
    }

    func nowPlaying(provider: MusicProvider) throws -> String {
        switch provider {
        case .appleMusic:
            return try appleMusicNowPlaying()
        case .neteaseMusic, .systemMedia:
            return "当前播放器不提供可读的正在播放信息；我可以继续帮你播放/暂停/切歌。"
        }
    }

    func diagnostics(provider: MusicProvider) -> String {
        switch provider {
        case .appleMusic:
            return appleMusicDiagnostics()
        case .neteaseMusic:
            return netEaseDiagnostics()
        case .systemMedia:
            return mediaKeyDiagnostics(providerName: "系统媒体键")
        }
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func requestAccessibilityPermission() -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    private func runAppleScript(_ source: String) throws {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            throw MusicServiceError.appleScriptFailed("脚本无法创建")
        }
        script.executeAndReturnError(&error)
        if let error {
            let detail = error.description
            if detail.contains("NO_RESULTS") {
                throw MusicServiceError.noAppleMusicResult("当前关键词")
            }
            throw MusicServiceError.appleScriptFailed(detail)
        }
    }

    private func sendMediaKey(_ key: MediaKey) throws {
        guard requestAccessibilityPermission() else {
            throw MusicServiceError.accessibilityRecommended
        }

        guard let keyDown = mediaKeyEvent(key, isDown: true),
              let keyUp = mediaKeyEvent(key, isDown: false),
              let keyDownEvent = keyDown.cgEvent,
              let keyUpEvent = keyUp.cgEvent else {
            throw MusicServiceError.mediaKeyFailed
        }

        keyDownEvent.post(tap: .cghidEventTap)
        keyUpEvent.post(tap: .cghidEventTap)
    }

    private func mediaKeyEvent(_ key: MediaKey, isDown: Bool) -> NSEvent? {
        let keyState = isDown ? 0xA : 0xB
        let data1 = (key.rawValue << 16) | (keyState << 8)
        return NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: data1,
            data2: -1
        )
    }

    private func searchAppleMusic(query: String, autoplay: Bool) throws {
        let escaped = query
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let playLine = autoplay ? "play first item of foundTracks" : "reveal first item of foundTracks"
        do {
            try runAppleScript("""
            tell application "Music"
              activate
              set foundTracks to search library playlist 1 for "\(escaped)" only songs
              if (count of foundTracks) is 0 then error "NO_RESULTS"
              \(playLine)
            end tell
            """)
        } catch MusicServiceError.noAppleMusicResult {
            throw MusicServiceError.noAppleMusicResult(query)
        }
    }

    private func appleMusicNowPlaying() throws -> String {
        let result = try runAppleScriptReturningString("""
        tell application "Music"
          if player state is stopped then return "Apple Music 当前没有播放。"
          set trackName to name of current track
          set artistName to artist of current track
          set albumName to album of current track
          return trackName & " - " & artistName & " (" & albumName & ")"
        end tell
        """)
        return result.isEmpty ? "Apple Music 当前没有可读播放信息。" : result
    }

    private func openNetEaseSearch(query: String) throws {
        try openNetEase()
        Thread.sleep(forTimeInterval: 0.35)
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        if let url = URL(string: "orpheus://search?keyword=\(encoded)") {
            let opened = NSWorkspace.shared.open(url)
            if opened {
                return
            }
        }
        try open(provider: .neteaseMusic)
    }

    private func appleMusicDiagnostics() -> String {
        let musicURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Music")
        let isRunning = NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == "com.apple.Music" }
        return """
        Apple Music 诊断：
        - App：\(musicURL?.path ?? "未找到")
        - 运行中：\(isRunning ? "是" : "否")
        - 控制方式：AppleScript
        """
    }

    private func netEaseDiagnostics() -> String {
        let appURL = neteaseApplicationURL()
        let isRunning = NSWorkspace.shared.runningApplications.contains { app in
            neteaseBundleIdentifiers.contains(app.bundleIdentifier ?? "")
        }
        let schemeReady = appURL.flatMap { hasURLScheme("orpheus", appURL: $0) } ?? false
        return """
        网易云音乐诊断：
        - App：\(appURL?.path ?? "未找到")
        - Bundle ID：com.netease.163music
        - orpheus 深链：\(schemeReady ? "可用" : "未检测到")
        - 运行中：\(isRunning ? "是" : "否")
        - 辅助功能权限：\(isAccessibilityTrusted ? "已授权" : "未授权")
        - MediaRemote：\(isMediaRemoteAvailable ? "可用" : "不可用")
        - 播放/切歌方式：静默优先，MediaRemote -> macOS 系统媒体键
        - 搜索/指定歌曲：使用 orpheus 深链，会打开网易云界面
        """
    }

    private func mediaKeyDiagnostics(providerName: String) -> String {
        """
        \(providerName) 诊断：
        - 辅助功能权限：\(isAccessibilityTrusted ? "已授权" : "未授权")
        - MediaRemote：\(isMediaRemoteAvailable ? "可用" : "不可用")
        - 控制方式：优先 MediaRemote，回退 macOS 系统媒体键
        """
    }

    private func runAppleScriptReturningString(_ source: String) throws -> String {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            throw MusicServiceError.appleScriptFailed("脚本无法创建")
        }
        let result = script.executeAndReturnError(&error)
        if let error {
            throw MusicServiceError.appleScriptFailed(error.description)
        }
        return result.stringValue ?? ""
    }

    private func ensureNetEaseRunning() throws {
        if !isNetEaseRunning {
            throw MusicServiceError.neteaseNotRunning
        }
    }

    private var isNetEaseRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { app in
            neteaseBundleIdentifiers.contains(app.bundleIdentifier ?? "")
        }
    }

    private func sendQuietNetEaseCommand(_ command: NetEaseMenuCommand) throws {
        try ensureNetEaseRunning()
        if sendMediaRemoteCommand(command.mediaRemoteCommand) {
            return
        }
        try sendMediaKey(command.mediaKey)
    }

    private func sendNetEaseMenuCommand(_ command: NetEaseMenuCommand) throws {
        try ensureNetEaseRunning()
        let titles = command.menuTitles
            .map { "\"\($0)\"" }
            .joined(separator: ", ")
        let source = """
        tell application "System Events"
          repeat 30 times
            if exists process "NeteaseMusic" then exit repeat
            delay 0.1
          end repeat
          if not (exists process "NeteaseMusic") then error "NETEASE_PROCESS_NOT_FOUND"
          tell process "NeteaseMusic"
            set commandTitles to {\(titles)}
            repeat with menuBarItem in menu bar items of menu bar 1
              try
                repeat with menuItem in menu items of menu of menuBarItem
                  if (name of menuItem) is in commandTitles then
                    click menuItem
                    return
                  end if
                end repeat
              end try
            end repeat
          end tell
        end tell
        error "NETEASE_MENU_COMMAND_NOT_FOUND"
        """
        do {
            try runAppleScript(source)
        } catch {
            if sendMediaRemoteCommand(command.mediaRemoteCommand) {
                return
            }
            try sendMediaKey(command.mediaKey)
        }
    }

    private var isMediaRemoteAvailable: Bool {
        guard let handle = dlopen(mediaRemotePath, RTLD_LAZY) else {
            return false
        }
        defer { dlclose(handle) }
        return dlsym(handle, "MRMediaRemoteSendCommand") != nil
    }

    private func sendSystemMediaCommand(_ key: MediaKey) throws {
        if sendMediaRemoteCommand(key.mediaRemoteCommand) {
            return
        }
        try sendMediaKey(key)
    }

    private func sendMediaRemoteCommand(_ command: MediaRemoteCommand) -> Bool {
        guard let handle = dlopen(mediaRemotePath, RTLD_LAZY) else {
            return false
        }
        defer { dlclose(handle) }

        guard let symbol = dlsym(handle, "MRMediaRemoteSendCommand") else {
            return false
        }

        typealias SendCommand = @convention(c) (Int32, CFDictionary?) -> Void
        let sendCommand = unsafeBitCast(symbol, to: SendCommand.self)
        sendCommand(command.rawValue, nil)
        return true
    }

    private func openNetEase() throws {
        guard let url = neteaseApplicationURL() else {
            throw MusicServiceError.neteaseUnavailable
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    private func neteaseApplicationURL() -> URL? {
        for bundleIdentifier in neteaseBundleIdentifiers {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
                return url
            }
        }
        for path in neteaseFallbackPaths {
            let url = URL(fileURLWithPath: path)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    private func hasURLScheme(_ scheme: String, appURL: URL) -> Bool {
        let infoPlist = appURL.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: infoPlist),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let urlTypes = plist["CFBundleURLTypes"] as? [[String: Any]] else {
            return false
        }
        return urlTypes.contains { item in
            let schemes = item["CFBundleURLSchemes"] as? [String]
            return schemes?.contains(scheme) == true
        }
    }
}

private enum MediaKey: Int {
    case playPause = 16
    case next = 17
    case previous = 18

    var mediaRemoteCommand: MediaRemoteCommand {
        switch self {
        case .playPause:
            .togglePlayPause
        case .next:
            .nextTrack
        case .previous:
            .previousTrack
        }
    }
}

private enum NetEaseMenuCommand {
    case playPause
    case next
    case previous

    var menuTitles: [String] {
        switch self {
        case .playPause:
            ["Play", "Pause", "播放", "暂停"]
        case .next:
            ["Next", "下一首"]
        case .previous:
            ["Previous", "上一首"]
        }
    }

    var mediaKey: MediaKey {
        switch self {
        case .playPause:
            .playPause
        case .next:
            .next
        case .previous:
            .previous
        }
    }

    var mediaRemoteCommand: MediaRemoteCommand {
        mediaKey.mediaRemoteCommand
    }
}

private enum MediaRemoteCommand: Int32 {
    case play = 0
    case pause = 1
    case togglePlayPause = 2
    case stop = 3
    case nextTrack = 4
    case previousTrack = 5
}

private let mediaRemotePath = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
