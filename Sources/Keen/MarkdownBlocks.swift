import Foundation
import JavaScriptCore
import Markdown

/// Extract document-level extensions before cmark interprets notes as link
/// definitions or the closing YAML fence as a Setext heading. Never drop lines.
struct MarkdownBlocks {
    var source: String
    private(set) var properties: [[String]] = []
    private(set) var definitions: [String: String] = [:]
    private(set) var labels: [String] = []

    init(_ input: String) {
        source = input
        // Mermaid uses A:::class inline. Only a line-leading marker can
        // start a container, so skip the extra block pass on those documents.
        let hasExtensions = input.contains("[^") ||
            (input.contains(":::") && input.range(of: #"(?m)^ {0,3}:::"#, options: .regularExpression) != nil)
        guard hasExtensions || input.hasPrefix("---") || input.hasPrefix("\u{FEFF}---") else { return }
        var lines = input.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
        if lines.first?.wholeMatch(of: /\u{FEFF}?---[ \t]*/) != nil,
           let end = lines.indices.dropFirst().prefix(1024).first(where: { lines[$0].wholeMatch(of: /(?:---|\.\.\.)[ \t]*/) != nil }),
           let values = Self.yaml(lines[1..<end].joined(separator: "\n")) {
            properties = values
            for i in 0...end { lines[i] = "" }
            source = lines.joined(separator: "\n")
        }
        guard hasExtensions else { return }
        var protected = IndexSet()
        func protect(_ node: any Markup) {
            let multilineCode = (node is InlineCode || node is SymbolLink)
                && node.range?.lowerBound.line != node.range?.upperBound.line
            if node is CodeBlock || node is HTMLBlock || multilineCode {
                if let span = node.range {
                    protected.insert(integersIn: (span.lowerBound.line - 1)..<span.upperBound.line)
                }
            } else {
                node.children.forEach(protect)
            }
        }
        protect(Document(parsing: source))
        var openings: [(Int, String)] = []
        var depth = [Int](repeating: 0, count: lines.count)
        for i in lines.indices where !protected.contains(i) {
            let line = lines[i]
            if let match = line.wholeMatch(of: /[ ]{0,3}\[\^([^\]\s]+)\]:[ \t]*(.*)/) {
                let label = match.1.lowercased()
                var note = String(match.2)
                var end = i
                for j in lines.indices.dropFirst(i + 1) {
                    let next = lines[j]
                    if next.allSatisfy(\.isWhitespace) { continue }
                    guard let continuation = next.wholeMatch(of: /(?:\t| {2,4})(.*)/) else { break }
                    note += String(repeating: "\n", count: j - end) + continuation.1
                    end = j
                }
                guard !note.isEmpty else { continue }
                if definitions[label] == nil {
                    labels.append(label)
                    definitions[label] = note
                } else {
                    definitions[label, default: ""] += "\n\n" + note
                }
                for j in i...end { lines[j] = "" }
            } else if let match = line.wholeMatch(of: /[ ]{0,3}:::[ \t]*([A-Za-z]+)([ \t].*)?/),
                      Callout(rawValue: match.1.lowercased()) != nil {
                if openings.count == 32 {
                    // Leave over-nested input to the normal Markdown parser.
                    self = MarkdownBlocks(literal: input)
                    return
                }
                openings.append((i, "[!" + match.1.uppercased() + "]" + String(match.2 ?? "")))
            } else if line.wholeMatch(of: /[ ]{0,3}:::[ \t]*/) != nil, let (start, title) = openings.popLast() {
                lines[start] = title
                lines[i] = ""
                depth[start] += 1
                depth[i] -= 1
            }
        }
        var level = 0
        for i in lines.indices {
            level += depth[i]
            if level > 0 { lines[i] = String(repeating: "> ", count: level) + lines[i] }
        }
        source = lines.joined(separator: "\n")
    }

    private init(literal source: String) {
        self.source = source
    }

    private static let yamlScript = MarkdownRenderer.vendor("js-yaml.min", "js")

    private static func yaml(_ text: String) -> [[String]]? {
        guard text.utf8.count <= 65536, let yamlScript, let context = JSContext() else { return nil }
        context.evaluateScript(yamlScript)
        let parse = context.evaluateScript("""
        (source => {
          const obj = jsyaml.load(source, {schema:jsyaml.CORE_SCHEMA, maxDepth:24, maxAliases:0});
          if (!obj || typeof obj !== 'object' || Array.isArray(obj)) return null;
          return Object.entries(obj).map(([key, value]) =>
            [key, typeof value === 'string' ? value : JSON.stringify(value)]);
        })
        """)
        return parse?.call(withArguments: [text])?.toArray() as? [[String]]
    }
}
