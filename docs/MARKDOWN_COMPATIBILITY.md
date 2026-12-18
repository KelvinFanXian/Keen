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

## 尚待支持

| 优先级 | 语法 | 当前行为与影响 |
| --- | --- | --- |
| 高 | 脚注 `[^1]` | 简短脚注定义可能被当作引用链接，注释正文消失，点击会误跳转。 |
| 高 | YAML front matter | 文件开头的分隔符和字段可能被识别为横线与标题，影响大纲。 |
| 中 | 行内 `<br>`、`<kbd>` | 标签转义后可见，表格单元格内无法据此换行。适合按白名单逐项支持。 |
| 中 | 裸网址、`[[双链]]`、嵌入、`{#id}` | 裸网址和双链为纯文本，自定义标题标识进入标题。标准 Markdown 链接及尖括号网址可用。 |
| 中 | 代码高亮、定义列表、`==标记==`、上下标 | 代码有语言标记但未着色。定义与标记按正文显示。单波浪线可能按删除线解释。 |
| 低 | `:::warning`、PlantUML | 分别保留为正文和代码块。 |
| 保留安全限制 | MDX 组件、任意 HTML 脚本 | 不执行来自文档的代码。 |

## 取舍依据

- [GitHub 提示块](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#alerts)提供五类标记。Keen 另外参考 [Obsidian Callouts](https://obsidian.md/help/callouts) 处理有标题和可折叠的变体。
- [Codex CLI 公式处理](https://github.com/openai/codex/blob/main/codex-rs/tui/src/markdown_render/math.rs)在 Markdown 消耗转义符之前保护公式。[GitHub 数学语法](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/writing-mathematical-expressions)定义了美元符号和数学围栏写法。Keen 只处理阅读副本，保留源文行号和代码示例。
- 参考 [remark-math](https://github.com/remarkjs/remark-math) 将公式识别与排版分离。采用 [KaTeX 0.19.1](https://github.com/KaTeX/KaTeX/releases/tag/v0.19.1) 官方 npm 包的压缩脚本、样式及许可，20 个 WOFF2 字体内嵌到样式中，无需联网。安全选项见 [KaTeX 配置](https://katex.org/docs/options)。
