enum Callout: String {
    case note, tip, important, warning, caution
    case info, hint, success, check, question, danger, error, example, bug

    var label: String {
        switch self {
        case .note: "备注"
        case .tip, .hint: "提示"
        case .important: "重要"
        case .warning: "警告"
        case .caution: "注意"
        case .info: "信息"
        case .success, .check: "成功"
        case .question: "问题"
        case .danger: "危险"
        case .error: "错误"
        case .example: "示例"
        case .bug: "缺陷"
        }
    }

    var color: String {
        switch self {
        case .note, .info: "note"
        case .tip, .hint, .success, .check: "tip"
        case .important, .example: "important"
        case .warning, .question: "warning"
        case .caution, .danger, .error, .bug: "caution"
        }
    }

    var path: String {
        switch self {
        case .note, .info: "M12 2a10 10 0 1 0 0 20a10 10 0 1 0 0-20 M12 11v6 M12 7v.1"
        case .tip, .hint: "M9 17c0-4-4-4-4-9a7 7 0 0 1 14 0c0 5-4 5-4 9Z M10 21h4"
        case .important, .example: "M3 3h18v14H9l-6 5Z M12 7v3 M12 13v.1"
        case .warning: "M12 2 1 21h22Z M12 9v5 M12 17v.1"
        case .success, .check: "M12 2a10 10 0 1 0 0 20a10 10 0 1 0 0-20 M7 12l3 3 7-7"
        case .question: "M12 2a10 10 0 1 0 0 20a10 10 0 1 0 0-20 M9 9a3 3 0 1 1 3 3v1 M12 17v.1"
        case .caution, .danger, .error, .bug: "M8 2h8l6 6v8l-6 6H8l-6-6V8Z M12 7v6 M12 17v.1"
        }
    }
}
