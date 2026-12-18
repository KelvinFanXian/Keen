# Keen 架构说明

> 维护人：范显  
> 最后更新：2026-12-18

## 一页结论

Keen 使用 SwiftUI 构建窗口与三栏布局，AppKit 提供文件面板、剪贴板和 Finder 集成，Apple `swift-markdown` 生成 AST，受控的 `WKWebView` 负责高质量只读排版。应用只保留一个当前阅读 WebView，不为每个标签长期持有独立实例。

## 模块

```text
KeenApp
└── WorkspaceStore
    ├── ExplorerView / FileNode
    ├── TabBarView
    ├── MarkdownRenderer
    │   └── swift-markdown AST → 安全 HTML
    ├── MarkdownWebView
    │   └── HTML/CSS + 章节观察桥接
    ├── OutlineView
    └── FileWatcher
```

## 数据流

1. 文件选择器、文件树、拖放或 Finder Open With 提供 URL。
2. `WorkspaceStore` 读取 UTF-8 源文档并交给 `MarkdownRenderer`。
3. `MarkdownBlocks` 在保留行数的副本中处理文件头、脚注定义和三冒号容器。`MarkdownInlines` 从语法树限定的原文范围识别 TeX、脚注引用、双链与行内标记，跳过代码、显式链接和 HTML 标签。仅在命中后重解析占位副本，标题仍指向原始行号。
4. `MarkdownWebView` 以文档目录为基准加载 HTML，解析相对图片。
5. JavaScript 负责章节观察、平滑跳转、排版配置、代码复制和本地图表、公式渲染。
6. `WKScriptMessageHandler` 将当前章节回传给 SwiftUI 大纲。
7. `FileWatcher` 接收文件与已显示目录的文件系统事件，防抖后触发重新读取、目录缓存失效和渲染；删除当前文件时同步关闭失效标签。

## 安全边界

- 只在同一 Markdown 容器的 HTML 块间配对 `<details>` 和 `</details>`，按白名单生成原生折叠区、布尔属性 `open` 和纯文本 `<summary>`。标题、非白名单 HTML 和未配对标签均转义，不直接注入 DOM。代码示例不参与配对。
- 折叠区正文与标签之间留空行时，正文沿用原 Markdown 语法树，保留标题行号、表格和链接。跳转及查找按需展开祖先，折叠内的 Mermaid 在可见时才渲染。
- 本地图片和嵌入的 Markdown 校验真实路径，限制在当前文档目录内。远程图片沿用 HTTP(S) 加载及失败回退。文档片段只展开一层，单文件上限 1 MiB，每页最多八个。
- YAML 仅在独立 JavaScriptCore 上下文内交给随包脚本解析，字段按纯文本转义。代码高亮与 PlantUML 资源按需载入。PlantUML 使用本地引擎和图片元素，禁用外部文件与标准库下载，保留源码。
- 行内 HTML 只转换无属性的换行和配对键帽，其他内容保持转义。
- 链接点击由 `WKNavigationDelegate` 接管；仅 Markdown 本地链接在 Keen 打开，HTTP(S)/mailto 交给系统。
- WebKit 使用非持久化数据存储。
- 当前内置 JavaScript 是应用可信资源；文档不能注入脚本。
- Mermaid 12.3.0 随 App 本地打包，仅在文档包含 `mermaid` 代码块时读入页面；流程图使用内置 ELK 布局与圆角连线，并固定使用 `securityLevel: strict`。

图表布局在 `diagram-layout.js` 中处理。Markdown 围栏仍由 swift-markdown 读取，Keen 从 Mermaid 的 `getDiagramFromText` 获取节点与关系，只对渲染副本添加 ELK 参数。每张图单独配置，在同一页面串行解析和绘制，避免展开折叠块时共享配置相互影响。预处理失败或试排失败时使用原图重试。升级 Mermaid 时应重新验证 `db.getData()` 中的基数、字段、别名和箭头类型，以及实际 SVG 坐标。

仅对 Mermaid 生成的 ER 图运行 `diagram-relations.js`。按路径和标签的 `data-id` 关联两端实体，不能用重复的字段名推断端点。读取 ELK 路径的 `data-points`，在表格间的空白区绘制三次贝塞尔曲线，行内保留原通道。随路径移动标签和表格，更新 SVG 的 viewBox 后再测量适应比例。分组、非单调路线和缺少几何数据的图保留原走线。Mermaid 升级时同时核对这些 SVG 属性及标记方向。

## 当前技术债务

- Security-Scoped Bookmark 尚未持久化。
- 文件原子替换后的监听重建仍需压力测试。
- 阅读位置恢复目前以章节为主，段落标识与相对偏移算法未完成。
- 文档片段预览随主文档重新渲染更新，尚未独立监听被嵌入文件。
