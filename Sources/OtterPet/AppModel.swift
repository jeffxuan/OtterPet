import Foundation
import SwiftUI
import UserNotifications

@MainActor
final class AppModel: ObservableObject {
    @Published var petState: PetState = .idle
    @Published var jobs: [DocumentJob] = []
    @Published var messages: [ChatMessage] = [
        ChatMessage(role: .otter, text: "嗨，我是海獭。把 PDF、DOCX、TXT 或 Markdown 拖给我，我会先读一遍，再问你要我做什么。")
    ]
    @Published var selectedProvider: MusicProvider = .neteaseMusic
    @Published var currentInput = ""
    @Published var lastError: String?
    @Published var chatAPIKeyInput = ""
    @Published var chatModelInput = ChatSettings().effectiveModel
    @Published var chatSettingsStatus = ChatSettings().apiKeySource.statusText
    @Published var isDraggingPet = false

    private static let minimumEatingDuration: UInt64 = 1_050_000_000

    private let documentService = DocumentService()
    private let codeWorkspaceService = CodeWorkspaceService()
    private let taskService = TaskService()
    private let musicService = MusicService()
    private let lightService = LightService()
    private let aiChatService = AIChatService()
    private let musicIntentParser = MusicIntentParser()
    private let lightIntentParser = LightIntentParser()
    private var chatSettings = ChatSettings()
    private var runningTasks: [Task<Void, Never>] = []

    var currentJob: DocumentJob? {
        jobs.first { $0.status == .waitingForInstruction || $0.status == .running } ?? jobs.first
    }

    var isAccessibilityTrusted: Bool {
        musicService.isAccessibilityTrusted
    }

    var isAIChatConfigured: Bool {
        chatSettings.effectiveAPIKey != nil
    }

    var effectiveChatModel: String {
        chatSettings.effectiveModel
    }

    func refreshChatSettings() {
        chatModelInput = chatSettings.model
        chatAPIKeyInput = ""
        chatSettingsStatus = chatSettings.apiKeySource.statusText
    }

    func saveChatSettings() {
        chatSettings.model = chatModelInput
        let trimmedKey = chatAPIKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedKey.isEmpty {
            chatSettings.apiKey = trimmedKey
            chatAPIKeyInput = ""
        }
        chatSettingsStatus = chatSettings.apiKeySource.statusText
        messages.append(ChatMessage(role: .system, text: "聊天设置已更新。"))
    }

    func clearChatAPIKey() {
        chatSettings.apiKey = nil
        chatAPIKeyInput = ""
        chatSettingsStatus = chatSettings.apiKeySource.statusText
        messages.append(ChatMessage(role: .system, text: "已清除 Keychain 中的 OpenAI API Key。"))
    }

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func setDropTarget(active: Bool) {
        if petState == .eating {
            return
        }
        petState = active ? .dropReady : .idle
    }

    func importDocuments(_ urls: [URL]) {
        requestNotificationPermission()
        petState = .eating

        let task = Task { [weak self] in
            guard let self else { return }
            for url in urls {
                let eatingStartedAt = ContinuousClock.now
                let classification = documentService.classify(url: url)
                do {
                    switch classification.kind {
                    case .codeProject, .codeFile:
                        try await codeWorkspaceService.openInVSCode(url)
                        let analysis = await codeWorkspaceService.analyze(url)
                        await keepEatingVisible(since: eatingStartedAt)
                        addImportedJob(
                            fileURL: url,
                            text: analysis,
                            summary: analysis,
                            systemMessage: "已用 VS Code 打开 \(url.lastPathComponent)"
                        )
                        messages.append(ChatMessage(role: .otter, text: "\(analysis)\n\n你想让我继续看哪里？"))
                        petState = .waiting
                    case .document, .unsupportedButOpenable:
                        let text = try await documentService.extractText(from: url)
                        let summary = taskService.summarize(text: text, fileName: url.lastPathComponent)
                        await keepEatingVisible(since: eatingStartedAt)
                        addImportedJob(
                            fileURL: url,
                            text: text,
                            summary: summary,
                            systemMessage: "已导入 \(url.lastPathComponent)"
                        )
                        messages.append(ChatMessage(role: .otter, text: "我读完了：\n\n\(summary)\n\n你想让我对这份文件做什么？"))
                        petState = .waiting
                    }
                } catch {
                    await keepEatingVisible(since: eatingStartedAt)
                    lastError = error.localizedDescription
                    if classification.kind == .unsupportedButOpenable {
                        do {
                            try await codeWorkspaceService.openInVSCode(url)
                            let analysis = await codeWorkspaceService.analyze(url)
                            addImportedJob(
                                fileURL: url,
                                text: analysis,
                                summary: analysis,
                                systemMessage: "已用 VS Code 打开 \(url.lastPathComponent)"
                            )
                            messages.append(ChatMessage(role: .otter, text: "这份文件不能直接提取正文，我已用 VS Code 打开。\n\n\(analysis)"))
                            petState = .waiting
                        } catch {
                            messages.append(ChatMessage(role: .otter, text: "这份文件我没吃明白：\(lastError ?? error.localizedDescription)"))
                            petState = .failed
                        }
                    } else {
                        messages.append(ChatMessage(role: .otter, text: "这份文件我没吃明白：\(error.localizedDescription)"))
                        petState = .failed
                    }
                }
            }
        }
        runningTasks.append(task)
    }

    private func addImportedJob(fileURL: URL, text: String, summary: String, systemMessage: String) {
        let job = DocumentJob(
            id: UUID(),
            fileURL: fileURL,
            extractedText: text,
            summary: summary,
            userInstruction: "",
            result: "",
            status: .waitingForInstruction,
            errorMessage: nil,
            createdAt: Date(),
            completedAt: nil
        )
        jobs.insert(job, at: 0)
        messages.append(ChatMessage(role: .system, text: systemMessage))
    }

    func submitChatInput() {
        let input = currentInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }
        currentInput = ""
        messages.append(ChatMessage(role: .user, text: input))

        if let lightIntent = lightIntentParser.parse(input) {
            handleLightIntent(lightIntent)
        } else if let musicIntent = musicIntentParser.parse(input) {
            handleMusicIntent(musicIntent)
        } else if let index = jobs.firstIndex(where: { $0.status == .waitingForInstruction }) {
            runDocumentTask(jobIndex: index, instruction: input)
        } else {
            runGeneralChat(input)
        }
    }

    func runDocumentTask(jobIndex: Int, instruction: String) {
        guard jobs.indices.contains(jobIndex) else { return }
        jobs[jobIndex].userInstruction = instruction
        jobs[jobIndex].status = .running
        petState = .thinking

        let jobID = jobs[jobIndex].id
        let text = jobs[jobIndex].extractedText
        let fileName = jobs[jobIndex].displayName
        let apiKey = chatSettings.effectiveAPIKey
        let model = chatSettings.effectiveModel

        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let result: String
                if let apiKey {
                    result = try await aiChatService.reply(
                        to: """
                        请按这个任务处理当前文档：\(instruction)
                        输出可直接给用户使用。
                        """,
                        context: ChatContext(
                            messages: messages,
                            currentDocumentName: fileName,
                            currentDocumentText: text
                        ),
                        apiKey: apiKey,
                        model: model
                    )
                } else {
                    result = try await taskService.perform(instruction: instruction, documentText: text, fileName: fileName)
                }
                guard let finishedIndex = jobs.firstIndex(where: { $0.id == jobID }) else { return }
                jobs[finishedIndex].result = result
                jobs[finishedIndex].status = .completed
                jobs[finishedIndex].completedAt = Date()
                messages.append(ChatMessage(role: .otter, text: "任务完成：\n\n\(result)"))
                petState = .success
                notify(title: "海獭完成任务了", body: "\(fileName) 已处理完成")
            } catch {
                guard let failedIndex = jobs.firstIndex(where: { $0.id == jobID }) else { return }
                jobs[failedIndex].status = .failed
                jobs[failedIndex].errorMessage = error.localizedDescription
                messages.append(ChatMessage(role: .otter, text: "任务失败：\(error.localizedDescription)"))
                petState = .failed
            }
        }
        runningTasks.append(task)
    }

    private func runGeneralChat(_ input: String) {
        petState = .chatting
        let context = ChatContext(
            messages: messages,
            currentDocumentName: currentJob?.displayName,
            currentDocumentText: currentJob?.extractedText
        )
        let apiKey = chatSettings.effectiveAPIKey
        let model = chatSettings.effectiveModel

        let task = Task { [weak self] in
            guard let self else { return }
            if let apiKey {
                do {
                    let reply = try await aiChatService.reply(to: input, context: context, apiKey: apiKey, model: model)
                    messages.append(ChatMessage(role: .otter, text: reply))
                    petState = .success
                } catch {
                    messages.append(ChatMessage(role: .otter, text: "模型聊天失败，我先用本地模式回复：\(localChatFallback(input))"))
                    petState = .failed
                }
            } else {
                messages.append(ChatMessage(role: .otter, text: localChatFallback(input)))
                petState = .waiting
            }
        }
        runningTasks.append(task)
    }

    private func localChatFallback(_ input: String) -> String {
        if let currentJob {
            return "我现在看到的文档是 \(currentJob.displayName)。你可以让我：总结重点、提取待办、生成提纲、翻译片段。要开放式深度聊天，请在设置里保存 OpenAI API Key。"
        }
        return "我在。你可以拖文档、源码、文件夹或 App 给我；也可以说“读取房间信息”“全屋全关”“打开小书房灯”。要开放式聊天，请在设置里保存 OpenAI API Key。"
    }

    func listLightRooms() {
        handleLightIntent(.listRooms)
    }

    func turnAllLights(on: Bool) {
        handleLightIntent(.power(target: nil, type: .house, turnOn: on))
    }

    func setRoomLights(room: String, on: Bool) {
        let target = room.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else {
            messages.append(ChatMessage(role: .otter, text: "你想控制哪个房间？比如：打开小书房灯。"))
            petState = .waiting
            return
        }
        handleLightIntent(.power(target: target, type: .room, turnOn: on))
    }

    func openMusic() {
        petState = .music
        do {
            try musicService.open(provider: selectedProvider)
            messages.append(ChatMessage(role: .otter, text: "已尝试打开 \(selectedProvider.displayName)。"))
        } catch {
            lastError = error.localizedDescription
            messages.append(ChatMessage(role: .otter, text: error.localizedDescription))
            petState = .failed
        }
    }

    func playPause() {
        runMusicCommand("播放/暂停") {
            try musicService.playPause(provider: selectedProvider)
        }
    }

    func playMusic() {
        runMusicCommand("播放") {
            try musicService.play(provider: selectedProvider)
        }
    }

    func pauseMusic() {
        runMusicCommand("暂停") {
            try musicService.pause(provider: selectedProvider)
        }
    }

    func stopMusic() {
        runMusicCommand("停止") {
            try musicService.stop(provider: selectedProvider)
        }
    }

    func nextTrack() {
        runMusicCommand("下一首") {
            try musicService.next(provider: selectedProvider)
        }
    }

    func previousTrack() {
        runMusicCommand("上一首") {
            try musicService.previous(provider: selectedProvider)
        }
    }

    func searchMusic(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        runMusicCommand("搜索 \(trimmed)") {
            try musicService.search(provider: selectedProvider, query: trimmed)
        }
    }

    func describeNowPlaying() {
        runMusicQuery("正在播放") {
            try musicService.nowPlaying(provider: selectedProvider)
        }
    }

    func openAccessibilitySettings() {
        _ = musicService.requestAccessibilityPermission()
        musicService.openAccessibilitySettings()
    }

    private func handleMusicIntent(_ intent: MusicIntent) {
        if let provider = intent.provider {
            selectedProvider = provider
        }

        switch intent {
        case .diagnostics:
            diagnoseMusic()
        case .open:
            openMusic()
        case .play:
            playMusic()
        case .pause:
            pauseMusic()
        case .playPause:
            playPause()
        case .stop:
            stopMusic()
        case .next:
            nextTrack()
        case .previous:
            previousTrack()
        case .nowPlaying:
            describeNowPlaying()
        case .search(_, let query, let autoplay):
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                messages.append(ChatMessage(role: .otter, text: "你想搜哪首歌？"))
                petState = .waiting
                return
            }
            runMusicCommand(autoplay ? "搜索并播放 \(trimmed)" : "搜索 \(trimmed)") {
                if autoplay {
                    try musicService.searchAndPlay(provider: selectedProvider, query: trimmed)
                } else {
                    try musicService.search(provider: selectedProvider, query: trimmed)
                }
            }
        }
    }

    func diagnoseMusic() {
        runMusicQuery("诊断") {
            musicService.diagnostics(provider: selectedProvider)
        }
    }

    private func handleLightIntent(_ intent: LightIntent) {
        petState = .light
        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await lightService.run(intent)
                messages.append(ChatMessage(role: .otter, text: result))
                petState = .success
            } catch {
                lastError = error.localizedDescription
                messages.append(ChatMessage(role: .otter, text: error.localizedDescription))
                petState = .failed
            }
        }
        runningTasks.append(task)
    }

    func cancelWork() {
        runningTasks.forEach { $0.cancel() }
        runningTasks.removeAll()
    }

    private func runMusicCommand(_ label: String, command: () throws -> Void) {
        petState = .music
        do {
            try command()
            messages.append(ChatMessage(role: .otter, text: "\(selectedProvider.displayName)：\(label) 已发送。"))
        } catch {
            lastError = error.localizedDescription
            messages.append(ChatMessage(role: .otter, text: error.localizedDescription))
            petState = .failed
        }
    }

    private func runMusicQuery(_ label: String, query: () throws -> String) {
        petState = .music
        do {
            let result = try query()
            messages.append(ChatMessage(role: .otter, text: "\(selectedProvider.displayName)：\(label)\n\(result)"))
        } catch {
            lastError = error.localizedDescription
            messages.append(ChatMessage(role: .otter, text: error.localizedDescription))
            petState = .failed
        }
    }

    private func notify(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    private func keepEatingVisible(since start: ContinuousClock.Instant) async {
        let elapsed = start.duration(to: ContinuousClock.now)
        let elapsedNanoseconds = UInt64(elapsed.components.seconds) * 1_000_000_000
            + UInt64(elapsed.components.attoseconds / 1_000_000_000)
        guard elapsedNanoseconds < Self.minimumEatingDuration else { return }
        try? await Task.sleep(nanoseconds: Self.minimumEatingDuration - elapsedNanoseconds)
    }
}
