import Foundation
import Markdown

struct MathExpression {
    let tex: String
    let original: String
    let display: Bool
}

// Read TeX from the original bytes, before cmark consumes escapes or turns
// operators into emphasis. Reparse a masked copy only when a formula matches.
struct MarkdownMath {
    private(set) var expressions: [String: MathExpression] = [:]
    private var originalLines: [Int] = []

    func sourceLine(_ line: Int) -> Int {
        originalLines.indices.contains(line) ? originalLines[line] : line
    }

    mutating func prepare(_ source: String, document: Document) -> String? {
        guard source.contains("$") || source.contains("\\(") || source.contains("\\[") else { return nil }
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
            guard slice.contains(36) || slice.contains(92), let text = String(bytes: slice, encoding: .utf8) else { return }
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

    private static func matches(in text: String, quoteDepth: Int) -> [(Range<String.Index>, MathExpression)] {
        var result: [(Range<String.Index>, MathExpression)] = []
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
