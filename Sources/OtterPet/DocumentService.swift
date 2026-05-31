import Foundation
import PDFKit

enum DocumentServiceError: LocalizedError {
    case emptyDocument(String)
    case unreadableFile(String)

    var errorDescription: String? {
        switch self {
        case .emptyDocument(let detail):
            "没有读到可用文本。\(detail)"
        case .unreadableFile(let detail):
            "文件无法读取。\(detail)"
        }
    }
}

enum ImportKind {
    case document
    case codeProject
    case codeFile
    case unsupportedButOpenable
}

struct ImportClassification {
    let kind: ImportKind
    let reason: String
}

struct DocumentService {
    private static let textLikeExtensions = Set([
        "txt", "md", "markdown", "csv", "tsv", "json", "jsonl", "xml", "yaml", "yml",
        "swift", "js", "jsx", "mjs", "cjs", "ts", "tsx", "py", "rb", "php", "java", "kt",
        "go", "rs", "c", "h", "cpp", "hpp", "cc", "cxx", "mm", "m", "sh", "bash", "zsh",
        "toml", "ini", "env", "css", "scss", "html", "htm", "sql", "log"
    ])
    private static let textutilExtensions = Set(["doc", "docx", "rtf", "rtfd", "odt", "html", "htm", "webarchive"])
    private static let officeZipExtensions = Set(["xlsx", "pptx"])
    private static let projectExtensions = Set(["app", "xcodeproj", "xcworkspace", "playground", "swiftpm", "vscode", "zip", "tar", "gz", "tgz"])
    private static let sourceExtensions = Set([
        "swift", "js", "jsx", "mjs", "cjs", "ts", "tsx", "py", "rb", "php", "java", "kt",
        "go", "rs", "c", "h", "cpp", "hpp", "cc", "cxx", "sh", "bash", "zsh", "json",
        "yaml", "yml", "toml", "xml", "html", "css", "scss"
    ])

    func classify(url: URL) -> ImportClassification {
        let ext = url.pathExtension.lowercased()
        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false

        if isDirectory || Self.projectExtensions.contains(ext) {
            return ImportClassification(kind: .codeProject, reason: isDirectory ? "文件夹/包" : ".\(ext) 项目或程序")
        }
        if Self.sourceExtensions.contains(ext) {
            return ImportClassification(kind: .codeFile, reason: ".\(ext) 源码/配置")
        }
        if ext == "pdf" || Self.textutilExtensions.contains(ext) || Self.officeZipExtensions.contains(ext) || Self.textLikeExtensions.contains(ext) {
            return ImportClassification(kind: .document, reason: ".\(ext.isEmpty ? "unknown" : ext) 可读文本")
        }
        return ImportClassification(kind: .unsupportedButOpenable, reason: ext.isEmpty ? "未知文件" : ".\(ext) 文件")
    }

    func extractText(from url: URL) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let ext = url.pathExtension.lowercased()
            let text: String

            switch ext {
            case "pdf":
                text = try Self.readPDF(url)
            case let value where Self.textutilExtensions.contains(value):
                text = try Self.readWithTextutil(url)
            case "xlsx":
                text = try Self.readOfficeZip(url, xmlGlobs: ["xl/sharedStrings.xml", "xl/worksheets/sheet"])
            case "pptx":
                text = try Self.readOfficeZip(url, xmlGlobs: ["ppt/slides/slide"])
            default:
                text = try Self.readLooseText(url)
            }

            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return String(trimmed.prefix(180_000))
            }

            let metadata = Self.metadataSummary(url)
            guard !metadata.isEmpty else {
                throw DocumentServiceError.emptyDocument("可以尝试用 VS Code 打开这个文件。")
            }
            return metadata
        }.value
    }

    private static func readPDF(_ url: URL) throws -> String {
        guard let document = PDFDocument(url: url) else {
            throw DocumentServiceError.unreadableFile("PDFKit 无法打开该 PDF。")
        }
        var pages: [String] = []
        for index in 0..<document.pageCount {
            if let page = document.page(at: index), let text = page.string {
                pages.append(text)
            }
        }
        return pages.joined(separator: "\n\n")
    }

    private static func readWithTextutil(_ url: URL) throws -> String {
        let data = try run("/usr/bin/textutil", arguments: ["-convert", "txt", "-stdout", url.path])
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .unicode) else {
            throw DocumentServiceError.unreadableFile("textutil 转换结果无法解码。")
        }
        return text
    }

    private static func readOfficeZip(_ url: URL, xmlGlobs: [String]) throws -> String {
        let listData = try run("/usr/bin/unzip", arguments: ["-Z1", url.path])
        guard let list = String(data: listData, encoding: .utf8) else {
            throw DocumentServiceError.unreadableFile("Office 压缩包目录无法读取。")
        }
        let entries = list
            .components(separatedBy: .newlines)
            .filter { entry in xmlGlobs.contains { entry.hasPrefix($0) } && entry.hasSuffix(".xml") }
            .prefix(80)

        var chunks: [String] = []
        for entry in entries {
            let data = try run("/usr/bin/unzip", arguments: ["-p", url.path, entry])
            if let xml = String(data: data, encoding: .utf8) {
                let text = xmlToText(xml)
                if !text.isEmpty {
                    chunks.append(text)
                }
            }
        }
        return chunks.joined(separator: "\n\n")
    }

    private static func readLooseText(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url, options: [.mappedIfSafe])
        let encodings: [String.Encoding] = [.utf8, .utf16, .utf16LittleEndian, .utf16BigEndian, .isoLatin1]
        for encoding in encodings {
            if let text = String(data: data, encoding: encoding), looksTextual(text) {
                return text
            }
        }
        if let text = String(data: data, encoding: .utf8) {
            return text
        }
        let metadata = metadataSummary(url)
        if !metadata.isEmpty {
            return metadata
        }
        throw DocumentServiceError.unreadableFile("不是可识别文本；可以让海獭用 VS Code 打开。")
    }

    private static func metadataSummary(_ url: URL) -> String {
        var lines = ["文件：\(url.lastPathComponent)", "路径：\(url.path)"]
        if let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey, .isDirectoryKey]) {
            if let size = values.fileSize {
                lines.append("大小：\(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))")
            }
            if let type = values.contentType {
                lines.append("类型：\(type.identifier)")
            }
        }

        if let data = try? run("/usr/bin/mdls", arguments: ["-name", "kMDItemKind", "-name", "kMDItemContentType", url.path]),
           let text = String(data: data, encoding: .utf8) {
            lines.append(text.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        return lines.joined(separator: "\n")
    }

    private static func xmlToText(_ xml: String) -> String {
        xml
            .replacingOccurrences(of: "</w:p>", with: "\n")
            .replacingOccurrences(of: "</a:p>", with: "\n")
            .replacingOccurrences(of: "</si>", with: "\n")
            .replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func looksTextual(_ text: String) -> Bool {
        let sample = text.prefix(4096)
        guard !sample.isEmpty else { return false }
        let bad = sample.filter { character in
            character.unicodeScalars.contains { scalar in
                scalar.value == 0 || (scalar.value < 9 && scalar.value != 10 && scalar.value != 13)
            }
        }.count
        return Double(bad) / Double(sample.count) < 0.02
    }

    private static func run(_ executable: String, arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let output = Pipe()
        let error = Pipe()
        process.standardOutput = output
        process.standardError = error
        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let detail = String(data: error.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? executable
            throw DocumentServiceError.unreadableFile(detail.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return output.fileHandleForReading.readDataToEndOfFile()
    }
}
