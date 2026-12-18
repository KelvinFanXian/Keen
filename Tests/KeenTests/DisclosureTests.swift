import Foundation
import Testing
import WebKit
@testable import Keen

private let exercise = """
<details>
<summary>换场景练习 · 11</summary>

问题与[提示](hint.md)

<details>
<summary>作答后对照</summary>

## 参考答案

**改变一个条件** 看看结果。

| 项目 | 状态 |
| --- | --- |
| 中文 | 正常 |

```html
</details>
```

</details>
</details>

## 下一节
"""

@Test func pairsNestedDisclosuresAcrossMarkdownBlocks() {
    let document = MarkdownRenderer().render(source: exercise, baseURL: FileManager.default.temporaryDirectory)
    let html = document.html
    #expect(html.contains("<details><summary>换场景练习 · 11</summary><p>问题与<a href=\"hint.md\">提示</a></p>"))
    #expect(html.contains("<details><summary>作答后对照</summary><h2"))
    #expect(html.contains("<strong>改变一个条件</strong>"))
    #expect(html.contains("<td>中文</td>"))
    #expect(html.contains("&lt;/details&gt;"))
    #expect(html.contains("</details></details><h2"))
    #expect(document.headings.map(\.line) == [9, 24])
}

@Test func reparsesDisclosureAsTheFileIsCompleted() {
    let renderer = MarkdownRenderer()
    let base = FileManager.default.temporaryDirectory
    let draft = "<details>\n<summary>练习</summary>\n\n**正在写入**\n\n"
    for suffix in ["", "</detai"] {
        let html = renderer.render(source: draft + suffix, baseURL: base).html
        #expect(!html.contains("<details>"))
        #expect(html.contains("<strong>正在写入</strong>"))
    }
    let complete = renderer.render(source: draft + "</details>\n\n下一题", baseURL: base)
    #expect(complete.html.contains("<details><summary>练习</summary>"))
    #expect(complete.html.contains("</details><p>下一题</p>"))
}

@Test func preservesMarkdownExamplesAlongsideRenderedContent() {
    let source = """
    <details><summary>文档示例</summary>

    ```markdown
    <details><summary>示例标题</summary>

    | 示例列 | 状态 |
    | --- | --- |
    | 代码 | 原样 |

    </details>
    ```

    | 实际列 | 状态 |
    | --- | --- |
    | [任务](任务.md) | 完成 |

    - [x] 已核对

    </details>
    """
    let html = MarkdownRenderer().render(source: source, baseURL: FileManager.default.temporaryDirectory).html
    #expect(html.contains("<code class=\"language-markdown\">&lt;details&gt;"))
    #expect(html.contains("| 示例列 | 状态 |"))
    #expect(html.components(separatedBy: "<table ").count == 2)
    #expect(html.contains("<th>实际列</th>"))
    #expect(html.contains("href=\"任务.md\""))
    #expect(html.contains("type=\"checkbox\" checked"))
    #expect(html.components(separatedBy: "</details>").count == 2)
}

@Test func supportsOpenSeparateAndCompactDisclosures() {
    let source = """
    > <DETAILS OPEN="open">
    >
    > <summary>步骤 A & B</summary>
    >
    > - 第一项
    >
    > </details>

    <details open><summary>提示</summary>正文</details>
    """
    let html = MarkdownRenderer().render(source: source, baseURL: FileManager.default.temporaryDirectory).html
    #expect(html.contains("<blockquote><details open><summary>步骤 A &amp; B</summary><ul>"))
    #expect(html.contains("</details></blockquote>"))
    #expect(html.contains("<details open><summary>提示</summary>正文</details>"))
}

@Test func leavesLiteralUnsafeAndUnbalancedDisclosuresInert() {
    let source = """
    `<details>` 与 `</details>`

        <details><summary>缩进示例</summary></details>

    <!-- <details><summary>注释</summary></details> -->

    <details ontoggle="alert(1)"><summary>事件</summary></details>

    <details><summary><img src=x onerror="alert(1)"></summary></details>

    <script>const tag = "<details></details>"</script>

    </details>

    > <details><summary>引用内未闭合</summary>

    </details>

    <details><summary>未闭合</summary>

    **后文仍可读**
    """
    let html = MarkdownRenderer().render(source: source, baseURL: FileManager.default.temporaryDirectory).html
    #expect(!html.contains("<details"))
    #expect(!html.contains("<summary>"))
    #expect(!html.contains("</details>"))
    #expect(html.contains("&lt;details ontoggle="))
    #expect(html.contains("&lt;img src=x"))
    #expect(html.contains("<strong>后文仍可读</strong>"))
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewOpensOnlyTheRequestedDisclosure() async throws {
    let view = WKWebView(frame: .init(x: 0, y: 0, width: 900, height: 600))
    let base = FileManager.default.temporaryDirectory
    let source = exercise.replacingOccurrences(of: "```html\n</details>", with: "```mermaid\nflowchart LR\nA --> B")
    view.loadHTMLString(MarkdownRenderer().render(source: source, baseURL: base).html, baseURL: base)
    for _ in 0..<100 {
        if try await view.evaluateJavaScript("!!window.keenMermaidFit") as? Bool == true { break }
        try await Task.sleep(for: .milliseconds(100))
    }
    _ = try await view.evaluateJavaScript(PageFindScript.source)
    let checks = try await view.evaluateJavaScript("""
    (() => {
      const [outer, inner] = document.querySelectorAll('details');
      const result = [!outer.open && !inner.open && !document.querySelector('.mermaid svg')];
      outer.querySelector('summary').click();
      result.push(outer.open && !inner.open && inner.offsetHeight <= inner.querySelector('summary').offsetHeight + 3);
      outer.open = false;
      window.keenFind('作答后对照', false);
      result.push(outer.open && !inner.open);
      window.keenFind('改变一个条件', false);
      result.push(outer.open && inner.open && inner.querySelector('p').offsetHeight > 0);
      outer.open = inner.open = false;
      window.keenScrollTo('参考答案');
      result.push(outer.open && inner.open);
      return result;
    })()
    """) as? [Bool]
    #expect(checks == [true, true, true, true, true])
    for _ in 0..<100 {
        if try await view.evaluateJavaScript("!!document.querySelector('.mermaid svg')") as? Bool == true { break }
        try await Task.sleep(for: .milliseconds(100))
    }
    let fitted = try await view.evaluateJavaScript("""
    window.keenMermaidFit();
    document.querySelectorAll('.mermaid svg').length === 1 && Number(document.querySelector('.mermaid-stage').dataset.naturalWidth) > 0
    """) as? Bool
    #expect(fitted == true)
}
