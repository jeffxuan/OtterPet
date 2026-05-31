import Foundation

enum PetState: String, CaseIterable, Identifiable {
    case idle
    case dropReady
    case eating
    case thinking
    case chatting
    case music
    case light
    case success
    case failed
    case waiting

    var id: String { rawValue }

    var label: String {
        switch self {
        case .idle: "Idle"
        case .dropReady: "Drop"
        case .eating: "Eating"
        case .thinking: "Thinking"
        case .chatting: "Chat"
        case .music: "Music"
        case .light: "Light"
        case .success: "Done"
        case .failed: "Oops"
        case .waiting: "Waiting"
        }
    }

    var message: String {
        switch self {
        case .idle: "把文档拖给我"
        case .dropReady: "松手，我来读"
        case .eating: "正在吃文档"
        case .thinking: "正在思考"
        case .chatting: "我在听"
        case .music: "调音乐中"
        case .light: "调灯中"
        case .success: "完成啦"
        case .failed: "需要你看一眼"
        case .waiting: "等你下任务"
        }
    }
}

enum LightTargetType: String {
    case room
    case house

    var displayName: String {
        switch self {
        case .room: "房间"
        case .house: "全屋"
        }
    }
}

enum LightIntent: Equatable {
    case listRooms
    case power(target: String?, type: LightTargetType, turnOn: Bool)
}

enum JobStatus: String, Identifiable {
    case imported
    case waitingForInstruction
    case running
    case completed
    case failed

    var id: String { rawValue }
}

struct DocumentJob: Identifiable, Equatable {
    let id: UUID
    let fileURL: URL
    var extractedText: String
    var summary: String
    var userInstruction: String
    var result: String
    var status: JobStatus
    var errorMessage: String?
    let createdAt: Date
    var completedAt: Date?

    var displayName: String {
        fileURL.lastPathComponent
    }
}

enum ChatRole {
    case user
    case otter
    case system
}

struct ChatMessage: Identifiable, Equatable {
    let id = UUID()
    let role: ChatRole
    let text: String
    let createdAt = Date()
}

struct ChatContext {
    let messages: [ChatMessage]
    let currentDocumentName: String?
    let currentDocumentText: String?
}

enum MusicProvider: String, CaseIterable, Identifiable {
    case appleMusic
    case neteaseMusic
    case systemMedia

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .appleMusic: "Apple Music"
        case .neteaseMusic: "网易云音乐"
        case .systemMedia: "系统媒体键"
        }
    }
}
