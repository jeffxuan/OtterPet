#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP_DIR="$ROOT/tmp/verify"
INPUT="$TMP_DIR/sample.md"
SWIFT_INPUT="$TMP_DIR/sample.swift"
RTF_INPUT="$TMP_DIR/sample.rtf"
HTML_INPUT="$TMP_DIR/sample.html"
BIN_INPUT="$TMP_DIR/sample.bin"

mkdir -p "$TMP_DIR"
cat > "$INPUT" <<'EOF'
# Project Notes

需要整理桌面 pet 的文档拖放流程。
必须在文档读取完成后询问用户要执行什么任务。
建议完成任务后发送系统通知。
The otter should help play music when asked.
EOF

cat > "$SWIFT_INPUT" <<'EOF'
import Foundation

struct DeskPet {
    let name = "OtterPet"
    func openProjectInVSCode() {}
}
EOF

cat > "$RTF_INPUT" <<'EOF'
{\rtf1\ansi\deff0 {\fonttbl {\f0 Helvetica;}}\f0\fs24 RTF document for OtterPet verification.}
EOF

cat > "$HTML_INPUT" <<'EOF'
<!doctype html><html><body><h1>Otter HTML</h1><p>HTML extraction should work.</p></body></html>
EOF

printf '\001\002\003OtterBinary' > "$BIN_INPUT"

swift build >/dev/null

cat > "$TMP_DIR/verify.swift" <<'SWIFT'
import Foundation
import PDFKit

enum DocumentServiceError: LocalizedError {
    case emptyDocument(String)
    case unreadableFile(String)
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
    private static let sourceExtensions = Set(["swift", "js", "jsx", "mjs", "cjs", "ts", "tsx", "py", "rb", "php", "java", "kt", "go", "rs", "c", "h", "cpp", "hpp", "cc", "cxx", "sh", "bash", "zsh", "json", "yaml", "yml", "toml", "xml", "html", "css", "scss"])

    func classify(url: URL) -> ImportClassification {
        let ext = url.pathExtension.lowercased()
        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
        if isDirectory || Self.projectExtensions.contains(ext) {
            return ImportClassification(kind: .codeProject, reason: "project")
        }
        if Self.sourceExtensions.contains(ext) {
            return ImportClassification(kind: .codeFile, reason: "source")
        }
        if ext == "pdf" || Self.textutilExtensions.contains(ext) || Self.officeZipExtensions.contains(ext) || Self.textLikeExtensions.contains(ext) {
            return ImportClassification(kind: .document, reason: "document")
        }
        return ImportClassification(kind: .unsupportedButOpenable, reason: "unknown")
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
            default:
                text = try Self.readLooseText(url)
            }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
            return Self.metadataSummary(url)
        }.value
    }

    private static func readPDF(_ url: URL) throws -> String {
        guard let document = PDFDocument(url: url) else { return metadataSummary(url) }
        return (0..<document.pageCount).compactMap { document.page(at: $0)?.string }.joined(separator: "\n")
    }

    private static func readWithTextutil(_ url: URL) throws -> String {
        let data = try run("/usr/bin/textutil", arguments: ["-convert", "txt", "-stdout", url.path])
        return String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
    }

    private static func readLooseText(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        for encoding in [String.Encoding.utf8, .utf16, .utf16LittleEndian, .utf16BigEndian, .isoLatin1] {
            if let text = String(data: data, encoding: encoding), !text.isEmpty { return text }
        }
        return metadataSummary(url)
    }

    private static func metadataSummary(_ url: URL) -> String {
        var lines = ["文件：\(url.lastPathComponent)", "路径：\(url.path)"]
        if let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey]) {
            if let size = values.fileSize { lines.append("大小：\(size)") }
            if let type = values.contentType { lines.append("类型：\(type.identifier)") }
        }
        return lines.joined(separator: "\n")
    }

    private static func run(_ executable: String, arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        try process.run()
        process.waitUntilExit()
        return output.fileHandleForReading.readDataToEndOfFile()
    }
}

func splitSentences(_ text: String) -> [String] {
    text
        .replacingOccurrences(of: "\r", with: "\n")
        .components(separatedBy: CharacterSet(charactersIn: "。！？!?\n"))
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
}

let service = DocumentService()
let input = URL(fileURLWithPath: CommandLine.arguments[1])
let swiftInput = URL(fileURLWithPath: CommandLine.arguments[2])
let rtfInput = URL(fileURLWithPath: CommandLine.arguments[3])
let htmlInput = URL(fileURLWithPath: CommandLine.arguments[4])
let binInput = URL(fileURLWithPath: CommandLine.arguments[5])

let text = try await service.extractText(from: input)
let sentences = splitSentences(text)
let actions = sentences.filter {
    let lower = $0.lowercased()
    return $0.contains("需要") || $0.contains("必须") || $0.contains("建议") || lower.contains("should")
}

guard !text.isEmpty else {
    fatalError("text extraction failed")
}
guard actions.count >= 3 else {
    fatalError("action extraction failed")
}

guard service.classify(url: swiftInput).kind == .codeFile else {
    fatalError("swift classification failed")
}
let swiftText = try await service.extractText(from: swiftInput)
guard swiftText.contains("DeskPet") else {
    fatalError("swift text extraction failed")
}
let rtfText = try await service.extractText(from: rtfInput)
guard rtfText.localizedCaseInsensitiveContains("RTF document") else {
    fatalError("rtf text extraction failed")
}
let htmlText = try await service.extractText(from: htmlInput)
guard htmlText.localizedCaseInsensitiveContains("HTML extraction") else {
    fatalError("html text extraction failed")
}
let binText = try await service.extractText(from: binInput)
guard !binText.isEmpty else {
    fatalError("binary fallback failed")
}

print("verified text characters: \(text.count)")
print("verified action candidates: \(actions.count)")
print("verified code and broad file extraction")
SWIFT

swift "$TMP_DIR/verify.swift" "$INPUT" "$SWIFT_INPUT" "$RTF_INPUT" "$HTML_INPUT" "$BIN_INPUT"

if [ ! -x "$HOME/bin/code" ]; then
  echo "missing VS Code CLI at $HOME/bin/code" >&2
  exit 1
fi
if [ ! -d "/Applications/Visual Studio Code.app" ]; then
  echo "missing Visual Studio Code.app" >&2
  exit 1
fi
echo "verified VS Code targets"
