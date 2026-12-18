import Foundation
import Markdown

struct MathExpression {
    let tex: String
    let original: String
    let display: Bool
}

enum InlineToken {
    case math(MathExpression)
    case footnote(String)
    case wiki(String, String?, embed: Bool)
    case url(String)
    case mark(String), sub(String), sup(String)

    var original: String {
        switch self {
        case .math(let value): value.original
        case .footnote(let label): "[^\(label)]"
        case .wiki(let path, let name, _): name ?? path
        case .url(let text), .mark(let text), .sub(let text), .sup(let text): text
        }
    }
}

// Mask inline extensions before cmark consumes their delimiters, keeping
// cmark's own boundaries for links, code, HTML and block structure.
struct MarkdownInlines {
    private(set) var expressions: [String: InlineToken] = [:]
    private var originalLines: [Int] = []

    func sourceLine(_ line: Int) -> Int {
        originalLines.indices.contains(line) ? originalLines[line] : line
    }

    mutating func prepare(_ source: String, document: Document) -> String? {
        guard source.contains("$") || source.contains("\\(") || source.contains("\\[") ||
                source.contains("[[") || source.contains("==") || source.contains("^") ||
                source.contains("~") || source.contains("://") || source.contains("www.") else { return nil }
        let bytes = Array(source.utf8)
        var lines = [0]
        for i in bytes.indices where bytes[i] == 10 { lines.append(i + 1) }
        func offset(_ location: SourceLocation) -> Int {
            guard lines.indices.contains(location.line - 1) else { return bytes.count }
            return min(bytes.count, lines[location.line - 1] + max(0, location.column - 1))
        }
        var output: [UInt8] = []
        var copied = 0
        var removedLines = Set<Int>()
        var token: UInt32 = 0xF0000
        let reserved = Set(source.unicodeScalars.lazy.filter { $0.value >= 0xF0000 }.map(\.value))

        func scan(_ range: SourceRange, depth: Int) {
            var start = offset(range.lowerBound)
            let limit = offset(range.upperBound)
            guard start >= copied, start < limit else { return }
            let slice = bytes[start..<limit]
            guard slice.contains(where: { byte in
                switch byte {
                case 36, 92, 91, 61, 94, 126, 58, 119: true
                default: false
                }
            }),
                  let text = String(bytes: slice, encoding: .utf8),
                  text.contains("$") || text.contains("\\") || text.contains("[[") || text.contains("==") ||
                    text.contains("^") || text.contains("~") || text.contains("://") || text.contains("www.") else { return }
            var previous = text.startIndex
            var line = range.lowerBound.line
            for (span, expression) in Self.matches(in: text, quoteDepth: depth) {
                let before = text[previous..<span.lowerBound]
                start += before.utf8.count
                line += before.utf8.filter { $0 == 10 }.count
                while reserved.contains(token) { token += 1 }
                guard token <= 0xFFFFD, let scalar = Unicode.Scalar(token) else { return }
                let placeholder = String(scalar)
                expressions[placeholder] = expression
                token += 1
                output += bytes[copied..<start]
                output += placeholder.utf8
                for byte in text[span].utf8 where byte == 10 {
                    line += 1
                    removedLines.insert(line)
                }
                start += text[span].utf8.count
                copied = start
                previous = span.upperBound
            }
        }
        func visit(_ node: any Markup, depth: Int) {
            if node is Paragraph || node is Heading || node is Table.Cell {
                guard let range = node.range else { return }
                var start = range.lowerBound
                func exclude(_ child: any Markup) {
                    if child is InlineCode || child is Link || child is Image || child is InlineHTML || child is SymbolLink {
                        guard let span = child.range else { return }
                        let a = offset(span.lowerBound), b = offset(span.upperBound)
                        // GitHub's $`...`$ form deliberately wraps an inline code span.
                        if child is InlineCode, a > 0, b < bytes.count,
                           bytes[a-1] == 36, bytes[b] == 36 { return }
                        if start < span.lowerBound { scan(start..<span.lowerBound, depth: depth) }
                        start = span.upperBound
                    } else {
                        child.children.forEach(exclude)
                    }
                }
                node.children.forEach(exclude)
                if start < range.upperBound { scan(start..<range.upperBound, depth: depth) }
                return
            }
            for child in node.children { visit(child, depth: depth + (node is BlockQuote ? 1 : 0)) }
        }
        visit(document, depth: 0)
        guard !expressions.isEmpty else { return nil }
        output += bytes[copied...]
        if !removedLines.isEmpty { originalLines = (0...lines.count).filter { !removedLines.contains($0) } }
        return String(decoding: output, as: UTF8.self)
    }

    private static func matches(in text: String, quoteDepth: Int) -> [(Range<String.Index>, InlineToken)] {
        var result: [(Range<String.Index>, InlineToken)] = []
        var start = text.startIndex
        func scan(to end: String.Index) {
            guard start < end else { return }
            let pattern = /\\.|!?\[\[[^\[\]\r\n]+\]\]|\[\^[^\]\s]+\]|(?:https?:\/\/|www\.)[^\s<>"，。；：！？、（）【】《》“”]+|==[^=\r\n]+==|~[^\s~]+~|\^[^\s\^]+\^/
            for match in text[start..<end].matches(of: pattern) {
                let raw = match.0
                let span = match.range
                let before = text[..<span.lowerBound].last
                let after = text[span.upperBound...].first
                switch raw.first {
                case "\\": continue
                case "[" where raw.hasPrefix("[^"):
                    result.append((span, .footnote(String(raw.dropFirst(2).dropLast()))))
                case "[", "!":
                    let embed = raw.first == "!"
                    let parts = raw.dropFirst(embed ? 3 : 2).dropLast(2)
                        .split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
                        .map { $0.trimmingCharacters(in: .whitespaces) }
                    guard let path = parts.first, !path.isEmpty else { continue }
                    result.append((span, .wiki(path, parts.count == 2 ? parts[1] : nil, embed: embed)))
                case "=":
                    let body = raw.dropFirst(2).dropLast(2)
                    guard before != "=", after != "=", body.first?.isWhitespace == false,
                          body.last?.isWhitespace == false else { continue }
                    result.append((span, .mark(String(body))))
                case "~", "^":
                    guard let before, before.isLetter || before.isNumber || before == ")", after != raw.first else { continue }
                    let body = String(raw.dropFirst().dropLast())
                    result.append((span, raw.first == "~" ? .sub(body) : .sup(body)))
                default:
                    if let before, before.isASCII && (before.isLetter || before.isNumber || before == "@") { continue }
                    var address = raw
                    while let last = address.last, ".,;:!?".contains(last) ||
                            (last == ")" && !address.contains("(")) || (last == "]" && !address.contains("[")) {
                        address = address.dropLast()
                    }
                    result.append((address.startIndex..<address.endIndex, .url(String(address))))
                }
            }
        }
        for (span, formula) in mathMatches(in: text, quoteDepth: quoteDepth) {
            scan(to: span.lowerBound)
            result.append((span, .math(formula)))
            start = span.upperBound
        }
        scan(to: text.endIndex)
        return result
    }

    private static func mathMatches(in text: String, quoteDepth: Int) -> [(Range<String.Index>, MathExpression)] {
        var result: [(Range<String.Index>, MathExpression)] = []
        guard text.contains("$") || text.contains("\\") else { return [] }
        var pending: (close: String, start: String.Index, body: String.Index)?
        for match in text.matches(of: /\\\\|\\\$|\\[()\[\]]|\$\$?|\R/) {
            let delimiter = String(match.0)
            let range = match.range
            if delimiter.first?.isNewline == true {
                if pending?.close == "$" || pending?.close == "\\)" { pending = nil }
                continue
            }
            if let open = pending {
                guard delimiter == open.close else { continue }
                pending = nil
                let raw = text[open.body..<range.lowerBound]
                if delimiter != "$" || validInline(raw, following: text[range.upperBound...].first) {
                    guard raw.utf8.count <= 8192 else { continue }
                    let display = delimiter == "$$" || delimiter == "\\]"
                    var tex = String(raw)
                    if display && quoteDepth > 0 {
                        for _ in 0..<quoteDepth { tex = tex.replacing(/(\R)[ \t]*> ?/) { String($0.1) } }
                    }
                    if delimiter == "$", tex.hasPrefix("`"), tex.hasSuffix("`"), tex.count >= 2 {
                        tex = String(tex.dropFirst().dropLast())
                    }
                    tex = tex.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !tex.isEmpty else { continue }
                    let span = open.start..<range.upperBound
                    result.append((span, MathExpression(tex: tex, original: String(text[span]), display: display)))
                    continue
                }
            }
            switch delimiter {
            case "$":
                guard let next = text[range.upperBound...].first, !next.isWhitespace else { continue }
                pending = ("$", range.lowerBound, range.upperBound)
            case "$$": pending = ("$$", range.lowerBound, range.upperBound)
            case "\\(": pending = ("\\)", range.lowerBound, range.upperBound)
            case "\\[": pending = ("\\]", range.lowerBound, range.upperBound)
            default: break
            }
        }
        return result
    }

    // A rejected closing dollar can still start the formula after a price.
    private static func validInline(_ raw: Substring, following: Character?) -> Bool {
        guard raw.last?.isWhitespace != true, following?.isNumber != true else { return false }
        if raw.first?.isNumber == true, raw.contains(where: { "，。；：、".contains($0) }) { return false }
        if raw.prefixMatch(of: /^[A-Za-z_][A-Za-z_0-9]*[\/:]/) != nil,
           raw.last == "/" || raw.last == ":" { return false }
        return true
    }
}
