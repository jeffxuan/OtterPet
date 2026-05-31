import Foundation

enum LightServiceError: LocalizedError {
    case helperMissing(String)
    case nodeMissing
    case helperFailed(String)
    case noHouseTarget

    var errorDescription: String? {
        switch self {
        case .helperMissing(let path):
            "没有找到 Yeelight helper：\(path)"
        case .nodeMissing:
            "没有找到 Node。OtterPet 会优先查找 /Users/jeff.jiang/bin/node、/opt/homebrew/bin/node 和 /usr/local/bin/node。"
        case .helperFailed(let detail):
            "Yeelight 操作失败：\(detail)"
        case .noHouseTarget:
            "没有读取到全屋节点。你可以先说“读取房间信息”，确认网关和房间列表。"
        }
    }
}

struct LightService {
    private let helperPath = "\(NSHomeDirectory())/.codex/skills/yeelight-pro-box/scripts/ypb.mjs"

    func run(_ intent: LightIntent) async throws -> String {
        switch intent {
        case .listRooms:
            let output = try await runYeelightAI(["mcp", "call", "lan", "list_nodes", "--args", "{}", "--json", "--timeout-ms", "30000"])
            return formatRooms(output)
        case .power(let target, let type, let turnOn):
            let resolvedTarget: String
            switch type {
            case .room:
                guard let target, !target.isEmpty else {
                    throw LightServiceError.helperFailed("缺少房间名。比如：打开小书房灯。")
                }
                resolvedTarget = target
            case .house:
                resolvedTarget = try await resolveHouseTarget()
            }

            let node = type == .house
                ? LightNode(id: resolvedTarget, type: "house", name: "全屋", nodes: nil)
                : try await resolveRoomTarget(resolvedTarget)
            let action: [String: Any] = [
                "target_type": "node",
                "type": node.type ?? type.rawValue,
                "target_id": node.id,
                "operation": "set",
                "capability": "power",
                "value": turnOn
            ]
            let args = try Self.jsonString([
                "request_id": Self.requestId(prefix: "otter-light"),
                "actions": [action]
            ])
            _ = try await runYeelightAI(["mcp", "call", "lan", "execute_actions", "--args", args, "--json"])

            let targetName = type == .house ? "全屋" : resolvedTarget
            return "Yeelight：已\(turnOn ? "打开" : "关闭")\(targetName)的所有灯。"
        }
    }

    private func resolveHouseTarget() async throws -> String {
        let output = try await runYeelightAI(["mcp", "call", "lan", "list_nodes", "--args", "{}", "--json", "--timeout-ms", "30000"])
        let nodes = parseNodes(output)
        if let exact = nodes.first(where: { $0.type == "house" && ($0.name == "全屋" || $0.name.localizedCaseInsensitiveContains("house")) }) {
            return exact.id
        }
        if let first = nodes.first(where: { $0.type == "house" }) {
            return first.id
        }
        throw LightServiceError.noHouseTarget
    }

    private func resolveRoomTarget(_ target: String) async throws -> LightNode {
        let output = try await runYeelightAI(["mcp", "call", "lan", "list_nodes", "--args", "{}", "--json", "--timeout-ms", "30000"])
        let rooms = parseNodes(output).filter { $0.type == "room" }
        if let exact = rooms.first(where: { $0.id == target || $0.name == target }) {
            return exact
        }
        let partial = rooms.filter { $0.name.contains(target) }
        if partial.count == 1, let match = partial.first {
            return match
        }
        if partial.count > 1 {
            let candidates = partial.map { "\($0.name)(id:\($0.id))" }.joined(separator: "，")
            throw LightServiceError.helperFailed("房间名“\(target)”不唯一：\(candidates)")
        }
        throw LightServiceError.helperFailed("没有找到房间：\(target)。请先说“读取房间信息”。")
    }

    private func runHelper(_ arguments: [String]) async throws -> String {
        guard FileManager.default.fileExists(atPath: helperPath) else {
            throw LightServiceError.helperMissing(helperPath)
        }
        guard let nodePath else {
            throw LightServiceError.nodeMissing
        }

        return try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: nodePath)
            process.arguments = [helperPath] + arguments

            let output = Pipe()
            let error = Pipe()
            process.standardOutput = output
            process.standardError = error

            process.terminationHandler = { process in
                let stdout = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                let stderr = String(data: error.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                let combined = [stdout, stderr]
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                    .joined(separator: "\n")

                if process.terminationStatus == 0 {
                    continuation.resume(returning: stdout)
                } else {
                    continuation.resume(throwing: LightServiceError.helperFailed(combined.isEmpty ? "exit \(process.terminationStatus)" : combined))
                }
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: LightServiceError.helperFailed(error.localizedDescription))
            }
        }
    }

    private func runYeelightAI(_ arguments: [String]) async throws -> String {
        if let cachedYeelightAIScriptPath {
            guard let nodePath else {
                throw LightServiceError.nodeMissing
            }
            return try await runProcess(executable: nodePath, arguments: [cachedYeelightAIScriptPath] + arguments)
        }

        guard FileManager.default.fileExists(atPath: helperPath) else {
            throw LightServiceError.helperMissing(helperPath)
        }
        return try await runHelperDirect(arguments)
    }

    private var nodePath: String? {
        let fm = FileManager.default
        let candidates = [
            "\(NSHomeDirectory())/bin/node",
            "/opt/homebrew/bin/node",
            "/usr/local/bin/node",
            "/usr/bin/node"
        ]
        return candidates.first(where: { fm.isExecutableFile(atPath: $0) })
    }

    private var cachedYeelightAIScriptPath: String? {
        let fm = FileManager.default
        let directCandidates = [
            "\(NSHomeDirectory())/.npm/_npx/96d90f1633c53816/node_modules/yeelight-ai/bin/yeelight-ai.js",
            "\(NSHomeDirectory())/.local/lib/node_modules/yeelight-ai/bin/yeelight-ai.js",
            "/opt/homebrew/lib/node_modules/yeelight-ai/bin/yeelight-ai.js",
            "/usr/local/lib/node_modules/yeelight-ai/bin/yeelight-ai.js"
        ]
        if let direct = directCandidates.first(where: { fm.fileExists(atPath: $0) }) {
            return direct
        }

        let npxRoot = URL(fileURLWithPath: "\(NSHomeDirectory())/.npm/_npx", isDirectory: true)
        guard let children = try? fm.contentsOfDirectory(at: npxRoot, includingPropertiesForKeys: nil) else {
            return nil
        }

        return children
            .map { $0.appendingPathComponent("node_modules/yeelight-ai/bin/yeelight-ai.js").path }
            .first(where: { fm.fileExists(atPath: $0) })
    }

    private func runHelperDirect(_ yeelightArguments: [String]) async throws -> String {
        let helperArgs: [String]
        if yeelightArguments.contains("list_nodes") {
            helperArgs = ["rooms"]
        } else {
            throw LightServiceError.helperFailed("未找到缓存 yeelight-ai，且 helper 不支持该低层命令。请先运行一次 yeelight-ai。")
        }
        return try await runHelper(helperArgs)
    }

    private func runProcess(executable: String, arguments: [String]) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments

            let output = Pipe()
            let error = Pipe()
            process.standardOutput = output
            process.standardError = error

            process.terminationHandler = { process in
                let stdout = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                let stderr = String(data: error.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                let combined = [stdout, stderr]
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                    .joined(separator: "\n")

                if process.terminationStatus == 0 {
                    continuation.resume(returning: stdout)
                } else {
                    continuation.resume(throwing: LightServiceError.helperFailed(combined.isEmpty ? "exit \(process.terminationStatus)" : combined))
                }
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: LightServiceError.helperFailed(error.localizedDescription))
            }
        }
    }

    private func formatRooms(_ output: String) -> String {
        let nodes = parseNodes(output)
        guard !nodes.isEmpty else {
            let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Yeelight：没有读取到房间。" : "Yeelight 房间信息：\n\(trimmed)"
        }

        let lines = nodes.map { node in
            var line = "- \(node.name)（id: \(node.id)）"
            if let children = node.nodes, !children.isEmpty {
                line += "，包含 \(children.count) 个节点"
            }
            return line
        }
        return "Yeelight 房间信息：\n\(lines.joined(separator: "\n"))"
    }

    private func parseNodes(_ output: String) -> [LightNode] {
        guard let data = output.data(using: .utf8) else {
            return []
        }
        if let nodes = try? JSONDecoder().decode([LightNode].self, from: data) {
            return nodes
        }
        do {
            if let response = try? JSONDecoder().decode(LightNodeResponse.self, from: data) {
                return response.data.items
            }
        }
        return []
    }

    private static func jsonString(_ value: [String: Any]) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: value)
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    private static func requestId(prefix: String) -> String {
        let stamp = ISO8601DateFormatter().string(from: Date()).filter(\.isNumber)
        return "\(prefix)-\(stamp.prefix(14))"
    }
}

private struct LightNode: Decodable {
    let id: String
    let type: String?
    let name: String
    let nodes: [String]?
}

private struct LightNodeResponse: Decodable {
    struct DataNode: Decodable {
        let items: [LightNode]
    }

    let data: DataNode
}
