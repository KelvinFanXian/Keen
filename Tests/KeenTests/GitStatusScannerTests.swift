import Foundation
import Testing
@testable import Keen

@Test func gitStatusScannerTracksUncommittedMarkdownFiles() throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("keen-git-status-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }

    func git(_ arguments: String...) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = ["-C", root.path] + arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try process.run()
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)
    }

    try git("init", "-q")
    try git("config", "user.name", "Keen Test")
    try git("config", "user.email", "keen@example.invalid")
    let tracked = root.appendingPathComponent("已跟踪.md")
    try "# 初始\n".write(to: tracked, atomically: true, encoding: .utf8)
    try git("add", ".")
    try git("commit", "-qm", "初始")
    let nested = root.appendingPathComponent("文档", isDirectory: true)
    try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
    let added = nested.appendingPathComponent("新增.md")
    let untracked = nested.appendingPathComponent("未跟踪.md")
    try "# 更新\n".write(to: tracked, atomically: true, encoding: .utf8)
    try "# 新增\n".write(to: added, atomically: true, encoding: .utf8)
    try "# 未跟踪\n".write(to: untracked, atomically: true, encoding: .utf8)
    try git("add", "--", added.path)

    let allStatuses = GitStatusScanner.scan(workspaceURL: root)
    #expect(allStatuses[tracked] == .modified)
    #expect(allStatuses[added] == .added)
    #expect(allStatuses[untracked] == .untracked)

    let nestedStatuses = GitStatusScanner.scan(workspaceURL: nested)
    #expect(nestedStatuses[tracked] == nil)
    #expect(nestedStatuses[added] == .added)
    #expect(nestedStatuses[untracked] == .untracked)

    let renamed = root.appendingPathComponent("已重命名.md")
    try git("mv", "--", tracked.path, renamed.path)
    #expect(GitStatusScanner.scan(workspaceURL: root)[renamed] == .renamed)

    try git("add", ".")
    try git("commit", "-qm", "更新")
    #expect(GitStatusScanner.scan(workspaceURL: root).isEmpty)
}

@Test func gitStatusScannerLeavesNonGitWorkspaceUnmarked() throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("keen-non-git-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    try "# 普通文档".write(to: root.appendingPathComponent("普通.md"), atomically: true, encoding: .utf8)
    #expect(GitStatusScanner.scan(workspaceURL: root).isEmpty)
}
