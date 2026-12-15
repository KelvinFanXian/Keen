import Foundation
import Testing
import WebKit
@testable import Keen

@Test func rendersHeadingsAndSourceLines() {
    let source = """
    # Keen

    正文

    ## 阅读体验
    """
    let result = MarkdownRenderer().render(source: source, baseURL: URL(fileURLWithPath: "/tmp"))
    #expect(result.headings.count == 2)
    #expect(result.headings[0].title == "Keen")
    #expect(result.headings[0].line == 1)
    #expect(result.headings[1].line == 5)
    #expect(result.html.contains("id=\"keen\""))
}

@Test func escapesUntrustedHTML() {
    let result = MarkdownRenderer().render(source: "<script>alert('x')</script>", baseURL: URL(fileURLWithPath: "/tmp"))
    #expect(!result.html.contains("<script>alert('x')</script>"))
    #expect(result.html.contains("&lt;script&gt;"))
}

@Test func rendersGFMTableAndTaskList() {
    let source = """
    | 功能 | 状态 |
    | --- | --- |
    | 大纲 | 完成 |

    - [x] 渲染
    - [ ] 搜索
    """
    let result = MarkdownRenderer().render(source: source, baseURL: URL(fileURLWithPath: "/tmp/docs"))
    #expect(result.html.contains("class=\"table-wrap\""))
    #expect(result.html.contains("<table class=\"columns-2\">"))
    #expect(result.html.contains("<ul class=\"task-list\">"))
    #expect(result.html.contains("type=\"checkbox\" checked"))
}

@Test func usesOnlySwissLightReadingStyle() {
    let result = MarkdownRenderer().render(source: "# 阅读", baseURL: URL(fileURLWithPath: "/tmp/docs"))
    #expect(ReadingStyle.allCases == [.swiss])
    #expect(ReadingTheme.allCases == [.light])
    #expect(result.html.contains("data-style='swiss'"))
    #expect(!result.html.contains("data-style='everforest-light'"))
    #expect(result.html.contains("window.keenConfigure=(theme,style,size,width,enableVim)"))
}

@Test func vimReaderCommandsStayInReadOnlyWebView() {
    let result = MarkdownRenderer().render(source: "# 阅读", baseURL: URL(fileURLWithPath: "/tmp/docs"))
    #expect(result.html.contains("if(!vimEnabled || event.defaultPrevented || event.metaKey || event.altKey || event.isComposing) return"))
    #expect(result.html.contains("input,textarea,select,[contenteditable="))
    for command in ["nextFind", "previousFind", "back", "forward", "nextTab", "previousTab"] {
        #expect(result.html.contains("sendVimCommand('\(command)')"))
    }
}

@Test func appliesHistoryWidthsOnlyToMatchingTable() {
    let source = """
    | 时间 | 版本 | 描述 | 作者 | 审核人 |
    | --- | --- | --- | --- | --- |
    | 2026-10-13 15:49:57 | 0.1 | 建档 | 范显 | |

    | 日期 | 编号 | 标题 | 状态 | 记录 |
    | --- | --- | --- | --- | --- |
    | 2026-10-13 | G:B43 | 标题 | 处理中 | 记录.md |
    """
    let result = MarkdownRenderer().render(source: source, baseURL: URL(fileURLWithPath: "/tmp/docs"))
    #expect(result.html.components(separatedBy: "<table class=\"columns-5 history-table\">").count == 2)
    #expect(result.html.contains("class=\"columns-5\"><thead><tr><th>日期</th>"))
    #expect(result.html.contains("html[data-style='swiss'] table.history-table,table.history-table { width:100%; table-layout:auto; }"))
}

@Test func appliesStableWidthsToIssueTable() {
    let source = """
    | 正式编号 | 问题 | 证据 | 状态 |
    | --- | --- | --- | --- |
    | G:B37 | 新增按钮不可见 | 审计命中 | 已修复 |
    """
    let result = MarkdownRenderer().render(source: source, baseURL: URL(fileURLWithPath: "/tmp/docs"))
    #expect(result.html.contains("<table class=\"columns-4 issue-table\">"))
    #expect(result.html.contains("table.issue-table th:nth-child(1)"))
}

@Test func keepsLongDetailTableHeadersReadableWithoutChangingOtherTables() {
    let source = """
    | 模块 | 数量 | 对象与整理口径 |
    | --- | --- | --- |
    | Flowable | 47 张表 | 39 张 act_*、8 张 flw_*。由候选版本生成整批结构，包含依赖的序列及引擎版本记录。 |

    | 对象 | 字段数 | 两套参照均无中文注释的字段 |
    | --- | --- | --- |
    | bpm_cc_record | 15 | id、process_instance_id、process_definition_key、business_key、task_id、tenant_id |

    | 模块 | 新表 | 字段 | 显式索引 | 对象与整理口径 |
    | --- | --- | --- | --- | --- |
    | Flowable | 47 | 629 | 131 | 39 张 act_*、8 张 flw_*。以已演练的同版结构为依据，保留引擎约束和索引。 |

    | 模块 | 数量 | 说明 |
    | --- | --- | --- |
    | 普通 | 1 | 保持原有列宽逻辑 |
    """
    let html = MarkdownRenderer().render(source: source, baseURL: URL(fileURLWithPath: "/tmp/docs")).html
    #expect(html.components(separatedBy: "<table class=\"columns-3 wide-detail-table\" style=\"min-width:680px\">").count == 3)
    #expect(html.contains("<table class=\"columns-5 wide-detail-table\" style=\"min-width:920px\">"))
    #expect(html.contains("<table class=\"columns-3\"><thead><tr><th>模块</th><th>数量</th><th>说明</th>"))
    #expect(html.contains("table.wide-detail-table { width:100%; max-width:none; table-layout:fixed; }"))
    #expect(html.contains("table.wide-detail-table th:nth-child(1),table.wide-detail-table td:nth-child(1) { width:200px; overflow-wrap:break-word; word-break:normal; }"))
    #expect(html.contains("table.wide-detail-table th:not(:first-child):not(:last-child),table.wide-detail-table td:not(:first-child):not(:last-child) { width:120px; overflow-wrap:break-word; word-break:normal; }"))
    #expect(html.contains("html[data-style='swiss'] table.history-table,table.history-table { width:100%; table-layout:auto; }"))
    #expect(html.contains("html[data-style='swiss'] table.issue-table,table.issue-table { width:100%; table-layout:fixed; }"))
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewKeepsLongDetailColumnsReadable() async throws {
    let source = """
    | 模块 | 数量 | 对象与整理口径 |
    | --- | --- | --- |
    | Flowable | 47 张表 | 39 张 act_*、8 张 flw_*。由候选版本生成整批结构，包含依赖的序列及引擎版本记录。 |
    """
    let html = MarkdownRenderer().render(source: source, baseURL: FileManager.default.temporaryDirectory).html
    let webView = WKWebView(frame: .init(x: 0, y: 0, width: 800, height: 500))
    webView.loadHTMLString(html, baseURL: FileManager.default.temporaryDirectory)

    var widths: [Double]?
    for _ in 0..<60 {
        widths = try? await webView.evaluateJavaScript("""
        (() => {
          if (!window.keenConfigure) return null;
          window.keenConfigure('light', 'swiss', 15, 860, false);
          return [...document.querySelectorAll('table.wide-detail-table th')]
            .map(cell => cell.getBoundingClientRect().width);
        })()
        """) as? [Double]
        if widths?.count == 3 { break }
        try await Task.sleep(for: .milliseconds(50))
    }
    #expect(widths?.count == 3)
    #expect((widths?[0] ?? 0) >= 195)
    #expect((widths?[1] ?? 0) >= 115)
    #expect((widths?[2] ?? 0) >= 300)
}

@Test func rendersRemoteImagesAndBlocksUnsafeSources() {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let images = directory.appendingPathComponent("images", isDirectory: true)
    try? FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    try? Data([0x89, 0x50, 0x4e, 0x47]).write(to: images.appendingPathComponent("diagram.png"))
    let source = """
    ![remote](https://example.com/a.png)
    ![insecure](http://example.com/b.png)
    ![scheme-relative](//example.com/c.png)
    ![script](javascript:alert(1))
    ![file](file:///tmp/private.png)
    ![traverse](../secret.png)
    ![local](images/diagram.png)
    """
    let result = MarkdownRenderer().render(source: source, baseURL: directory)
    #expect(result.html.contains("src=\"https://example.com/a.png\" alt=\"remote\" data-remote-image"))
    #expect(result.html.contains("src=\"http://example.com/b.png\" alt=\"insecure\" data-remote-image"))
    #expect(result.html.contains("src=\"https://example.com/c.png\" alt=\"scheme-relative\" data-remote-image"))
    #expect(!result.html.contains("src=\"javascript:"))
    #expect(!result.html.contains("src=\"file:"))
    #expect(!result.html.contains("src=\"../secret.png"))
    #expect(result.html.contains("src=\"keen-local-image:"))
    #expect(result.html.contains("images/diagram.png"))
    #expect(result.html.contains("img.addEventListener('error',showFailure"))
    #expect(result.html.contains("fallback.append(link)"))
}

@Test func loadsChineseNamedImagesOnlyInsideDocumentDirectory() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let images = directory.appendingPathComponent("prd", isDirectory: true)
    try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }

    let image = images.appendingPathComponent("01-在线打码新增页.png")
    try Data([0x89, 0x50, 0x4e, 0x47]).write(to: image)
    let resourceURL = try #require(LocalImageResource.url(for: "./prd/01-在线打码新增页.png", relativeTo: directory))
    #expect(LocalImageResource.fileURL(for: resourceURL, inside: directory) == image)
    #expect(LocalImageResource.url(for: "../outside.png", relativeTo: directory) == nil)
    #expect(LocalImageResource.url(for: "https://example.com/a.png", relativeTo: directory) == nil)
    #expect(LocalImageResource.fileURL(for: resourceURL, inside: directory.appendingPathComponent("other")) == nil)
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewLoadsLocalImageResource() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let image = directory.appendingPathComponent("图片.png")
    let png = try #require(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScL/nwAAAABJRU5ErkJggg=="))
    try png.write(to: image)
    let resourceURL = try #require(LocalImageResource.url(for: "图片.png", relativeTo: directory))

    let configuration = WKWebViewConfiguration()
    configuration.setURLSchemeHandler(LocalImageSchemeHandler(directory: directory), forURLScheme: LocalImageResource.scheme)
    let webView = WKWebView(frame: .init(x: 0, y: 0, width: 100, height: 100), configuration: configuration)
    webView.loadHTMLString("<img src=\"\(resourceURL.absoluteString)\">", baseURL: directory)
    var width = 0
    for _ in 0..<50 {
        try await Task.sleep(for: .milliseconds(100))
        width = (try? await webView.evaluateJavaScript("document.images[0]?.naturalWidth") as? Int) ?? 0
        if width > 0 { break }
    }
    #expect(width == 1)
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewLoadsRemoteImage() async throws {
    let remoteURL = "https://oss-kelvinvan.oss-cn-chengdu.aliyuncs.com/img/image-20220802173323332.png"
    let document = MarkdownRenderer().render(source: "![远程图片](\(remoteURL))", baseURL: FileManager.default.temporaryDirectory)
    let webView = WKWebView(frame: .init(x: 0, y: 0, width: 100, height: 100))
    webView.loadHTMLString(document.html, baseURL: FileManager.default.temporaryDirectory)
    var width = 0
    for _ in 0..<100 {
        try await Task.sleep(for: .milliseconds(100))
        width = (try? await webView.evaluateJavaScript("document.images[0]?.naturalWidth") as? Int) ?? 0
        if width > 0 { break }
    }
    #expect(width > 0)
}

private final class LocalLinkMessageRecorder: NSObject, WKScriptMessageHandler {
    var message: [String: Any]?

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        self.message = message.body as? [String: Any]
    }
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewPostsRelativeMarkdownLinkClick() async throws {
    let recorder = LocalLinkMessageRecorder()
    let configuration = WKWebViewConfiguration()
    configuration.userContentController.add(recorder, name: "keen")
    let webView = WKWebView(frame: .init(x: 0, y: 0, width: 300, height: 200), configuration: configuration)
    let directory = FileManager.default.temporaryDirectory
    let destination = "../release/云表低代码平台快照迁移范围与冗余裁剪.md"
    let rendered = MarkdownRenderer().render(source: "[快照迁移](\(destination))", baseURL: directory)
    webView.loadHTMLString(rendered.html, baseURL: directory)
    var loadedHref: String?
    for _ in 0..<50 {
        loadedHref = try? await webView.evaluateJavaScript("document.querySelector('a')?.getAttribute('href')") as? String
        if loadedHref == destination { break }
        try await Task.sleep(for: .milliseconds(100))
    }
    #expect(loadedHref == destination)
    _ = try await webView.evaluateJavaScript("document.querySelector('a')?.click()")
    for _ in 0..<50 where recorder.message == nil {
        try await Task.sleep(for: .milliseconds(100))
    }
    #expect(recorder.message?["type"] as? String == "localLink")
    #expect(recorder.message?["href"] as? String == destination)
}

@Test func loadsMermaidOnlyWhenNeeded() {
    let plain = MarkdownRenderer().render(source: "```swift\nprint(1)\n```", baseURL: URL(fileURLWithPath: "/tmp/docs"))
    #expect(!plain.html.contains("globalThis[\"mermaid\"]"))
    #expect(!plain.html.contains("<section class=\"mermaid-shell\""))

    let diagram = MarkdownRenderer().render(source: "```mermaid\nflowchart TD\nA --> B\n```", baseURL: URL(fileURLWithPath: "/tmp/docs"))
    #expect(diagram.html.contains("globalThis[\"mermaid\"]"))
    #expect(diagram.html.contains("class=\"mermaid-shell\""))
    #expect(diagram.html.contains("securityLevel: 'strict'"))
    #expect(diagram.html.contains("keenMermaidZoom"))
    #expect(diagram.html.contains("svg.viewBox?.baseVal"))
    #expect(diagram.html.contains("Math.min(1, (viewport.clientWidth - 8) / naturalWidth)"))
    #expect(diagram.html.contains("(viewport.clientWidth - scaledWidth) / 2"))
    #expect(diagram.html.contains("nodeSpacing: 28"))
    #expect(diagram.html.contains("rankSpacing: 34"))
    #expect(diagram.html.contains("wrappingWidth: 280"))
    #expect(diagram.html.contains("minNodeWidth: 240"))
    #expect(diagram.html.contains(".mermaid .nodeLabel { line-break:strict; word-break:normal; }"))
    #expect(diagram.html.contains(".mermaid .nodeLabel p { display:inline-block; max-width:100%; text-align:left; }"))
    #expect(diagram.html.contains("layout: 'elk'"))
    #expect(diagram.html.contains("curve: 'rounded'"))
    #expect(diagram.html.contains(".mermaid .node rect { rx:12px; ry:12px; }"))
    #expect(diagram.html.contains("svg.style.width = `${width}px`"))
    #expect(!diagram.html.contains("scale(${stage.dataset.scale"))
}

@Test func fitsAllMermaidDiagramsInOneDocument() {
    let source = """
    ```mermaid
    flowchart TD
    A --> B
    ```

    ```mermaid
    flowchart LR
    C --> D
    ```
    """
    let html = MarkdownRenderer().render(source: source, baseURL: URL(fileURLWithPath: "/tmp/docs")).html
    #expect(html.components(separatedBy: "class=\"mermaid-shell\"").count == 3)
    #expect(html.contains("document.fullscreenElement ? fitScreen() : shells.forEach(fit)"))
    #expect(html.components(separatedBy: "class=\"mermaid-fullscreen\"").count == 3)
    #expect(html.components(separatedBy: "onclick=\"keenMermaidFit()\"").count == 3)
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func readerColumnResizeDoesNotShrinkFullscreenWebView() {
    let webView = ReaderWebView(readerConfiguration: WKWebViewConfiguration())
    let column: MarkdownWebView.NSViewType = ReaderContainer(webView: webView)
    column.setFrameSize(.init(width: 1170, height: 1012))
    #expect(webView.frame == column.bounds)

    // Model WebKit's placeholder swap without opening a window or taking focus.
    let placeholder = NSView(frame: column.bounds)
    placeholder.autoresizingMask = [.width, .height]
    column.replaceSubview(webView, with: placeholder)
    let screen = NSView(frame: .init(x: 0, y: 0, width: 1920, height: 1080))
    screen.addSubview(webView)
    webView.frame = screen.bounds
    column.setFrameSize(.init(width: 1150, height: 1012))
    column.layoutSubtreeIfNeeded()
    #expect(column.webView === webView)
    #expect(webView.frame == screen.bounds)
    #expect(placeholder.frame == column.bounds)

    webView.removeFromSuperview()
    webView.frame = placeholder.frame
    column.replaceSubview(placeholder, with: webView)
    column.setFrameSize(.init(width: 960, height: 720))
    #expect(webView.frame == column.bounds)
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewZoomsOnlyTheFullscreenDiagram() async throws {
    let view = ReaderWebView(readerConfiguration: WKWebViewConfiguration())
    view.frame = .init(x: 0, y: 0, width: 760, height: 480)
    #expect(view.configuration.preferences.isElementFullscreenEnabled)
    let source = """
    ```mermaid
    flowchart TD
    A[产品基础数据已入库] --> B[车间 15 · 线别 20]
    A --> C[质检分类和方案待建]
    B --> D[工段 30、工序 322 已入库]
    C --> D
    ```

    ```mermaid
    flowchart LR
    X --> Y
    ```
    """
    let base = FileManager.default.temporaryDirectory
    // Offscreen WKWebView rejects system fullscreen. Substitute only the window transition.
    let html = MarkdownRenderer().render(source: source, baseURL: base).html
        .replacingOccurrences(of: ".mermaid-shell:fullscreen", with: ".mermaid-shell.test-screen")
    view.loadHTMLString(html, baseURL: base)
    for _ in 0..<100 {
        if (try? await view.evaluateJavaScript("document.querySelectorAll('.mermaid-stage svg').length") as? Int) == 2 { break }
        try await Task.sleep(for: .milliseconds(100))
    }
    let checks = try await view.evaluateJavaScript("""
      (() => {
        let current = null;
        Object.defineProperty(document, 'fullscreenElement', {get: () => current});
        const change = shell => {
          if (current) current.classList.remove('test-screen');
          current = shell;
          if (current) current.classList.add('test-screen');
          document.dispatchEvent(new Event('fullscreenchange'));
        };
        const style = document.createElement('style');
        style.textContent = '.mermaid-shell.test-screen { position:fixed; inset:0; z-index:10; }';
        document.head.appendChild(style);
        keenConfigure('light', 'swiss', 15, 860, true);
        keenMermaidFit();
        const [first, other] = document.querySelectorAll('.mermaid-shell');
        first.requestFullscreen = async () => change(first);
        document.exitFullscreen = async () => change(null);
        const stage = first.querySelector('.mermaid-stage'), viewport = first.querySelector('.mermaid-viewport');
        const state = () => JSON.stringify([...document.querySelectorAll('.mermaid-stage')].map(s => s.dataset));
        const baseline = state();
        const vimScroll = () => !document.dispatchEvent(new KeyboardEvent('keydown', {key:'j', cancelable:true}));
        other.querySelector('[title="放大"]').click();
        window.scrollTo(0, 60);
        const initial = state(), initialY = scrollY;
        first.querySelector('.mermaid-fullscreen').click();
        const blocked = !vimScroll();
        const before = stage.getBoundingClientRect();
        const x = before.left + before.width * .55, y = before.top + before.height * .55;
        const fits = before.width <= viewport.clientWidth && before.height <= viewport.clientHeight;
        keenDiagramGesture(x, y, 4);
        const after = stage.getBoundingClientRect();
        const anchored = Math.abs(after.left + after.width * .55 - x) < 2 &&
                         Math.abs(after.top + after.height * .55 - y) < 2;
        const panned = viewport.scrollTop > 0 && viewport.scrollLeft > 0;
        keenDiagramGesture(x, y, null);
        const reset = Math.abs(stage.getBoundingClientRect().width - before.width) < 1;
        keenDiagramGesture(x, y, null);
        const zoomed = stage.getBoundingClientRect().width > before.width;
        first.querySelector('.mermaid-fit').click();
        const refit = Math.abs(stage.getBoundingClientRect().width - before.width) < 1;
        first.querySelector('.mermaid-fullscreen').click();
        const restored = !current && initialY > 0 && scrollY === initialY && state() === initial;
        keenMermaidFit();
        const allFit = state() !== initial && state() === baseline;
        const vimRestored = blocked && vimScroll();
        return {fits, anchored, panned, reset, zoomed, refit, restored, allFit, vimRestored};
      })()
    """) as? [String: Bool]
    let results = try #require(checks)
    #expect(results.values.allSatisfy { $0 }, "\(results)")
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewFitsMermaidWithoutScalingTheWholeStage() async throws {
    let source = """
    ```mermaid
    flowchart TD
    A["目标 DDL、菜单、字典<br/>基础已导入，差异待复核"] --> B["产品基础数据已入库<br/>产品 278,531 · 分类 92<br/>单位 40 · 来料供应商 3,151"]
    A --> C["四川组织已建档<br/>部门 28 · 岗位 36 · 职位 49"]
    B --> D["质检分类和方案待建<br/>分类 0 · 方案 0"]
    B --> E["生产主档已入库<br/>车间 15 · 线别 20 · 班组 7"]
    F["质检抽样标准已入库<br/>105 条"] --> G["来料检验单与报告待迁<br/>检验单 0 · 报告 0"]
    D --> G
    E --> H["工段 30、工序 322 已入库<br/>工段工序编排 79 / 630"]
    H --> I["标准产能已试迁<br/>当前值 5 条 · 来源汇报 3 张"]
    H --> J["手工任务已试迁 2 张<br/>ERP 任务和历史底数待迁"]
    C --> K["人员映射与任职<br/>168 人已映射及回填部门<br/>154 人已回填职位"]
    I --> L["生产汇报累计已离线复算<br/>wjuat 汇报和底数均为 0"]
    J --> L
    J --> M["异常联络、工时、维修<br/>三类主单均为 0"]
    H --> M
    K --> M
    K --> N["表单字段与温江审批模板<br/>字段定义 0 · 已部署流程定义 0"]
    G --> O["历史审批与在途处置待办<br/>wjuat 历史流程及运行实例均为 0"]
    L --> O
    M --> O
    N --> O
    ```
    """
    let document = MarkdownRenderer().render(source: source, baseURL: FileManager.default.temporaryDirectory)
    let webView = WKWebView(frame: .init(x: 0, y: 0, width: 640, height: 600))
    webView.loadHTMLString(document.html, baseURL: FileManager.default.temporaryDirectory)

    var measurements: [String: Any]?
    for _ in 0..<100 {
        measurements = try? await webView.evaluateJavaScript("""
        (() => {
          const stage = document.querySelector('.mermaid-stage');
          const svg = stage?.querySelector('svg');
          if (!svg) return null;
          if (!stage.dataset.naturalWidth) window.keenMermaidFit();
          const multiline = [...svg.querySelectorAll('.nodeLabel p')].find(label => label.querySelector('br'));
          return {
            naturalWidth: Number(stage.dataset.naturalWidth),
            nodeCount: svg.querySelectorAll('.node').length,
            paragraphAlign: multiline && getComputedStyle(multiline).textAlign,
            blockDisplay: multiline && getComputedStyle(multiline).display,
            containerAlign: multiline && getComputedStyle(multiline.closest('foreignObject').firstElementChild).textAlign,
            scale: Number(stage.dataset.scale),
            svgWidth: svg.getBoundingClientRect().width,
            stageWidth: stage.getBoundingClientRect().width,
            transform: getComputedStyle(stage).transform,
            viewportWidth: document.querySelector('.mermaid-viewport').clientWidth
          };
        })()
        """) as? [String: Any]
        if measurements != nil { break }
        try await Task.sleep(for: .milliseconds(100))
    }
    let result = try #require(measurements)
    let naturalWidth = try #require(result["naturalWidth"] as? Double)
    let nodeCount = try #require(result["nodeCount"] as? Int)
    let scale = try #require(result["scale"] as? Double)
    let svgWidth = try #require(result["svgWidth"] as? Double)
    let stageWidth = try #require(result["stageWidth"] as? Double)
    let viewportWidth = try #require(result["viewportWidth"] as? Int)
    #expect(nodeCount == 15)
    #expect(result["paragraphAlign"] as? String == "left")
    #expect(result["blockDisplay"] as? String == "inline-block")
    #expect(result["containerAlign"] as? String == "center")
    #expect(naturalWidth > 0)
    #expect(scale > 0 && scale <= 1)
    #expect(abs(svgWidth - naturalWidth * scale) < 2)
    #expect(abs(stageWidth - svgWidth) < 2)
    #expect(svgWidth <= Double(viewportWidth))
    #expect((result["transform"] as? String)?.hasPrefix("matrix(1, 0, 0, 1,") == true)
}

@Test func resolvesMarkdownLinksAndAnchors() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }

    let chinese = root.appendingPathComponent("标准产能汇报表人工复测手册.md")
    try Data("# 复测手册".utf8).write(to: chinese)
    let encoded = URL(string: chinese.absoluteString + "#移动端复测")!
    let target = try #require(DocumentLinkResolver.resolve(encoded))
    #expect(target.fileURL == chinese)
    #expect(target.headingID == "移动端复测")

    let percent = URL(string: chinese.absoluteString + "#50%25%20%E5%AE%8C%E6%88%90")!
    #expect(DocumentLinkResolver.resolve(percent)?.headingID == "50% 完成")

    let extensionless = root.appendingPathComponent("标准产能汇报表人工复测手册")
    #expect(DocumentLinkResolver.resolve(extensionless)?.fileURL == chinese)
}

@Test func resolvesRelativeChineseMarkdownLinks() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let sourceDirectory = root.appendingPathComponent("云表低代码平台数据与迁移", isDirectory: true)
    let targetDirectory = root.appendingPathComponent("release", isDirectory: true)
    let bracketDirectory = root.appendingPathComponent("[pe]模块-生产执行", isDirectory: true)
    try FileManager.default.createDirectory(at: sourceDirectory, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: targetDirectory, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: bracketDirectory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }

    let source = sourceDirectory.appendingPathComponent("03-wjuat历史数据迁移方案.md")
    let target = targetDirectory.appendingPathComponent("云表低代码平台快照迁移范围与冗余裁剪.md")
    let bracketTarget = bracketDirectory.appendingPathComponent("03-决策记录.md")
    try Data("# 来源".utf8).write(to: source)
    try Data("# 目标".utf8).write(to: target)
    try Data("# 决策".utf8).write(to: bracketTarget)

    let destination = "../release/云表低代码平台快照迁移范围与冗余裁剪.md"
    #expect(DocumentLinkResolver.resolve(destination, relativeTo: source)?.fileURL == target)
    let rendered = MarkdownRenderer().render(source: "[快照迁移](\(destination))", baseURL: sourceDirectory)
    #expect(rendered.html.contains("href=\"\(destination)\""))
    #expect(rendered.html.contains("type:'localLink',href"))
    let bracketDestination = "../[pe]模块-生产执行/03-决策记录.md"
    #expect(DocumentLinkResolver.resolve(bracketDestination, relativeTo: source)?.fileURL == bracketTarget)
    let bracketRendered = MarkdownRenderer().render(source: "[决策记录](\(bracketDestination))", baseURL: sourceDirectory)
    #expect(bracketRendered.html.contains("href=\"\(bracketDestination)\""))
}

@Test func rendersInDocumentAnchorNavigation() {
    let source = """
    [跳转](#阅读体验)

    ## 阅读体验

    [返回](#阅读体验)
    """
    let result = MarkdownRenderer().render(source: source, baseURL: URL(fileURLWithPath: "/tmp/docs"))
    #expect(result.headings.first?.id == "阅读体验")
    #expect(result.html.contains("href=\"#阅读体验\""))
    #expect(result.html.contains("if(href.startsWith('#'))"))
    #expect(result.html.contains("target.scrollIntoView({behavior:'auto',block:'start'})"))
}


