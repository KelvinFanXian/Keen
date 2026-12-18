import Foundation
import Testing
import WebKit
@testable import Keen

private func render(_ text: String, in directory: URL = FileManager.default.temporaryDirectory) -> RenderedDocument {
    MarkdownRenderer().render(source: text, baseURL: directory)
}

private func body(_ text: String, in directory: URL = FileManager.default.temporaryDirectory) -> String {
    let html = render(text, in: directory).html
    return String(html[html.range(of: "<main>")!.upperBound..<html.range(of: "</main>")!.lowerBound])
}

@Test func frontMatterAndFootnotesKeepSourceLocations() {
    let source = """
    ---
    title: "中文 <script>"
    date: 2026-12-18
    tags: [阅读, 复核]
    owner:
      name: 示例
    ---
    # 正文 {#intro}

    中文[^甲]，再次[^甲]。另见[^2]。缺失[^未定义]。

    [^2]: 注释
    [^甲]: **重点** 与 `code`

        补充说明 $x$

    ## 后文
    """.replacingOccurrences(of: "\n", with: "\r\n")
    let html = body(source)
    let headings = render(source).headings
    #expect(headings.map(\.title) == ["正文", "后文"])
    #expect(headings.map(\.line) == [8, 17])
    #expect(headings.first?.id == "intro")
    #expect(html.contains("<details class=\"frontmatter\">"))
    #expect(html.contains("中文 &lt;script&gt;"))
    #expect(html.contains("<dd>2026-12-18</dd>"))
    #expect(html.contains("阅读") && html.contains("示例"))
    #expect(html.contains("href=\"#fn-1\"") && html.contains("href=\"#fnref-1-2\""))
    #expect(html.contains("<li id=\"fn-1\"><p><strong>重点</strong> 与 <code>code</code>"))
    #expect(html.contains("<li id=\"fn-2\"><p>注释</p>"))
    #expect(html.contains("补充说明 <span class=\"keen-math\""))
    #expect(html.contains("[^未定义]"))
    #expect(!html.contains("href=\"注释\""))
}

@Test func invalidOrPartialInputAndLiteralExamplesStayVisible() {
    for text in ["---\ntitle: 未写完", "---\n普通内容\n---", "---\ntitle: [x\n---", "正文\n\n---\ntitle: 正文\n---"] {
        #expect(!body(text).contains("class=\"frontmatter\""))
    }
    let html = body(#"""
    :::warning 未结束

    ```md
    [^x]: 代码里的定义
    :::warning 提示
    :::
    [[示例]]
    ```

    [^x] 和 `==示例==`，\[^x] 和 [链接](a.md)。

    <Demo />

    <kbd onclick="x()">K</kbd> <br onmouseover="x()">
    """#)
    #expect(html.contains(":::warning 未结束"))
    #expect(html.contains("[^x]: 代码里的定义"))
    #expect(!html.contains("doc-endnotes") && !html.contains("<aside"))
    #expect(html.contains("<code>==示例==</code>"))
    #expect(html.contains("&lt;Demo /&gt;") && !html.contains("<kbd") && !html.contains("<br on"))
    #expect(body("正文[^x]\n\n[^x]: 完成").contains("doc-noteref"))
}

@Test func inlineExtensionsAndContainersCoexistWithMarkdown() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try Data().write(to: folder.appendingPathComponent("图.png"))
    let html = body("""
    :::warning 中文 **标题**
    见 [[资料#章节|别名]]，https://example.org/a?x=1&y=2。 ![[图.png|220]]
    :::

    名词
    : **释义**
    : 其他内容

    | 快捷键 | 示例 |
    | --- | --- |
    | <kbd>⌘</kbd><br/>K | ==标记== H~2~O x^2^ ~~删除~~ |

    [https://example.org](doc.md) 和 <https://example.org>，`[[示例]]`
    """, in: folder)
    #expect(html.contains("<aside class=\"callout warning\">"))
    #expect(html.contains("<a href=\"资料#章节\">别名</a>"))
    #expect(html.contains("href=\"https://example.org/a?x=1&amp;y=2\""))
    #expect(html.contains("width=\"220\""))
    #expect(html.contains("<dl><dt>名词</dt><dd><strong>释义</strong></dd><dd>其他内容</dd></dl>"))
    #expect(html.contains("<kbd>⌘</kbd><br>K"))
    #expect(html.contains("<mark>标记</mark> H<sub>2</sub>O x<sup>2</sup> <del>删除</del>"))
    #expect(html.contains("<a href=\"doc.md\">https://example.org</a>"))
    #expect(html.contains("<code>[[示例]]</code>"))
}

@Test func anchorsAndOfflineFallbacksRemainSafe() {
    let html = body("""
    # 一 {#fn-1}
    ## 二 {#fn-1}
    ### 三 {#fn-1-1}

    参考[^1] 和 [文档][file]，`[^1]` 与 [[javascript:alert(1)]]。

    [file]: file.md
    [^1]: 说明

    ```puml
    !include other.puml
    ```
    """)
    #expect(html.components(separatedBy: " id=\"fn-1\"").count == 2)
    #expect(html.contains("href=\"file.md\"") && html.contains("<code>[^1]</code>"))
    #expect(!html.contains("href=\"javascript:") && !html.contains("<figure"))
    #expect(html.contains("!include other.puml"))
    #expect(!render("正文").html.contains("keenRenderUML("))
    #expect(!render("正文").html.contains("hljs.highlightElement("))
}

@Test func localEmbedStaysInsideDocumentFolder() throws {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let folder = root.appendingPathComponent("资料", isDirectory: true)
    try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: root) }
    try "# 概述\n\n不要显示\n\n## 目标\n\n**预览**\n\n![[笔记]]\n\n## 结束\n\n尾部".write(to: folder.appendingPathComponent("笔记.md"), atomically: true, encoding: .utf8)
    let outside = root.appendingPathComponent("outside.md")
    try "外部正文".write(to: outside, atomically: true, encoding: .utf8)
    try fm.createSymbolicLink(at: folder.appendingPathComponent("symlink.md"), withDestinationURL: outside)
    let source = "# 正文\n\n![[笔记#目标]]\n\n![[../outside.md]]\n\n![[symlink.md]]"
    let html = body(source, in: folder)
    #expect(render(source, in: folder).headings.map(\.title) == ["正文"])
    #expect(html.contains("<strong>预览</strong>"))
    #expect(!html.contains("不要显示") && !html.contains("尾部") && !html.contains("外部正文"))
    #expect(html.components(separatedBy: "class=\"md-embed\"").count == 2)
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewBalancesSeveralProseColumnsAndKeepsCompactCounts() async throws {
    let source = """
    | 模块 | 截至最新已对账 | 可继续处理 | 等待来源或业务决定 |
    | --- | --- | --- | --- |
    | 基础配置 | 已完成核对并确认，另外补建六张映射表，已完成五组结构调整。[清单](list.md) | 按上线版本核对实际启用的菜单、路由、权限点和字典覆盖。 | 保持现有版本。 |
    | 组织与主档 | \(String(repeating: "部门 28 / 28，岗位 36 / 36，**人员映射 170 / 217**。", count: 3)) | \(String(repeating: "按原业务编码归集缺失主档。", count: 4)) | \(String(repeating: "需要进一步核对权限范围。", count: 4)) |

    | 模块 | 新表 | 字段 | 显式索引 | 说明 |
    | --- | --- | --- | --- | --- |
    | Flowable | 47 | 629 | 131 | \(String(repeating: "这里是很长的说明。", count: 8)) |
    """
    let view = WKWebView(frame: .init(x: 0, y: 0, width: 1800, height: 900))
    view.loadHTMLString(render(source).html, baseURL: nil)
    for _ in 0..<100 {
        if try await view.evaluateJavaScript("!!window.keenConfigure") as? Bool == true { break }
        try await Task.sleep(for: .milliseconds(50))
    }
    for width in [1800, 720] {
        view.setFrameSize(.init(width: width, height: 900))
        for style in ["swiss", "default"] {
            _ = try await view.evaluateJavaScript("window.keenConfigure('light','\(style)',15,860,false)")
            try await Task.sleep(for: .milliseconds(100))
            let result = try await view.evaluateJavaScript("""
            (() => {
              return Array.from(document.querySelectorAll('th'), cell => cell.offsetWidth)
                  .concat([document.body.scrollWidth, innerWidth]);
            })()
            """) as? [Int]
            let w = try #require(result)
            print("Table widths", style, w)
            try #require(w.count == 11)
            #expect(w[0] >= 195 && w[1] >= 255 && w[2] >= 255 && w[3] >= 350)
            #expect(w[4] >= 195 && w[5...7].allSatisfy { (115...125).contains($0) } && w[8] >= 350)
            #expect(w[9] <= w[10])
            if width == 1800 { #expect(w[1] > w[3] && w[1] >= 450 && w[2] >= 360 && w[3] < 750) }
        }
    }
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewLoadsOfflineDiagramsHighlightAndNoteNavigation() async throws {
    let source = """
    ---
    title: 演示
    ---
    # 阅读
    > [!tip]- 展开
    > 公式 $x$ 和说明[^1]

    ```swift
    let answer = 42
    ```

    ```plantuml
    Alice -> Bob: 你好
    ```

    ```mermaid
    graph LR
    A --> B
    ```

    [^1]: 脚注正文
    """
    let view = WKWebView(frame: .init(x: 0, y: 0, width: 820, height: 720))
    view.loadHTMLString(render(source).html, baseURL: FileManager.default.temporaryDirectory)
    for _ in 0..<120 {
        if try await view.evaluateJavaScript("!!document.querySelector('figure.plantuml img')?.naturalWidth && !!document.querySelector('.mermaid svg')") as? Bool == true { break }
        try await Task.sleep(for: .milliseconds(100))
    }
    _ = try await view.evaluateJavaScript(PageFindScript.source)
    let result = try await view.evaluateJavaScript("""
    (() => {
      const found = window.keenFind('let answer = 42', false).count;
      window.keenFind('', false);
      const d = document.querySelector('details.callout');
      document.querySelector('[role="doc-noteref"]')?.click();
      document.querySelector('[role="doc-backlink"]')?.click();
      const code = document.querySelector('pre .language-swift');
      return {
        search: found === 1,
        note: !!d?.open,
        meta: document.querySelector('.frontmatter dd')?.textContent === '演示',
        code: !!code?.querySelector('.hljs-keyword') && code.textContent.trim() === 'let answer = 42',
        copy: !!code?.parentNode.querySelector('.copy-code'),
        uml: !!document.querySelector('figure.plantuml img')?.naturalWidth,
        math: !!document.querySelector('.katex math'),
        diagram: !!document.querySelector('.mermaid svg')
      };
    })()
    """) as? [String: Bool]
    let checks = try #require(result)
    #expect(checks.values.allSatisfy { $0 }, "\(checks)")
}
