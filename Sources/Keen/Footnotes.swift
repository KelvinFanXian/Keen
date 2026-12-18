struct Footnotes {
    var definitions: [String: String] = [:]
    private(set) var order: [String] = []
    private var numbers: [String: Int] = [:]
    private var references: [Int: Int] = [:]

    mutating func number(for label: String) -> Int {
        if let value = numbers[label] { return value }
        order.append(label)
        numbers[label] = order.count
        return order.count
    }

    mutating func reference(_ label: String, prefix: String) -> String? {
        let key = label.lowercased()
        guard definitions[key] != nil else { return nil }
        let n = number(for: key)
        references[n, default: 0] += 1
        let ref = "\(prefix)fnref-\(n)-\(references[n]!)"
        return "<sup id=\"\(ref)\"><a href=\"#\(prefix)fn-\(n)\" role=\"doc-noteref\" aria-label=\"脚注 \(n)\">\(n)</a></sup>"
    }

    func section(_ bodies: [String], prefix: String) -> String {
        let items = bodies.enumerated().map { index, body in
            let n = index + 1
            let links = (0..<references[n, default: 0]).map { i in
                let suffix = i == 0 ? "" : String(i + 1)
                return "<a href=\"#\(prefix)fnref-\(n)-\(i+1)\" role=\"doc-backlink\" aria-label=\"返回脚注 \(n) 的第 \(i+1) 处引用\">↩\(suffix)</a>"
            }.joined(separator: " ")
            return "<li id=\"\(prefix)fn-\(n)\">\(body) \(links)</li>"
        }
        return "<section class=\"footnotes\" role=\"doc-endnotes\" aria-label=\"脚注\"><ol>\(items.joined())</ol></section>"
    }
}
