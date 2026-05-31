import SwiftUI

struct ChatPanelView: View {
    @EnvironmentObject private var appModel: AppModel
    @State private var searchQuery = ""
    @State private var roomQuery = ""

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 210, ideal: 230, max: 280)
        } detail: {
            VStack(spacing: 0) {
                messageList
                Divider()
                inputBar
            }
            .navigationTitle("海獭助手")
        }
        .frame(minWidth: 520, minHeight: 620)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text("文档任务")
                    .font(.headline)
                if appModel.jobs.isEmpty {
                    Text("把文档、源码、文件夹或 App 拖给桌面海獭。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 10) {
                            ForEach(appModel.jobs) { job in
                                JobRow(job: job)
                            }
                        }
                    }
                }
            }

            Spacer()

            LightCompactView(roomQuery: $roomQuery)
                .environmentObject(appModel)

            Divider()

            MusicCompactView(searchQuery: $searchQuery)
                .environmentObject(appModel)

            Divider()

            PermissionHelpView()
        }
        .padding()
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(appModel.messages) { message in
                        MessageBubble(message: message)
                            .id(message.id)
                    }
                }
                .padding()
            }
            .onChange(of: appModel.messages.count) { _, _ in
                if let last = appModel.messages.last {
                    withAnimation {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }

    private var inputBar: some View {
        HStack(spacing: 10) {
            TextField("输入任务，例如：总结重点、翻译成英文、提取待办", text: $appModel.currentInput, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)
                .onSubmit {
                    appModel.submitChatInput()
                }
            Button {
                appModel.submitChatInput()
            } label: {
                Image(systemName: "paperplane.fill")
            }
            .keyboardShortcut(.return, modifiers: [.command])
        }
        .padding()
    }
}

private struct LightCompactView: View {
    @EnvironmentObject private var appModel: AppModel
    @Binding var roomQuery: String

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Button {
                        appModel.turnAllLights(on: true)
                    } label: {
                        Label("全开", systemImage: "lightbulb.fill")
                    }
                    Button {
                        appModel.turnAllLights(on: false)
                    } label: {
                        Label("全关", systemImage: "lightbulb.slash")
                    }
                }

                Button {
                    appModel.listLightRooms()
                } label: {
                    Label("读取房间信息", systemImage: "list.bullet.rectangle")
                }

                HStack {
                    TextField("房间名", text: $roomQuery)
                    Button {
                        appModel.setRoomLights(room: roomQuery, on: true)
                    } label: {
                        Image(systemName: "power.circle.fill")
                    }
                    .help("打开这个房间所有灯")
                    Button {
                        appModel.setRoomLights(room: roomQuery, on: false)
                    } label: {
                        Image(systemName: "power.circle")
                    }
                    .help("关闭这个房间所有灯")
                }
            }
            .padding(.top, 6)
        } label: {
            Label("Yeelight Pro", systemImage: "lightbulb")
                .font(.caption.weight(.semibold))
        }
    }
}

private struct MusicCompactView: View {
    @EnvironmentObject private var appModel: AppModel
    @Binding var searchQuery: String

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                Picker("播放器", selection: $appModel.selectedProvider) {
                    ForEach(MusicProvider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .pickerStyle(.menu)

                HStack {
                    Button(action: appModel.previousTrack) {
                        Image(systemName: "backward.fill")
                    }
                    .help("上一首")
                    Button(action: appModel.playPause) {
                        Image(systemName: "playpause.fill")
                    }
                    .help("播放/暂停")
                    Button(action: appModel.nextTrack) {
                        Image(systemName: "forward.fill")
                    }
                    .help("下一首")
                    Button(action: appModel.diagnoseMusic) {
                        Image(systemName: "stethoscope")
                    }
                    .help("诊断")
                }

                HStack {
                    TextField("搜索歌曲/歌手", text: $searchQuery)
                    Button {
                        appModel.searchMusic(searchQuery)
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .help("搜索")
                }
            }
            .padding(.top, 6)
        } label: {
            Label("音乐命令", systemImage: "music.note")
                .font(.caption.weight(.semibold))
        }
    }
}

private struct MessageBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 44) }
            Text(message.text)
                .font(.body)
                .textSelection(.enabled)
                .padding(12)
                .background(background)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            if message.role != .user { Spacer(minLength: 44) }
        }
    }

    private var background: Color {
        switch message.role {
        case .user:
            Color.accentColor.opacity(0.18)
        case .otter:
            Color(red: 0.94, green: 0.97, blue: 0.96)
        case .system:
            Color.secondary.opacity(0.12)
        }
    }
}

private struct JobRow: View {
    let job: DocumentJob

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: icon)
                Text(job.displayName)
                    .lineLimit(1)
            }
            .font(.subheadline.weight(.semibold))
            Text(job.status.rawValue)
                .font(.caption)
                .foregroundStyle(.secondary)
            if !job.summary.isEmpty {
                Text(job.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
        }
        .padding(10)
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var icon: String {
        switch job.fileURL.pathExtension.lowercased() {
        case "pdf":
            "doc.richtext"
        case "docx":
            "doc.text"
        default:
            "doc"
        }
    }
}

private struct PermissionHelpView: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("权限提示")
                .font(.caption.weight(.semibold))
            Text("网易云控制依赖辅助功能权限和系统媒体键；Apple Music 可能请求自动化权限。")
                .font(.caption)
                .foregroundStyle(.secondary)
            Label(appModel.isAccessibilityTrusted ? "辅助功能已授权" : "辅助功能未授权", systemImage: appModel.isAccessibilityTrusted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(appModel.isAccessibilityTrusted ? .green : .orange)
            Button("打开辅助功能设置") {
                appModel.openAccessibilitySettings()
            }
            .font(.caption)
        }
    }
}
