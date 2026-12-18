---
title: Keen 的 Markdown 兼容性检查
tags: [阅读, 排版, 回归验证]
---

# Keen 的 Markdown 兼容性检查

2026-12-18 · 解析基线为 [swift-markdown 0.9.0](https://github.com/swiftlang/swift-markdown/releases/tag/0.9.0) 与 swift-cmark 0.9.0。

## 可直接在 Keen 中查看的示例

> [!NOTE]
> 行内公式 $E=mc^2$ 和 \(\sqrt{a^2+b^2}\) 可以与中文混排。

> [!TIP]- 展开查看推导
> 先求和，再除以样本数。
>
> $$
> \bar{x}=\frac{1}{n}\sum_{i=1}^{n}x_i
> $$

> [!IMPORTANT]
> 计算前先检查 **样本数**，确保 $n>0$。

> [!WARNING]
> 数据缺失时，分母也需要相应调整。

> [!CAUTION]
> 不要把缺失值当作零。

## 检查范围

抽查领域术语库 `domains` 下 48 份实际文档，比较改动前后 `<main>` 内的 HTML。48 份均一致，包含 410 个标题、177 个 Mermaid 图块、89 个折叠块、63 个表格、44 个图片元素和 1,255 个链接。该对比检查正文结构，无法证明所有屏幕布局都一致。

样本未检出 Callout 和数学公式。另用 21 组独立语法示例检查解析结果，再用离屏 WebKit 验证渲染与交互。这里的缺口是示例中可复现的阅读器行为，不代表每一项都出现在用户文件中。

## 已支持与边界

| 类别 | 实测表现 |
| --- | --- |
| 提示块 | GitHub 的 NOTE、TIP、IMPORTANT、WARNING、CAUTION 支持中文默认标题。兼容 info、hint、success、check、question、danger、error、example、bug。支持自定义标题、嵌套、`+` 默认展开、`-` 默认收起。未识别标记保留为普通引用。 |
| 行内与块级数学 | 行内支持 `$x$` 和 `\(x\)`，也支持 GitHub 在美元符号内包单反引号的写法。块级支持 `$$…$$`、`\[…\]` 及 `math` 围栏。`tex`、`latex` 保留为源码示例。 |
| 安全与降级 | 仅对已识别的公式加载本地 KaTeX。单式最多 8192 个 UTF-8 字节，限制宏展开和自定义尺寸。无效表达式保留原文。公式以段落、标题或单元格为范围，不跨独立 Markdown 块配对。价格和 Shell 变量存在歧义时可用行内代码或转义美元符号。 |
| 常见技术文档 | 标题、引文、删除线、表格、任务列表、显式和引用式链接、代码、Mermaid 与嵌套折叠均有专用处理。双反引号包裹的示例按代码显示。 |

## 本轮补充与使用边界

| 类别 | 支持范围 |
| --- | --- |
| 文件头 | 首行 `---`，以独立的 `---` 或 `...` 结束。有效 YAML 映射显示为可折叠的文档属性，列表和嵌套对象用紧凑格式展示。只处理前 1024 行、64 KiB 以内的文件头。未闭合或解析失败沿用普通 Markdown。 |
| 脚注 | `[^编号]` 与独立行的 `[^编号]: 说明` 配对，按首次引用编号，重复引用有独立回链。续行缩进两至四个空格或一个制表符。未定义的引用仍可见。 |
| 表格 | 末列有长说明且前面也有长文时，按文字量分配长文列，保留短列宽度。仅末列为长说明时，仍按清单布局。窄窗在表格内部滚动。 |
| 行内扩展 | 无属性的 `<br>`、`<br/>` 和配对的 `<kbd>`。支持 `==高亮==`、`H~2~O`、`x^2^` 与裸 HTTP(S) 网址。双波浪线仍为删除线。 |
| 章节与文档 | 标题末尾的 `{#id}`、`[[文件#章节]]`、双链别名、本地图片及指定宽度。单独成段的 `![[文件#章节]]` 预览本地 Markdown 的顶层区块。按相对路径查找，最多一层、每页八个、每个文件 1 MiB。无法嵌入时保留链接。 |
| 块级扩展 | 术语下一行以冒号和空格开始的紧凑定义列表，配对的 `:::warning 标题` 等提示容器。 |
| 本地渲染 | Highlight.js 仅处理有已知语言标记、长度不超过 10 万的代码。PlantUML 支持 `plantuml` 和 `puml` 围栏，最多 32 KiB，图片最大边长 4096 像素。含外部资源、预处理指令或渲染失败时保留源码。 |
| 安全限制 | 不执行 MDX、文档脚本或任意 HTML。代码示例保留原文。 |

## 阅读样例 {#examples}

:::tip 键盘操作
按 <kbd>⌘</kbd> + <kbd>F</kbd> 查找 ==关键词==。点击脚注查看说明[^阅读]，也可从第二处引用返回[^阅读]。
:::

术语
: 这里可以混排 H~2~O、x^2^ 与 $x^2$。

```swift
let answer = 42
```

```plantuml
@startuml
读者 -> 阅读器 : 查看脚注
阅读器 --> 读者 : 返回引用位置
@enduml
```

[^阅读]: 同一条脚注只生成一个编号。
    回链分别指向上文的两处引用。

## 取舍依据

- 对照 [swift-markdown 0.9.0 的解析选项](https://github.com/swiftlang/swift-markdown/blob/0.9.0/Sources/Markdown/Parser/ParseOptions.swift)、[GitHub 脚注](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#footnotes)和 [remark-frontmatter](https://github.com/remarkjs/remark-frontmatter)。沿用现有 AST，先识别会被解析为标题或引用式链接的块，保留源码行号。
- 参考 [Obsidian 内部链接](https://obsidian.md/help/links)、[Pandoc 定义列表](https://pandoc.org/MANUAL.html#definition-lists)与 [Codex 终端 Markdown 渲染](https://github.com/openai/codex/blob/main/codex-rs/tui/src/markdown_render.rs)。文件预览和终端消息的职责不同，Keen 将语法着色、可复制文本与页内搜索一并验证。
- 本地资源来自 [js-yaml](https://github.com/nodeca/js-yaml)、[Highlight.js](https://github.com/highlightjs/cdn-release) 与 [PlantUML 浏览器引擎](https://github.com/plantuml/plantuml/issues/2715)。在仓库根目录运行 `npm pack --ignore-scripts --pack-destination .build js-yaml@5.6.0 @highlightjs/cdn-assets@11.13.0 @plantuml/core@1.2026.10` 后运行 `python3 scripts/vendor-markdown.py` 可按校验值重建离线资源。常规构建无需 npm。

- [GitHub 提示块](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#alerts)提供五类标记。Keen 另外参考 [Obsidian Callouts](https://obsidian.md/help/callouts) 处理有标题和可折叠的变体。
- [Codex CLI 公式处理](https://github.com/openai/codex/blob/main/codex-rs/tui/src/markdown_render/math.rs)在 Markdown 消耗转义符之前保护公式。[GitHub 数学语法](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/writing-mathematical-expressions)定义了美元符号和数学围栏写法。Keen 只处理阅读副本，保留源文行号和代码示例。
- 参考 [remark-math](https://github.com/remarkjs/remark-math) 将公式识别与排版分离。采用 [KaTeX 0.19.1](https://github.com/KaTeX/KaTeX/releases/tag/v0.19.1) 官方 npm 包的压缩脚本、样式及许可，20 个 WOFF2 字体内嵌到样式中，无需联网。安全选项见 [KaTeX 配置](https://katex.org/docs/options)。
