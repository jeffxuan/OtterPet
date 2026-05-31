import Foundation
import AppKit

enum CodeWorkspaceServiceError: LocalizedError {
    case openFailed(String)

    var errorDescription: String? {
        switch self {
        case .openFailed(let path):
            "VS Code 没能打开：\(path)"
        }
    }
}

struct CodeWorkspaceService {
    private let codeCLI = URL(fileURLWithPath: "\(NSHomeDirectory())/bin/code")
    private let vscodeApp = URL(fileURLWithPath: "/Applications/Visual Studio Code.app")

    func openInVSCode(_ url: URL) async throws {
        try await Task.detached(priority: .userInitiated) {
            if FileManager.default.isExecutableFile(atPath: codeCLI.path) {
                let process = Process()
                process.executableURL = codeCLI
                process.arguments = ["--reuse-window", url.path]
                process.standardOutput = Pipe()
                process.standardError = Pipe()
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus == 0 {
                    return
                }
            }

            if FileManager.default.fileExists(atPath: vscodeApp.path) {
                let configuration = NSWorkspace.OpenConfiguration()
                configuration.activates = true
                NSWorkspace.shared.open([url], withApplicationAt: vscodeApp, configuration: configuration)
                return
            }

            throw CodeWorkspaceServiceError.openFailed(url.path)
        }.value
    }

    func analyze(_ url: URL) async -> String {
        await Task.detached(priority: .utility) {
            Self.projectSummary(for: url)
        }.value
    }

    private static func projectSummary(for url: URL) -> String {
        let fm = FileManager.default
        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
        let root = isDirectory ? url : url.deletingLastPathComponent()
        let rootName = root.lastPathComponent.isEmpty ? root.path : root.lastPathComponent

        let topLevel = ((try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey], options: [.skipsHiddenFiles])) ?? [])
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .prefix(30)

        let keyNames = Set([
            "README", "README.md", "package.json", "Package.swift", "pyproject.toml", "Cargo.toml",
            "go.mod", "pom.xml", "build.gradle", "requirements.txt", "Gemfile", "Makefile",
            ".xcodeproj", ".xcworkspace"
        ])
        let keyFiles = topLevel.filter { item in
            keyNames.contains(item.lastPathComponent) ||
                item.pathExtension == "xcodeproj" ||
                item.pathExtension == "xcworkspace"
        }

        let fileStats = scanFiles(root: root, limit: 420)
        let languageLine = fileStats.languageCounts
            .sorted { lhs, rhs in
                if lhs.value == rhs.value { return lhs.key < rhs.key }
                return lhs.value > rhs.value
            }
            .prefix(8)
            .map { "\($0.key) \($0.value)" }
            .joined(separator: "，")

        let topLine = topLevel.prefix(12).map { item in
            var isDir = false
            if let values = try? item.resourceValues(forKeys: [.isDirectoryKey]) {
                isDir = values.isDirectory == true
            }
            return isDir ? "\(item.lastPathComponent)/" : item.lastPathComponent
        }.joined(separator: "，")

        var sections: [String] = [
            "已用 VS Code 打开：\(url.path)",
            "项目根目录：\(rootName)",
            "顶层内容：\(topLine.isEmpty ? "未读取到顶层内容" : topLine)",
            "主要类型：\(languageLine.isEmpty ? "未识别到明显源码类型" : languageLine)"
        ]

        if !keyFiles.isEmpty {
            sections.append("关键文件：\(keyFiles.map(\.lastPathComponent).joined(separator: "，"))")
        }

        if !fileStats.samples.isEmpty {
            sections.append("源码样例：\(fileStats.samples.prefix(8).joined(separator: "，"))")
        }

        sections.append("你可以继续让我总结结构、找入口、解释某个文件，或者规划修改步骤。")
        return sections.joined(separator: "\n")
    }

    private static func scanFiles(root: URL, limit: Int) -> (languageCounts: [String: Int], samples: [String]) {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return ([:], [])
        }

        var counts: [String: Int] = [:]
        var samples: [String] = []
        var seen = 0
        let ignoredDirs = Set(["node_modules", ".build", "build", "dist", "DerivedData", ".git", "Pods", "vendor"])

        for case let fileURL as URL in enumerator {
            if ignoredDirs.contains(fileURL.lastPathComponent) {
                enumerator.skipDescendants()
                continue
            }

            guard ((try? fileURL.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false) else {
                continue
            }

            seen += 1
            if seen > limit { break }

            let ext = fileURL.pathExtension.lowercased()
            guard let language = languageName(for: ext) else { continue }
            counts[language, default: 0] += 1
            if samples.count < 12 {
                samples.append(fileURL.lastPathComponent)
            }
        }

        return (counts, samples)
    }

    private static func languageName(for ext: String) -> String? {
        switch ext {
        case "swift": "Swift"
        case "js", "mjs", "cjs": "JavaScript"
        case "ts", "tsx": "TypeScript"
        case "jsx": "React"
        case "py": "Python"
        case "json": "JSON"
        case "md", "markdown": "Markdown"
        case "html", "htm": "HTML"
        case "css", "scss": "CSS"
        case "java": "Java"
        case "kt": "Kotlin"
        case "go": "Go"
        case "rs": "Rust"
        case "c", "h": "C"
        case "cc", "cpp", "hpp", "cxx": "C++"
        case "rb": "Ruby"
        case "php": "PHP"
        case "sh", "bash", "zsh": "Shell"
        case "yml", "yaml": "YAML"
        case "xml": "XML"
        default: nil
        }
    }
}
