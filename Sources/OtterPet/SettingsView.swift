import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        Form {
            Picker("默认播放器", selection: $appModel.selectedProvider) {
                ForEach(MusicProvider.allCases) { provider in
                    Text(provider.displayName).tag(provider)
                }
            }

            Button("请求通知权限") {
                appModel.requestNotificationPermission()
            }

            Button("打开辅助功能设置") {
                appModel.openAccessibilitySettings()
            }

            Label(appModel.isAccessibilityTrusted ? "辅助功能已授权" : "辅助功能未授权", systemImage: appModel.isAccessibilityTrusted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(appModel.isAccessibilityTrusted ? .green : .orange)

            Text("视觉方向已锁定 Noto Emoji。海獭会优先处理文档、源码、项目和 VS Code 工作流。")
                .foregroundStyle(.secondary)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Yeelight Pro")
                    .font(.headline)
                Text("支持读取所有房间、全屋全开/全关，以及按房间全开/全关。真实灯光动作只在你明确点击按钮或输入灯光命令时执行。")
                    .foregroundStyle(.secondary)
                HStack {
                    Button("读取房间信息") {
                        appModel.listLightRooms()
                    }
                    Button("全开") {
                        appModel.turnAllLights(on: true)
                    }
                    Button("全关") {
                        appModel.turnAllLights(on: false)
                    }
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("聊天模型")
                    .font(.headline)

                SecureField("OpenAI API Key", text: $appModel.chatAPIKeyInput)
                    .textFieldStyle(.roundedBorder)

                TextField("模型", text: $appModel.chatModelInput)
                    .textFieldStyle(.roundedBorder)

                HStack {
                    Button("保存聊天设置") {
                        appModel.saveChatSettings()
                    }

                    Button("清除 Keychain Key") {
                        appModel.clearChatAPIKey()
                    }
                }

                Label(appModel.chatSettingsStatus, systemImage: appModel.isAIChatConfigured ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(appModel.isAIChatConfigured ? .green : .orange)

                Text("当前模型：\(appModel.effectiveChatModel)")
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(width: 420)
        .onAppear {
            appModel.refreshChatSettings()
        }
    }
}
