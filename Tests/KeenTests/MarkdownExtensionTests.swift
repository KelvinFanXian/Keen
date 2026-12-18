import Foundation
import Testing
import WebKit
@testable import Keen

private func renderMarkdown(_ source: String) -> RenderedDocument {
    MarkdownRenderer().render(source: source, baseURL: FileManager.default.temporaryDirectory)
}

private func body(_ source: String) -> String {
    let html = renderMarkdown(source).html
    let start = html.range(of: "<main>")!.upperBound
    let end = html.range(of: "</main>")!.lowerBound
    return String(html[start..<end])
}

@Test func rendersGitHubAlertsWithoutChangingOrdinaryQuotes() {
    for name in ["NOTE", "TIP", "IMPORTANT", "WARNING", "CAUTION"] {
        let html = body("> [!\(name)]\n> **中文**内容\n>\n> - [x] 已完成")
        #expect(html.contains("<aside class=\"callout \(name.lowercased())\">"))
        #expect(html.contains("<p><strong>中文</strong>内容</p>"))
        #expect(html.contains("type=\"checkbox\" checked"))
    }
    for example in ["> 引用 [!NOTE]", "> [!UNKNOWN]\n> 内容", "> [!tip]suffix", "> `[!TIP]`", #"> \[!NOTE]"#] {
        #expect(body(example).hasPrefix("<blockquote>"))
    }
}

@Test func rendersFoldableAlertsWithNestedMarkdown() {
    let html = body("""
    > [!tip]- **先思考**
    > [提示](hint.md)
    >
    > > [!warning]+ 参考
    > > 正文
    >
    > | 内容 | 单位 |
    > | --- | --- |
    > | $a^2$ | 米 |
    """)
    #expect(html.hasPrefix("<details class=\"callout tip\"><summary"))
    #expect(html.contains("<strong>先思考</strong></summary>"))
    #expect(html.contains("href=\"hint.md\""))
    #expect(html.contains("<details class=\"callout warning\" open>"))
    #expect(html.contains("<td><span class=\"keen-math\" data-tex=\"a^2\""))
}

@Test func preservesTexBeforeMarkdownConsumesSpecialCharacters() {
    let source = #"""
    # 计算 $x_i$
    中文 \(x_1 + y_2\) 和 $a *b* c$，再看 $`a_i^2`$。

    \[
    \begin{aligned}
    x &= a + b \\
    y &= c
    \end{aligned}
    \]

    > [!NOTE]
    > $$
    > \frac{1}{2}
    > $$

    ## 后文

    ```math
    \sqrt{x}
    ```
    """#
    let document = renderMarkdown(source)
    #expect(document.headings.map(\.title) == ["计算 $x_i$", "后文"])
    #expect(document.headings.map(\.line) == [1, 16])
    let html = body(source)
    #expect(html.components(separatedBy: "data-tex=").count == 8)
    #expect(html.contains(#"data-tex="a *b* c""#))
    #expect(html.contains(#"data-tex="a_i^2""#))
    #expect(html.contains(#"data-tex="\frac{1}{2}""#))
    #expect(html.contains(#"x &amp;= a + b \\"#))
    #expect(html.contains(#"data-tex="\sqrt{x}"#))
    #expect(html.components(separatedBy: "class=\"keen-math math-display\"").count == 4)
}

@Test func keepsCurrencyEscapesExamplesAndPathsLiteral() {
    let source = #"""
    价格 $5 到 $10，\$x\$，$HOME/$USER 以及 $1 和 $2。

    行内 `$x$` 与 [链接](doc$abc$.md)。![图片](img$a$.png)
    双反引号 ``$y$`` 和 ``[!NOTE]``。

    ```markdown
    > [!TIP]
    $$x^2$$
    ```

    <script>const example = '$x$'</script>

    $未完成

    ## 后文
    """#
    let html = body(source)
    #expect(!html.contains("data-tex="))
    #expect(html.contains("doc$abc$.md"))
    #expect(html.contains("<code>$x$</code>"))
    #expect(html.contains("<code>$y$</code>"))
    #expect(html.contains("<code>[!NOTE]</code>"))
    #expect(html.contains("&gt; [!TIP]"))
    #expect(!renderMarkdown(source).html.contains("katex.render("))
    #expect(body("一共 $20，公式 $x^2$ 完整。").contains("data-tex=\"x^2\""))
}

@Test func rechecksMathAfterFileUpdates() {
    let draft = "$$\n\\frac{a}{b}\n"
    #expect(!body(draft).contains("data-tex="))
    #expect(body(draft + "$$\n\n后文").contains("</span></p><p>后文</p>"))
    #expect(body("$$x+y$$\r\n\r\n# 后文").contains("data-tex=\"x+y\""))
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewTypesetsOfflineMathAndKeepsCalloutsIndependent() async throws {
    let source = #"""
    正文 $E=mc^2$。

    > [!tip]- 展开
    > \(\frac{a}{b}\)
    >
    > $$\sum_{i=0}^{100} x_i + y_i + z_i + a_i + b_i + c_i + d_i + e_i + f_i$$

    $\unknownMacro{x}$

    $\href{javascript:alert(1)}{unsafe}$

    ```mermaid
    flowchart LR
    A --> B
    ```
    """#
    let view = WKWebView(frame: .init(x: 0, y: 0, width: 420, height: 680))
    view.loadHTMLString(renderMarkdown(source).html, baseURL: FileManager.default.temporaryDirectory)
    for _ in 0..<100 {
        if try await view.evaluateJavaScript("!!document.querySelector('.mermaid-stage svg')") as? Bool == true { break }
        try await Task.sleep(for: .milliseconds(100))
    }
    let checks = try await view.evaluateJavaScript("""
    (() => {
      const d = document.querySelector('details.callout');
      const closed = !d.open;
      d.querySelector('summary').click();
      const display = d.querySelector('.math-display');
      return {
        toggle: closed && d.open,
        inline: !!document.querySelector('main > p .katex math'),
        fraction: !!d.querySelector('.katex .mfrac'),
        display: !!display.querySelector('.katex-display'),
        overflow: display.scrollWidth > display.clientWidth && document.body.scrollWidth <= innerWidth,
        fallback: !!document.querySelector('.math-error')?.textContent.includes('unknownMacro'),
        noLinks: !document.querySelector('.keen-math a, .keen-math img'),
        local: [...document.styleSheets].every(sheet => !sheet.href),
        diagram: !!document.querySelector('.mermaid-stage svg')
      };
    })()
    """) as? [String:Bool]
    let results = try #require(checks)
    #expect(results.values.allSatisfy { $0 }, "\(results)")
}
