import Foundation

enum GitFileStatus: Equatable, Sendable {
    case untracked
    case added
    case renamed
    case modified
    case conflicted

    var badge: String {
        switch self {
        case .untracked: "U"
        case .added: "A"
        case .renamed: "R"
        case .modified: "M"
        case .conflicted: "!"
        }
    }

    var description: String {
        switch self {
        case .untracked: "Git 未跟踪"
        case .added: "Git 已新增，尚未提交"
        case .renamed: "Git 已重命名，尚未提交"
        case .modified: "Git 已修改，尚未提交"
        case .conflicted: "Git 存在冲突"
        }
    }

    static func from(index: UInt8, worktree: UInt8) -> GitFileStatus {
        if index == 85 || worktree == 85 || (index == 65 && worktree == 65) ||
            (index == 68 && worktree == 68) { return .conflicted }
        if index == 63 { return .untracked }
        if index == 65 || worktree == 65 { return .added }
        if index == 82 || worktree == 82 || index == 67 || worktree == 67 { return .renamed }
        return .modified
    }

    // A folder with several kinds of changes shows the most urgent one.
    var decorationPriority: Int {
        switch self {
        case .untracked: 0
        case .added, .renamed: 1
        case .modified: 2
        case .conflicted: 3
        }
    }
}

struct GitDirectoryDecoration: Equatable, Sendable {
    var status: GitFileStatus
    var changedFileCount: Int
}

struct GitStatusDecorations: Equatable, Sendable {
    let files: [URL: GitFileStatus]
    let directories: [URL: GitDirectoryDecoration]

    init(files: [URL: GitFileStatus], workspaceURL: URL) {
        self.files = files
        let root = workspaceURL.standardizedFileURL
        let rootPrefix = root.path.hasSuffix("/") ? root.path : root.path + "/"
        var directories: [URL: GitDirectoryDecoration] = [:]

        for (fileURL, status) in files {
            var directory = fileURL.deletingLastPathComponent().standardizedFileURL
            while directory == root || directory.path.hasPrefix(rootPrefix) {
                var decoration = directories[directory] ?? GitDirectoryDecoration(status: status, changedFileCount: 0)
                decoration.changedFileCount += 1
                if status.decorationPriority > decoration.status.decorationPriority {
                    decoration.status = status
                }
                directories[directory] = decoration
                if directory == root { break }
                directory = directory.deletingLastPathComponent().standardizedFileURL
            }
        }
        self.directories = directories
    }
}

enum GitStatusScanner {
    static func scan(workspaceURL: URL) -> [URL: GitFileStatus] {
        guard let rootData = runGit(["-C", workspaceURL.path, "rev-parse", "--show-toplevel"]),
              let rootPath = String(data: rootData, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !rootPath.isEmpty,
              let statusData = runGit([
                "--no-optional-locks", "-C", workspaceURL.path, "status",
                "--porcelain=v1", "-z", "--untracked-files=all", "--", "."
              ]) else { return [:] }

        let rootURL = URL(fileURLWithPath: rootPath, isDirectory: true)
        let entries = statusData.split(separator: 0)
        var statuses: [URL: GitFileStatus] = [:]
        var index = 0
        while index < entries.count {
            let entry = Array(entries[index])
            index += 1
            guard entry.count >= 4, entry[2] == 32,
                  let path = String(bytes: entry.dropFirst(3), encoding: .utf8) else { continue }
            let status = GitFileStatus.from(index: entry[0], worktree: entry[1])
            let url = rootURL.appendingPathComponent(path).standardizedFileURL
            if ["md", "markdown"].contains(url.pathExtension.lowercased()) {
                statuses[url] = status
            }
            if entry[0] == 82 || entry[0] == 67 || entry[1] == 82 || entry[1] == 67 {
                index += 1 // Rename/copy records have a second, old path.
            }
        }
        return statuses
    }

    private static func runGit(_ arguments: [String]) -> Data? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        do {
            try process.run()
            let data = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return process.terminationStatus == 0 ? data : nil
        } catch {
            return nil
        }
    }
}
