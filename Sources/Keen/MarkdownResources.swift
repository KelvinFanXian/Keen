import Foundation

/// One set per rendered page, shared with note bodies and local previews.
final class MarkdownResources {
    var mermaid = false
    var math = false
    var highlight = false
    var plantUML = false
    var embeds = 0

    var runtime: String {
        (highlight ? Self.highlightRuntime : "") + (plantUML ? Self.plantRuntime : "")
    }

    static let styles = """
    .frontmatter { font-size:.9em; color:var(--quote); margin:0 0 1.25em; }
    .frontmatter dl { display:grid; grid-template-columns:minmax(5em,25%) minmax(0,1fr); gap:.35em 1em; }
    dt { font-weight:600; }
    dd { margin:0 0 .5em 1.4em; }
    .frontmatter dt,.frontmatter dd { margin:0; overflow-wrap:anywhere; white-space:pre-wrap; }
    .footnotes { margin-top:2em; border-top:1px solid var(--line); font-size:.9em; color:var(--quote); }
    .footnotes li,sup[id] { scroll-margin-top:2em; }
    .footnotes li > p:last-of-type { display:inline; }
    .md-embed { margin:1.2em 0; padding:.75em 1em; border:1px solid var(--line); border-radius:8px; }
    .md-embed .table-wrap,.footnotes .table-wrap { width:100%; left:auto; transform:none; }
    kbd { font:inherit; font-size:.88em; padding:.08em .36em; background:var(--code); border:1px solid var(--line); border-bottom-width:2px; border-radius:4px; }
    mark { background:#ffefab; color:inherit; }
    .plantuml { margin:1.25em 0; }
    .plantuml img { display:block; max-width:100%; margin:auto; height:auto; }
    """

    private static let highlightRuntime: String = {
        guard let js = MarkdownRenderer.vendor("highlight.min", "js"),
              let css = MarkdownRenderer.vendor("highlight.min", "css") else { return "" }
        return """
        <style>\(css)
        main pre code.hljs { background:none; padding:0; display:inline; overflow:visible; }
        </style><script>\(js)</script>
        <script>
        document.querySelectorAll('main pre > code[class^="language-"]').forEach(code => {
          const lang = code.classList[0].slice(9).toLowerCase();
          if (code.textContent.length > 100000 || !hljs.getLanguage(lang)) return;
          try { hljs.highlightElement(code); } catch {}
        });
        </script>
        """
    }()

    static func canRenderUML(_ source: String) -> Bool {
        source.utf8.count <= 32768 &&
            source.lowercased().firstMatch(of: /(?:^|\n)[ \t]*!|%load|https?:\/\/|<img/) == nil
    }

    private static let plantRuntime: String = {
        guard let deps = MarkdownRenderer.vendor("plantuml-deps", "js"),
              let engine = MarkdownRenderer.vendor("plantuml", "js") else { return "" }
        return """
        <script>\(deps)</script>
        <script type="module">
        \(engine)
        globalThis.PLANTUML_STDLIB_LOADER = (_, ok, fail) => fail('Offline');
        globalThis.PLANTUML_FILE_LOADER = (_, path, ok, fail) => fail('Offline');
        document.querySelectorAll('main figure.plantuml').forEach(figure => {
          const pre = figure.querySelector('pre');
          const lines = pre.querySelector('code').textContent.trim().split(/\\r?\\n/);
          if (!/^@start/i.test(lines[0])) { lines.unshift('@startuml'); lines.push('@enduml'); }
          keenRenderUML(lines, svg => {
            const image = new Image();
            image.alt = 'PlantUML 图';
            image.onload = () => {
              const source = document.createElement('details');
              const summary = document.createElement('summary');
              summary.textContent = '查看 PlantUML 源码';
              source.append(summary, pre);
              figure.replaceChildren(image, source);
            };
            image.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg);
          }, () => {}, {maxSvgSize:4096});
        });
        </script>
        """
    }()
}
