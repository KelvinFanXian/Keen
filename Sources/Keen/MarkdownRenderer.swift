import Foundation
import Markdown

struct MarkdownRenderer {
    func render(source: String, baseURL: URL) -> RenderedDocument {
        var builder = HTMLBuilder(baseURL: baseURL)
        let body = builder.renderSource(source)
        let resources = builder.resources
        let mermaidScript = resources.mermaid ? Self.vendor("mermaid.min", "js") : nil
        let html = Self.page(body: body, mermaidScript: mermaidScript, resources: resources)
        return RenderedDocument(html: html, headings: builder.headings)
    }

    static func vendor(_ name: String, _ ext: String) -> String? {
        let url = Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "vendor")
            ?? Bundle.module.url(forResource: name, withExtension: ext)
        guard let url else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    private static let mathRuntime: String = {
        guard let js = vendor("katex.min", "js"), let css = vendor("katex.min", "css") else { return "" }
        return """
        <style>\(css)</style>
        <script>\(js)</script>
        <script>
        document.querySelectorAll('main .keen-math').forEach(node => {
          const original = node.textContent;
          try {
            katex.render(node.dataset.tex, node, {
              displayMode:node.classList.contains('math-display'),
              trust:false, strict:'ignore', throwOnError:true, maxExpand:500, maxSize:20
            });
          } catch {
            node.textContent = original;
            node.classList.add('math-error');
            node.title = '公式无法排版，已保留原文';
          }
        });
        </script>
        """
    }()

    private static func page(body: String, mermaidScript: String?, resources: MarkdownResources) -> String {
        let mermaidRuntime = mermaidScript.map {
            "<script>\($0)</script><script>\(mermaidBootstrap)</script>"
        } ?? ""
        return """
        <!doctype html>
        <html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
        :root { color-scheme:light; --bg:#fff; --fg:#1d1d1f; --muted:#707780; --line:#e1e4e8; --soft-line:#eceef1; --code:#f5f6f7; --link:#1769c2; --quote:#60606a; --table-head:#f7f8f9; --body-font:-apple-system,BlinkMacSystemFont,"Helvetica Neue","PingFang SC",sans-serif; --heading-font:var(--body-font); --body-leading:1.72; --paragraph-gap:1em; --heading-weight:650; }
        html[data-style='swiss'] { --body-font:"Helvetica Neue",Helvetica,Arial,Verdana,"PingFang SC",sans-serif; --heading-font:var(--body-font); --body-leading:1.6; --paragraph-gap:1.5rem; --heading-weight:600; }
        * { box-sizing:border-box; }
        html,body { margin:0; min-height:100%; background:var(--bg); color:var(--fg); }
        body { font-family:var(--body-font); font-size:var(--font-size,15px); line-height:var(--body-leading); letter-spacing:.002em; -webkit-font-smoothing:antialiased; text-rendering:optimizeLegibility; }
        main { width:min(var(--reading-width,860px), calc(100vw - 80px)); margin:0 auto; padding:48px 0 96px; }
        html[data-style='swiss'] main { width:calc(100vw - 60px); max-width:none; margin:0 auto; padding:50px 32px 96px; }
        h1,h2,h3,h4,h5,h6 { font-family:var(--heading-font); color:var(--fg); font-weight:var(--heading-weight); line-height:1.3; margin:1.72em 0 .66em; letter-spacing:-.018em; scroll-margin-top:24px; }
        h1 { font-size:2.18em; margin-top:.1em; padding-bottom:.38em; border-bottom:1px solid var(--line); } h2 { font-size:1.72em; padding-bottom:.28em; border-bottom:1px solid var(--soft-line); }
        h3 { font-size:1.22em; } h4 { font-size:1.08em; }
        html[data-style='swiss'] h1,html[data-style='swiss'] h2 { border-bottom:0; padding-bottom:0; }
        html[data-style='swiss'] h1,html[data-style='swiss'] h2,html[data-style='swiss'] h3,html[data-style='swiss'] h4,html[data-style='swiss'] h5 { margin:2.5rem 0 1.25rem; line-height:1.2; letter-spacing:0; }
        html[data-style='swiss'] h1 { margin-top:0; font-size:2.75rem; color:var(--fg); }
        html[data-style='swiss'] h2 { font-size:2.25rem; }
        html[data-style='swiss'] h3 { font-size:1.875rem; }
        html[data-style='swiss'] h4 { font-size:1.5rem; }
        html[data-style='swiss'] h5 { font-size:1.25rem; }
        p { margin:0 0 var(--paragraph-gap); } strong { font-weight:650; } a { color:var(--link); text-decoration:none; cursor:pointer; } a:hover { text-decoration:underline; text-underline-offset:2px; }
        blockquote { margin:1.2em 0; padding:.18em 1.05em; color:var(--quote); border-left:3px solid var(--line); }
        .callout { --accent:#1769b5; margin:1.2em 0; padding:.75em 1em; border:0; border-left:3px solid var(--accent); border-radius:0 7px 7px 0; background:color-mix(in srgb,var(--accent) 5%,var(--bg)); color:var(--fg); }
        .callout.tip { --accent:#167343; }
        .callout.important { --accent:#7040b1; }
        .callout.warning { --accent:#905800; }
        .callout.caution { --accent:#bb302e; }
        .callout > .callout-title { color:var(--accent); font-weight:650; margin:0; padding:0; border:0; }
        .callout-title svg { width:1.12em; height:1.12em; vertical-align:-.18em; margin-right:.42em; }
        .callout > .callout-title + * { margin-top:.5em; }
        .callout > :last-child { margin-bottom:0; }
        .callout .table-wrap { width:100%; left:auto; transform:none; }
        .math-display { display:block; max-width:100%; margin:1em 0; padding:.25em 0; overflow-x:auto; }
        .keen-math .katex-display { margin:0; width:max-content; min-width:100%; }
        .math-error { font-family:ui-monospace,monospace; white-space:pre-wrap; overflow-wrap:anywhere; }
        details { margin:1em 0; padding:0 1em; border:1px solid var(--line); border-radius:8px; overflow-wrap:anywhere; }
        summary { cursor:pointer; font-weight:600; padding:.6em 0; }
        summary::marker { color:var(--muted); }
        summary:focus-visible { outline:2px solid var(--link); outline-offset:2px; }
        details[open] > summary { margin-bottom:.8em; border-bottom:1px solid var(--soft-line); }
        code { font-family:ui-monospace,SFMono-Regular,Menlo,monospace; font-size:.87em; background:var(--code); border-radius:4px; padding:.14em .34em; }
        pre { position:relative; overflow:auto; margin:1.2em 0; padding:15px 17px; border:1px solid var(--line); border-radius:6px; background:var(--code); line-height:1.5; }
        pre code { padding:0; background:none; white-space:pre; }
        .copy-code { position:absolute; right:8px; top:8px; border:1px solid var(--line); border-radius:5px; background:var(--bg); color:var(--fg); padding:3px 8px; opacity:.62; transition:opacity .12s; }
        pre:hover .copy-code { opacity:1; }
        .mermaid-shell { position:relative; margin:1.25em 0; border:0; background:transparent; overflow:visible; }
        .mermaid-toolbar { position:absolute; z-index:3; right:0; top:0; display:flex; justify-content:flex-end; gap:5px; padding:0; }
        .mermaid-toolbar button { border:1px solid var(--line); border-radius:5px; background:var(--bg); color:var(--fg); min-width:28px; padding:3px 8px; }
        .mermaid-toolbar button:hover { background:var(--code); }
        .mermaid-fullscreen svg { display:block; margin:auto; }
        .mermaid-fullscreen .contract, .mermaid-shell:fullscreen .mermaid-fullscreen .expand { display:none; }
        .mermaid-shell:fullscreen .mermaid-fullscreen .contract { display:block; }
        .mermaid-shell:fullscreen { margin:0; background:var(--bg); user-select:none; -webkit-user-select:none; }
        .mermaid-shell:fullscreen .mermaid-toolbar { top:12px; right:16px; }
        .mermaid-shell:fullscreen .mermaid-toolbar button { min-height:28px; min-width:32px; }
        .mermaid-shell:fullscreen .mermaid-viewport { position:absolute; inset:48px 0 0; padding:0; display:flex; overscroll-behavior:none; }
        .mermaid-shell:fullscreen .mermaid-stage { flex:none; margin:auto; }
        .mermaid-viewport { min-height:120px; overflow:auto; padding:4px 0 18px; cursor:grab; touch-action:none; }
        .mermaid-viewport.dragging { cursor:grabbing; }
        .mermaid-stage { width:max-content; min-width:0; transition:transform .12s ease-out,width .12s ease-out,height .12s ease-out; }
        .mermaid-stage svg { display:block; margin:0; max-width:none !important; }
        .mermaid .node rect { rx:12px; ry:12px; }
        .mermaid .nodeLabel { line-break:strict; word-break:normal; }
        .mermaid .nodeLabel p { display:inline-block; max-width:100%; text-align:left; }
        .mermaid path.keen-er-hit, .mermaid path.keen-er-accent { fill:none !important; vector-effect:non-scaling-stroke; }
        .mermaid path.keen-er-hit { stroke:transparent !important; stroke-width:10px !important; pointer-events:stroke; cursor:pointer; }
        .mermaid path.keen-er-halo, .mermaid path.keen-er-pulse {
          fill:none !important; stroke:var(--bg) !important; vector-effect:non-scaling-stroke; pointer-events:none;
        }
        .mermaid path.keen-er-halo { stroke-width:3.5px !important; }
        .mermaid path.keen-er-pulse {
          stroke-width:1.6px !important; stroke-linecap:round; stroke-dasharray:8 40 !important;
          animation:keen-trace .85s linear infinite;
        }
        @keyframes keen-trace { to { stroke-dashoffset:-48; } }
        @media (prefers-reduced-motion:reduce) { .mermaid .keen-er-pulse { display:none; animation:none; } }
        .mermaid path.keen-er-accent { stroke-width:1.35px !important; pointer-events:none; }
        .mermaid path.keen-er-part { stroke:var(--relation) !important; }
        .mermaid path.keen-er-accent.keen-selected { stroke-width:3px !important; }
        .mermaid .keen-er-part, .mermaid .keen-er-node { cursor:pointer; }
        .mermaid .keen-focus { --trace:#243b57; }
        .mermaid .node.keen-focus rect.keen-er-frame { stroke-width:3px !important; }
        .mermaid .keen-er-part .labelBkg { background:var(--bg,white) !important; }
        .mermaid .keen-er-part .labelBkg * { color:var(--relation) !important; }
        .mermaid .keen-tracing .keen-er-halo { visibility:hidden; }
        .mermaid .keen-tracing .keen-er-part:not(.keen-selected) { opacity:.15; }
        .mermaid .keen-selected .labelBkg { background:var(--relation) !important; }
        .mermaid .keen-selected .labelBkg * { color:white !important; }
        .mermaid .keen-end .label.name * { color:var(--trace) !important; }
        .mermaid .node rect.keen-er-frame {
          rx:0; ry:0; fill:none !important; stroke:var(--trace) !important; stroke-width:2px !important;
          vector-effect:non-scaling-stroke; pointer-events:none;
        }
        .mermaid-error { padding:14px 16px; color:#b42318; white-space:pre-wrap; font-family:ui-monospace,SFMono-Regular,Menlo,monospace; }
        .table-wrap { width:calc(100vw - 36px); margin:1.35em 0 2em; position:relative; left:50%; transform:translateX(-50%); overflow:auto; background:var(--bg); }
        details .table-wrap { width:100%; left:auto; transform:none; }
        table { width:auto; min-width:0; max-width:100%; border:1px solid var(--line); border-radius:5px; border-spacing:0; border-collapse:separate; font-size:.96em; line-height:1.42; font-variant-numeric:tabular-nums; color:var(--fg); overflow:hidden; }
        th,td { padding:10px 12px; border-right:1px solid var(--soft-line); border-bottom:1px solid var(--soft-line); text-align:left; vertical-align:top; overflow-wrap:anywhere; }
        th:last-child,td:last-child { border-right:0; } tbody tr:last-child td { border-bottom:0; }
        th { position:sticky; top:0; z-index:1; height:54px; background:var(--table-head); font-weight:650; vertical-align:middle; }
        html[data-style='swiss'] table { margin:1.5rem 0; table-layout:fixed; border-color:rgba(0,0,0,.08); border-radius:6px; font-size:.9375rem; line-height:1.5; }
        html[data-style='swiss'] th,html[data-style='swiss'] td { padding:.75rem 1rem; vertical-align:middle; border-color:rgba(0,0,0,.06); }
        html[data-style='swiss'] th { height:auto; background:rgba(0,0,0,.04); font-weight:700; }
        html[data-style='swiss'] tbody tr:nth-child(odd) td { background:rgba(0,0,0,.01); }
        html[data-style='swiss'] tbody tr:nth-child(even) td { background:rgba(0,0,0,.02); }
        td code { padding:0; background:transparent; color:inherit; }
        html[data-style='swiss'] .table-wrap { width:100%; left:auto; transform:none; }
        html[data-style='swiss'] .table-wrap { margin:1.5rem 0; }
        html[data-style='swiss'] table.history-table,table.history-table { width:100%; table-layout:auto; }
        table.history-table th:nth-child(1),table.history-table td:nth-child(1) { min-width:180px; overflow-wrap:normal; word-break:normal; }
        table.history-table th:nth-child(2),table.history-table td:nth-child(2) { min-width:70px; }
        table.history-table th:nth-last-child(2),table.history-table td:nth-last-child(2) { min-width:72px; text-align:center; }
        table.history-table th:last-child,table.history-table td:last-child { min-width:72px; text-align:center; }
        html[data-style='swiss'] table.issue-table,table.issue-table { width:100%; table-layout:fixed; }
        table.issue-table th:nth-child(1),table.issue-table td:nth-child(1) { width:90px; min-width:90px; overflow-wrap:normal; word-break:normal; }
        table.issue-table th:nth-child(2),table.issue-table td:nth-child(2) { width:22%; }
        table.issue-table th:nth-child(3),table.issue-table td:nth-child(3) { width:16%; }
        html[data-style='swiss'] table.wide-detail-table,table.wide-detail-table { width:100%; max-width:none; table-layout:fixed; }
        table.wide-detail-table th:nth-child(1),table.wide-detail-table td:nth-child(1) { width:200px; overflow-wrap:break-word; word-break:normal; }
        table.wide-detail-table th:not(:first-child):not(:last-child),table.wide-detail-table td:not(:first-child):not(:last-child) { width:120px; overflow-wrap:break-word; word-break:normal; }
        img { max-width:100%; height:auto; border-radius:4px; } hr { border:0; border-top:1px solid var(--line); margin:2em 0; }
        ul.task-list { list-style:none; padding-left:.15em; }
        .task-list > li { display:grid; grid-template-columns:22px minmax(0,1fr); align-items:start; margin:.28em 0; }
        .task-list > li > input { margin:.56em 0 0 1px; accent-color:var(--link); }
        .task-list > li > p { margin:0; }
        \(MarkdownResources.styles)
        </style></head>
        <body><main>\(body)</main>
        \(resources.math ? mathRuntime : "")
        \(resources.runtime)
        <script>
        const bridge = window.webkit?.messageHandlers?.keen;
        // Preserve the compact columns from the inventory layout. If more than
        // one column contains prose, share the extra width across those columns.
        document.querySelectorAll('table.wide-detail-table').forEach(table => {
          const headers = Array.from(table.tHead.rows[0].cells);
          const last = headers.length - 1;
          const widths = headers.map((_, i) => i === 0 ? 200 : i === last ? 360 : 120);
          const demand = headers.map(() => 0);
          for (const row of table.tBodies[0].rows) {
            for (const cell of row.cells) {
              const i = cell.cellIndex;
              const text = cell.textContent.trim().slice(0, 240);
              const units = text.length + (text.match(/[^\\x00-\\x7f]/g) || []).length;
              demand[i] = Math.max(demand[i], units);
            }
          }
          if (!demand.some((value, i) => i !== last && value >= 40)) return;
          const weights = demand.map((value, i) => {
            if (i !== last && value < 40) return 0;
            widths[i] = Math.max(widths[i], 260);
            return Math.pow(Math.min(value, 320), .7);
          });
          const min = widths.reduce((a,b) => a+b);
          table.style.minWidth = min + 'px';
          // WebKit ignores mixed percentage/pixel calc() on fixed-layout table cells.
          let previous;
          const distribute = width => {
            if (width === previous || !width) return;
            previous = width;
            // Reserve compact cells and any column that hits its minimum,
            // then split the remaining space in proportion to text length.
            const result = widths.slice();
            let free = Math.max(width, min);
            let active = [];
            weights.forEach((weight, i) => {
              if (weight) active.push(i);
              else free -= widths[i];
            });
            while (active.length) {
              const unit = free / active.reduce((sum, i) => sum + weights[i], 0);
              const next = active.filter(i => {
                if (weights[i] * unit >= widths[i]) return true;
                free -= widths[i];
                return false;
              });
              if (next.length === active.length) {
                next.forEach(i => result[i] = Math.floor(unit * weights[i]));
                break;
              }
              active = next;
            }
            headers.slice(0, last).forEach((cell, i) => {
              if (weights[i]) cell.style.width = result[i] + 'px';
            });
          };
          const wrap = table.parentElement;
          new ResizeObserver(([entry]) => distribute(entry.contentRect.width)).observe(wrap);
          distribute(wrap.clientWidth);
        });
        document.querySelectorAll('pre').forEach(pre => { const button=document.createElement('button'); button.className='copy-code'; button.textContent='复制'; button.onclick=()=>navigator.clipboard.writeText(pre.querySelector('code')?.innerText||''); pre.appendChild(button); });
        document.querySelectorAll('img[data-remote-image]').forEach(img=>{
          const showFailure=()=>{
            if(!img.isConnected) return;
            const fallback=document.createElement('span');
            fallback.className='missing-image';
            fallback.append('图片加载失败：');
            const link=document.createElement('a');
            link.href=img.src;
            link.textContent=img.alt||img.src;
            link.title='在浏览器中打开原图';
            fallback.append(link);
            img.replaceWith(fallback);
          };
          img.addEventListener('error',showFailure,{once:true});
          if(img.complete && !img.naturalWidth) showFailure();
        });
        const headings=[...document.querySelectorAll('h1,h2,h3,h4,h5,h6')].filter(h=>!h.closest('.md-embed,.footnotes'));
        const observer=new IntersectionObserver(entries=>{ if(document.fullscreenElement) return; const visible=entries.filter(e=>e.isIntersecting).sort((a,b)=>a.boundingClientRect.top-b.boundingClientRect.top); if(visible[0]) bridge?.postMessage({type:'heading',id:visible[0].target.id}); }, {rootMargin:'-5% 0px -78% 0px',threshold:[0,1]});
        headings.forEach(h=>observer.observe(h));
        let reportScroll=()=>{ if(!document.fullscreenElement) bridge?.postMessage({type:'scroll',y:window.scrollY}); };
        let onScroll=()=>{ if(window.keenScrollFrame) return; window.keenScrollFrame=requestAnimationFrame(()=>{ window.keenScrollFrame=0; reportScroll(); }); };
        window.addEventListener('scroll',onScroll,{passive:true});
        const decodeAnchor=value=>{ try { return decodeURIComponent(value); } catch { return value; } };
        const anchorSlug=value=>Array.from(value.toLowerCase()).map(char=>/[a-z0-9]/i.test(char)||char.codePointAt(0)>127?char:'-').join('').replace(/-+/g,'-').replace(/^-|-$/g,'')||'section';
        window.keenReveal=target=>{
          const summary=target.closest('summary');
          const start=summary ? summary.parentElement.parentElement : target.parentElement;
          for(let parent=start; parent; parent=parent.parentElement){
            if(parent.tagName==='DETAILS' && !parent.open) parent.open=true;
          }
        };
        window.keenScrollTo=id=>{
          const anchor=id;
          const target=document.getElementById(anchor)||document.getElementById(anchorSlug(anchor))||headings.find(heading=>heading.textContent.trim()===anchor);
          if(!target) return null;
          window.keenReveal(target);
          target.scrollIntoView({behavior:'auto',block:'start'});
          return target.id;
        };
        document.addEventListener('click',event=>{
          const link=event.target.closest('a[href]');
          const href=link?.getAttribute('href');
          if(!href) return;
          if(href.startsWith('#')){
            event.preventDefault();
            const id=window.keenScrollTo(decodeAnchor(href.slice(1)));
            if(id && headings.includes(document.getElementById(id))) bridge?.postMessage({type:'heading',id});
          } else if(!href.startsWith('//') && !/^[a-z][a-z0-9+.-]*:/i.test(href)){
            event.preventDefault();
            bridge?.postMessage({type:'localLink',href,scrollY:window.scrollY});
          }
        });
        let vimEnabled=false;
        let pendingGAt=0;
        document.addEventListener('keydown',event=>{
          if(document.fullscreenElement) return;
          if(!vimEnabled || event.defaultPrevented || event.metaKey || event.altKey || event.isComposing) return;
          if(event.target?.closest?.('input,textarea,select,[contenteditable="true"]')) return;
          const page=Math.max(220,window.innerHeight*.5);
          let destination=null;
          const now=performance.now();
          const sendVimCommand=command=>{ pendingGAt=0; event.preventDefault(); bridge?.postMessage({type:'vim',command}); };
          if(!event.ctrlKey && pendingGAt && now-pendingGAt<1500){
            pendingGAt=0;
            if(event.key==='g'){
              event.preventDefault();
              window.scrollTo({top:0,behavior:'auto'});
              return;
            }
            else if(event.key==='t'){ sendVimCommand('nextTab'); return; }
            else if(event.key==='T'){ sendVimCommand('previousTab'); return; }
          }
          if(event.ctrlKey){
            if(event.key==='d') destination=window.scrollY+page;
            else if(event.key==='u') destination=window.scrollY-page;
            else if(event.key==='f') destination=window.scrollY+window.innerHeight;
            else if(event.key==='b') destination=window.scrollY-window.innerHeight;
            else if(event.key==='o'){ sendVimCommand('back'); return; }
            else if(event.key==='i'){ sendVimCommand('forward'); return; }
          } else if(!event.shiftKey && event.key==='j') destination=window.scrollY+96;
          else if(!event.shiftKey && event.key==='k') destination=window.scrollY-96;
          else if(event.key==='G') destination=document.documentElement.scrollHeight;
          else if(event.key==='n'){ sendVimCommand('nextFind'); return; }
          else if(event.key==='N'){ sendVimCommand('previousFind'); return; }
          else if(event.key==='g'){
            pendingGAt=now;
            event.preventDefault();
            return;
          } else if(event.key==='/'){
            event.preventDefault();
            bridge?.postMessage({type:'find'});
            return;
          }
          if(destination===null) return;
          pendingGAt=0;
          event.preventDefault();
          window.scrollTo({top:destination,behavior:'auto'});
        });
        window.keenConfigure=(theme,style,size,width,enableVim)=>{ document.documentElement.dataset.theme=theme; document.documentElement.dataset.style=style; document.documentElement.style.setProperty('--font-size',size+'px'); document.documentElement.style.setProperty('--reading-width',width+'px'); vimEnabled=!!enableVim; };
        </script>\(mermaidRuntime)</body></html>
        """
    }

    private static let diagramLayout = vendor("diagram-layout", "js") ?? ""
    private static let mermaidBootstrap = #"""
    (() => {
      const shells = [...document.querySelectorAll('.mermaid-shell')];
      if (!shells.length || typeof mermaid === 'undefined') return;
      mermaid.initialize({
        startOnLoad: false,
        securityLevel: 'strict',
        theme: 'neutral',
        look: 'classic',
        layout: 'elk',
        fontFamily: 'Helvetica Neue, Helvetica, Arial, PingFang SC, sans-serif',
        flowchart: {
          nodeSpacing: 28,
          rankSpacing: 34,
          diagramPadding: 12,
          wrappingWidth: 280,
          minNodeWidth: 240,
          curve: 'rounded'
        },
        suppressErrorRendering: true,
        maxTextSize: 100000
      });

      const applyTransform = shell => {
        const stage = shell.querySelector('.mermaid-stage');
        const svg = stage.querySelector('svg');
        if (!svg) return;
        const scale = Number(stage.dataset.scale || 1);
        const width = Number(stage.dataset.naturalWidth || 1) * scale;
        const height = Number(stage.dataset.naturalHeight || 1) * scale;
        svg.style.width = `${width}px`;
        svg.style.height = `${height}px`;
        stage.style.width = `${width}px`;
        stage.style.height = `${height}px`;
        stage.style.transform = `translate(${stage.dataset.x || 0}px, ${stage.dataset.y || 0}px)`;
      };
      const fit = shell => {
        const viewport = shell.querySelector('.mermaid-viewport');
        const stage = shell.querySelector('.mermaid-stage');
        const svg = stage.querySelector('svg');
        if (!svg) return;
        if (shell.closest('details:not([open])') || viewport.clientWidth <= 8) {
          shell.dataset.needsFit = 'true';
          return;
        }
        delete shell.dataset.needsFit;
        const box = svg.viewBox?.baseVal;
        // For SVGs without a viewBox, later measurements include the user's zoom.
        const naturalWidth = box?.width || Number(stage.dataset.naturalWidth) || svg.getBoundingClientRect().width || 1;
        const naturalHeight = box?.height || Number(stage.dataset.naturalHeight) || svg.getBoundingClientRect().height || 1;
        stage.dataset.naturalWidth = naturalWidth;
        stage.dataset.naturalHeight = naturalHeight;
        stage.dataset.scale = Math.min(1, (viewport.clientWidth - 8) / naturalWidth).toFixed(3);
        const scaledWidth = naturalWidth * Number(stage.dataset.scale);
        stage.dataset.x = Math.max(0, (viewport.clientWidth - scaledWidth) / 2).toFixed(1);
        stage.dataset.y = '0';
        applyTransform(shell);
        shell.querySelector('.mermaid-fullscreen').disabled = false;
      };
      // WebKit scrolls the viewport natively, including two-axis trackpad momentum.
      // Keep the SVG point under the pointer stationary as the stage changes size.
      let expanded = null;
      const fitScreen = () => {
        const {shell, viewport, stage} = expanded;
        // Scrollbars from the previous zoom must not shrink the next fit.
        const {width, height} = viewport.getBoundingClientRect();
        expanded.fitScale = Math.min(
          Math.max(1, width - 32) / stage.dataset.naturalWidth,
          Math.max(1, height - 32) / stage.dataset.naturalHeight
        );
        Object.assign(stage.dataset, {scale:expanded.fitScale, x:0, y:0});
        applyTransform(shell);
        viewport.scrollTo(0, 0);
      };
      window.keenDiagramGesture = (x, y, factor) => {
        if (!expanded || document.fullscreenElement !== expanded.shell) return;
        const {shell, viewport, stage, fitScale} = expanded;
        const previous = Number(stage.dataset.scale);
        if (factor === null && previous > fitScale * 1.01) return fitScreen();
        const desired = factor === null ? Math.max(1, fitScale * 2) : previous * factor;
        const scale = Math.max(fitScale, Math.min(Math.max(8, fitScale * 4), desired));
        if (scale === previous) return;
        const before = stage.getBoundingClientRect();
        stage.dataset.scale = scale;
        applyTransform(shell);
        const after = stage.getBoundingClientRect();
        viewport.scrollBy(after.left + (x - before.left) * scale / previous - x,
                          after.top + (y - before.top) * scale / previous - y);
      };
      const toggleScreen = async (shell, viewport, stage, button) => {
        if (document.fullscreenElement) return document.exitFullscreen();
        if (expanded || !stage.dataset.naturalWidth) return;
        expanded = {shell, viewport, stage, button, inline:{...stage.dataset},
                    left:viewport.scrollLeft, top:viewport.scrollTop, pageY:window.scrollY};
        try {
          await shell.requestFullscreen();
        } catch {
          expanded = null;
          button.title = '无法进入全屏，请重试';
        }
      };
      document.addEventListener('fullscreenchange', () => {
        if (!expanded) return;
        const {shell, viewport, stage, button, inline, left, top, pageY} = expanded;
        const active = document.fullscreenElement === shell;
        button.title = active ? '退出全屏 (Esc)' : '全屏查看此图';
        button.setAttribute('aria-label', button.title);
        shell.querySelector('.mermaid-fit').title = active ? '适应屏幕' : '本页所有图适应宽度';
        if (active) {
          stage.style.transition = 'none';
          fitScreen();
        } else {
          expanded = null;
          Object.assign(stage.dataset, inline);
          applyTransform(shell);
          viewport.scrollTo(left, top);
          window.scrollTo(0, pageY);
          stage.style.removeProperty('transition');
        }
      });
      window.addEventListener('resize', () => {
        if (expanded && document.fullscreenElement === expanded.shell) fitScreen();
      });
      window.keenMermaidZoom = (button, factor) => {
        const shell = button.closest('.mermaid-shell');
        if (document.fullscreenElement === shell) {
          const rect = expanded.viewport.getBoundingClientRect();
          return window.keenDiagramGesture(rect.left + rect.width / 2, rect.top + rect.height / 2, factor);
        }
        const stage = shell.querySelector('.mermaid-stage');
        stage.dataset.scale = Math.max(.25, Math.min(3, Number(stage.dataset.scale || 1) * factor)).toFixed(3);
        applyTransform(shell);
      };
      window.keenMermaidFit = () => document.fullscreenElement ? fitScreen() : shells.forEach(fit);

      shells.forEach(shell => {
        const viewport = shell.querySelector('.mermaid-viewport');
        const stage = shell.querySelector('.mermaid-stage');
        const button = shell.querySelector('.mermaid-fullscreen');
        button.addEventListener('click', () => toggleScreen(shell, viewport, stage, button));
        viewport.addEventListener('dblclick', event => {
          if (document.fullscreenElement === shell) window.keenDiagramGesture(event.clientX, event.clientY, null);
        });
        let drag = null;
        viewport.addEventListener('pointerdown', event => {
          drag = { x:event.clientX, y:event.clientY, sx:Number(stage.dataset.x || 0), sy:Number(stage.dataset.y || 0),
                   left:viewport.scrollLeft, top:viewport.scrollTop };
          viewport.classList.add('dragging'); viewport.setPointerCapture(event.pointerId);
        });
        viewport.addEventListener('pointermove', event => {
          if (!drag) return;
          if (document.fullscreenElement === shell) {
            viewport.scrollTo(drag.left + drag.x - event.clientX, drag.top + drag.y - event.clientY);
            return;
          }
          stage.dataset.x = drag.sx + event.clientX - drag.x;
          stage.dataset.y = drag.sy + event.clientY - drag.y;
          applyTransform(shell);
        });
        const endDrag = () => { drag = null; viewport.classList.remove('dragging'); };
        viewport.addEventListener('pointerup', endDrag);
        viewport.addEventListener('lostpointercapture', endDrag);
      });

      \#(diagramLayout)
      \#(vendor("diagram-relations", "js") ?? "")
      async function renderDiagram(node, source) {
        const prepared = typeof keenDiagramSource === 'function' ? await keenDiagramSource(source) : source;
        if (prepared !== source) {
          try {
            node.textContent = prepared;
            await mermaid.run({ nodes: [node] });
            if (node.querySelector('svg')) return;
          } catch {
            // Retry the exact original, including any syntax the layout helper missed.
          }
          node.removeAttribute('data-processed');
          node.textContent = source;
        }
        await mermaid.run({ nodes: [node] });
      }

      // Mermaid shares parser and config state. Serialize lazy disclosures with initial rendering.
      let rendering = Promise.resolve();
      const renderVisible = async candidates => {
        for (const shell of candidates) {
          if (shell.closest('details:not([open])')) continue;
          if (shell.dataset.needsFit) fit(shell);
          if (shell.dataset.started) continue;
          shell.dataset.started = 'true';
          const node = shell.querySelector('.mermaid');
          const source = node.textContent;
          try {
            const task = rendering.then(() => renderDiagram(node, source));
            rendering = task.catch(() => {});
            await task;
            const er = node.querySelector('svg.erDiagram');
            if (er && typeof keenERRelations === 'function') {
              try { keenERRelations(er); } catch { /* Keep the original SVG usable. */ }
            }
            requestAnimationFrame(() => fit(shell));
          } catch (error) {
            shell.querySelector('.mermaid-toolbar').hidden = true;
            shell.querySelector('.mermaid-viewport').innerHTML = '';
            const message = document.createElement('div');
            message.className = 'mermaid-error';
            message.textContent = `Mermaid 渲染失败\n${error?.message || error}\n\n${source}`;
            shell.appendChild(message);
          }
        }
      };
      document.addEventListener('toggle', event => {
        if (event.target.matches('details[open]')) renderVisible(event.target.querySelectorAll('.mermaid-shell'));
      }, true);
      renderVisible(shells);
    })();
    """#
}

// CommonMark can group several tags in one HTML block or put Markdown siblings
// between them. Only accept whole blocks of known tags and plain text.
private enum DisclosurePart {
    case start(open: Bool), summary(String), text(String), end

    static func parse(_ html: String) -> [(part: Self, source: String)]? {
        var input = html[...]
        var result: [(Self, String)] = []
        while !input.isEmpty {
            input = input.drop(while: \.isWhitespace)
            if input.isEmpty { break }
            let part: Self
            let end: String.Index
            if let tag = input.prefixMatch(of: /(?i)<details(?:\s+(open)(?:\s*=\s*(?:"[^"]*"|'[^']*'|open))?)?\s*>/) {
                part = .start(open: tag.1 != nil)
                end = tag.range.upperBound
            } else if let tag = input.prefixMatch(of: /(?i)<summary\s*>([^<]*)<\/summary\s*>/) {
                part = .summary(String(tag.1))
                end = tag.range.upperBound
            } else if let tag = input.prefixMatch(of: /(?i)<\/details\s*>/) {
                part = .end
                end = tag.range.upperBound
            } else if !result.isEmpty, input.first != "<" {
                end = input.firstIndex(of: "<") ?? input.endIndex
                part = .text(String(input[..<end]))
            } else {
                return nil
            }
            result.append((part, String(input[..<end])))
            input = input[end...]
        }
        return result
    }
}

private struct HTMLBuilder {
    let baseURL: URL
    var resources = MarkdownResources()
    var prefix = ""
    var relativeFolder = ""
    var inlines = MarkdownInlines()
    var calloutLines: [Substring] = []
    var insideCallout = false
    var headings: [HeadingItem] = []
    var notes = Footnotes()

    mutating func renderSource(_ input: String, section: String? = nil) -> String {
        let blocks = MarkdownBlocks(input)
        notes.definitions = blocks.definitions
        var html = ""
        if !blocks.properties.isEmpty {
            let values = blocks.properties.map { "<dt>\(escape($0[0]))</dt><dd>\(escape($0[1]))</dd>" }.joined()
            html = "<details class=\"frontmatter\"><summary>文档属性 · \(blocks.properties.count)</summary><dl>\(values)</dl></details>"
        }
        let content = renderMarkdown(blocks.source, section: section)
        if section != nil && content.isEmpty { return "" }
        html = section == nil ? html + content : content
        if !blocks.labels.isEmpty {
            if section == nil {
                for label in blocks.labels { _ = notes.number(for: label) }
            }
            let bodies = notes.order.map { label in
                var child = HTMLBuilder(baseURL: baseURL, resources: resources, prefix: prefix + "fn-\(notes.number(for: label))-", relativeFolder: relativeFolder)
                return child.renderMarkdown(blocks.definitions[label]!)
            }
            if !bodies.isEmpty { html += notes.section(bodies, prefix: prefix) }
        }
        return html
    }

    mutating func renderMarkdown(_ source: String, section: String? = nil) -> String {
        let options: ParseOptions = [.parseBlockDirectives, .parseSymbolLinks]
        var document = Document(parsing: source, options: options)
        let masked = inlines.prepare(source, document: document)
        if let masked { document = Document(parsing: masked, options: options) }
        if source.contains("[!") {
            calloutLines = (masked ?? source).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        }
        guard let section else { return render(document) }
        // Select whole sibling blocks rather than slicing already-rendered HTML.
        var start: Int?
        var level = 0
        var end = document.childCount
        for (index, block) in document.children.enumerated() {
            guard let heading = block as? Heading else { continue }
            if start != nil {
                if heading.level <= level { end = index; break }
                continue
            }
            let info = headingInfo(heading)
            if info.slug == section || info.title == section {
                start = index
                level = heading.level
            }
        }
        guard let start else { return "" }
        usedSlugs.removeAll()
        return renderChildren(document, skipping: start, limit: end - start)
    }

    private mutating func headingInfo(_ heading: Heading) -> (title: String, slug: String, suffix: String?) {
        var title = plainText(heading)
        if heading.childCount > 0, let text = heading.child(at: heading.childCount - 1) as? Markdown.Text,
           let match = text.string.firstMatch(of: /[ \t]+\{#([\p{L}\p{N}_.:-]+)\}$/) {
            title.removeLast(match.0.count)
            return (title, uniqueSlug(title, explicit: String(match.1)), String(match.0))
        }
        return (title, uniqueSlug(title), nil)
    }

    private var usedSlugs: [String: Int] = [:]

    mutating func render(_ markup: any Markup) -> String {
        switch markup {
        case let document as Document:
            return renderChildren(document)
        case let heading as Heading:
            let info = headingInfo(heading)
            let title = info.title
            let slug = prefix + info.slug
            var content = renderChildren(heading)
            if let suffix = info.suffix, content.hasSuffix(suffix) { content.removeLast(suffix.count) }
            let line = inlines.sourceLine(heading.range?.lowerBound.line ?? 1)
            headings.append(HeadingItem(id: slug, title: title, level: heading.level, line: line))
            return "<h\(heading.level) id=\"\(escapeAttribute(slug))\">\(content)</h\(heading.level)>"
        case let paragraph as Paragraph:
            if let list = renderDefinitions(paragraph) { return list }
            if paragraph.childCount == 1, let text = paragraph.child(at: 0) as? Markdown.Text,
               case let .wiki(path, alias, true) = inlines.expressions[text.string],
               let preview = embedDocument(path, alias: alias) { return preview }
            return "<p>\(renderChildren(paragraph))</p>"
        case let text as Markdown.Text:
            return renderText(text.string)
        case let emphasis as Emphasis:
            return "<em>\(renderChildren(emphasis))</em>"
        case let strong as Strong:
            return "<strong>\(renderChildren(strong))</strong>"
        case let deletion as Strikethrough:
            return "<del>\(renderChildren(deletion))</del>"
        case let inlineCode as InlineCode:
            return "<code>\(escape(inlineCode.code))</code>"
        case let symbol as SymbolLink:
            // swift-markdown represents double-backtick examples as symbol links.
            return "<code>\(escape(symbol.destination ?? ""))</code>"
        case let code as CodeBlock:
            if code.language?.lowercased() == "math", code.code.utf8.count <= 8192 {
                return renderFormula(MathExpression(tex: code.code, original: code.code, display: true))
            }
            if code.language?.lowercased() == "mermaid" {
                resources.mermaid = true
                return """
                <section class="mermaid-shell">
                  <div class="mermaid-toolbar">
                    <button title="缩小" onclick="keenMermaidZoom(this,0.8)">−</button>
                    <button class="mermaid-fit" title="本页所有图适应宽度" onclick="keenMermaidFit()">适应</button>
                    <button title="放大" onclick="keenMermaidZoom(this,1.25)">＋</button>
                    <button class="mermaid-fullscreen" title="全屏查看此图" aria-label="全屏查看此图" disabled>
                      <svg width="12" height="12" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                        <path class="expand" d="M6 2H2V6 M10 2H14V6 M2 10V14H6 M10 14H14V10"/>
                        <path class="contract" d="M2 6H6V2 M10 2V6H14 M2 10H6V14 M10 14V10H14"/>
                      </svg>
                    </button>
                  </div>
                  <div class="mermaid-viewport"><div class="mermaid-stage" data-scale="1" data-x="0" data-y="0"><div class="mermaid">\(escape(code.code))</div></div></div>
                </section>
                """
            }
            if let name = code.language?.lowercased().split(separator: " ").first {
                if ["plantuml", "puml"].contains(name), MarkdownResources.canRenderUML(code.code) {
                    resources.plantUML = true
                    return "<figure class=\"plantuml\"><pre><code>\(escape(code.code))</code></pre></figure>"
                }
                if !["text", "txt", "plaintext", "math", "plantuml", "puml"].contains(name) {
                    resources.highlight = true
                }
            }
            let language = code.language.map { " class=\"language-\(escapeAttribute($0))\"" } ?? ""
            return "<pre><code\(language)>\(escape(code.code))</code></pre>"
        case let quote as BlockQuote:
            if let callout = renderCallout(quote) { return callout }
            return "<blockquote>\(renderChildren(quote))</blockquote>"
        case let link as Markdown.Link:
            let href = link.destination.map { escapeAttribute(destination($0)) } ?? ""
            return "<a href=\"\(href)\">\(renderChildren(link))</a>"
        case let image as Markdown.Image:
            let source = image.source.flatMap(safeImageSource)
            let src = source.map { escapeAttribute($0.url) } ?? ""
            let alt = escapeAttribute(plainText(image))
            let remoteMarker = source?.isRemote == true ? " data-remote-image" : ""
            return src.isEmpty ? "<span class=\"missing-image\">[图片不可用：\(alt)]</span>" : "<img src=\"\(src)\" alt=\"\(alt)\"\(remoteMarker)>"
        case let table as Table:
            return renderTable(table)
        case let list as UnorderedList:
            let taskClass = list.children.contains { child in
                guard let item = child as? ListItem else { return false }
                return item.checkbox != nil || quotedTask(item) != nil
            } ? " class=\"task-list\"" : ""
            return "<ul\(taskClass)>\(renderChildren(list))</ul>"
        case let list as OrderedList:
            return "<ol start=\"\(list.startIndex)\">\(renderChildren(list))</ol>"
        case let item as ListItem:
            let checkbox: String
            let quoted = item.checkbox == nil ? quotedTask(item) : nil
            switch item.checkbox ?? quoted {
            case .checked?: checkbox = "<input type=\"checkbox\" checked disabled>"
            case .unchecked?: checkbox = "<input type=\"checkbox\" disabled>"
            case nil: checkbox = ""
            }
            if quoted != nil, let paragraph = item.child(at: 0) as? Paragraph,
               let text = paragraph.child(at: 0) as? Markdown.Text {
                let initial = renderText(String(text.string.dropFirst(4)))
                let rest = renderChildren(paragraph, skipping: 1)
                return "<li>\(checkbox)<p>\(initial)\(rest)</p>\(renderChildren(item, skipping: 1))</li>"
            }
            return "<li>\(checkbox)\(renderChildren(item))</li>"
        case is ThematicBreak:
            return "<hr>"
        case is LineBreak:
            return "<br>"
        case is SoftBreak:
            return "\n"
        case let html as HTMLBlock:
            return "<pre><code>\(escape(html.rawHTML))</code></pre>"
        case let html as InlineHTML:
            if html.rawHTML.lowercased().wholeMatch(of: /<br[ \t]*\/?>/) != nil { return "<br>" }
            return escape(html.rawHTML)
        default:
            return renderChildren(markup)
        }
    }

    private func hasLiteralMarker(_ text: Markdown.Text) -> Bool {
        guard let start = text.range?.lowerBound, calloutLines.indices.contains(start.line - 1) else { return false }
        return calloutLines[start.line - 1].utf8.dropFirst(start.column - 1).first == 91
    }

    // cmark can leave the checkbox in the first text node inside a quote.
    private func quotedTask(_ item: ListItem) -> Checkbox? {
        guard insideCallout, let paragraph = item.child(at: 0) as? Paragraph,
              let text = paragraph.child(at: 0) as? Markdown.Text, hasLiteralMarker(text) else { return nil }
        if text.string.hasPrefix("[ ] ") { return .unchecked }
        if text.string.hasPrefix("[x] ") || text.string.hasPrefix("[X] ") { return .checked }
        return nil
    }

    private mutating func renderCallout(_ quote: BlockQuote) -> String? {
        guard let paragraph = quote.child(at: 0) as? Paragraph,
              let first = paragraph.child(at: 0) as? Markdown.Text,
              let match = first.string.prefixMatch(of: /^\[!([A-Za-z]+)\]([+-]?)(?:[ \t]+|$)/),
              let kind = Callout(rawValue: match.1.lowercased()), hasLiteralMarker(first) else { return nil }
        let previous = insideCallout
        insideCallout = true
        defer { insideCallout = previous }
        let inline = Array(paragraph.children)
        let split = inline.firstIndex { $0 is SoftBreak || $0 is LineBreak } ?? inline.count
        var title = renderText(String(first.string[match.range.upperBound...]))
        for item in inline[1..<split] { title += render(item) }
        if title.isEmpty { title = kind.label }
        let icon = """
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true"><path d="\(kind.path)"/></svg>
        """
        var body = ""
        if split + 1 < inline.count {
            body = "<p>" + inline.dropFirst(split + 1).map { render($0) }.joined() + "</p>"
        }
        body += renderChildren(quote, skipping: 1)
        let fold = !match.2.isEmpty
        let container = fold ? "details" : "aside"
        let header = fold ? "summary" : "div"
        let open = match.2 == "+" ? " open" : ""
        return """
        <\(container) class="callout \(kind.color)"\(open)><\(header) class="callout-title">\(icon)\(title)</\(header)>\(body)</\(container)>
        """
    }

    private mutating func renderFormula(_ expression: MathExpression) -> String {
        resources.math = true
        let style = expression.display ? "keen-math math-display" : "keen-math"
        return "<span class=\"\(style)\" data-tex=\"\(escapeAttribute(expression.tex))\">\(escape(expression.original))</span>"
    }

    private mutating func renderText(_ value: String) -> String {
        let escaped = escape(value)
        guard !inlines.expressions.isEmpty else { return escaped }
        return escaped.replacing(/[\u{F0000}-\u{FFFFD}]/) { match in
            guard let expression = inlines.expressions[String(match.0)] else { return String(match.0) }
            switch expression {
            case .math(let math): return renderFormula(math)
            case .footnote(let label): return notes.reference(label, prefix: prefix) ?? escape(expression.original)
            case .mark(let text): return "<mark>\(escape(text))</mark>"
            case .sub(let text): return "<sub>\(escape(text))</sub>"
            case .sup(let text): return "<sup>\(escape(text))</sup>"
            case .url(let url):
                let target = url.hasPrefix("www.") ? "https://" + url : url
                guard URLComponents(string: target)?.host?.isEmpty == false else { return escape(url) }
                return "<a href=\"\(escapeAttribute(target))\">\(escape(url))</a>"
            case .wiki(let path, let name, let embed):
                guard isLocalPath(path) else { return escape(expression.original) }
                if embed, let url = LocalImageResource.url(for: path, relativeTo: baseURL) {
                    let width = name.flatMap(Int.init).flatMap { (1...4096).contains($0) ? " width=\"\($0)\"" : nil } ?? ""
                    return "<img src=\"\(escapeAttribute(url.absoluteString))\" alt=\"\(escapeAttribute(path))\"\(width)>"
                }
                return "<a href=\"\(escapeAttribute(destination(path)))\">\(escape(name ?? path))</a>"
            }
        }
    }

    private func destination(_ path: String) -> String {
        if path.hasPrefix("#") { return "#" + prefix + path.dropFirst() }
        return isLocalPath(path) ? relativeFolder + path : path
    }

    private func isLocalPath(_ path: String) -> Bool {
        !path.hasPrefix("/") && !path.contains("\\") && URLComponents(string: path)?.scheme == nil
            && !path.contains(where: { $0.isNewline || $0 == "\t" })
    }

    private mutating func embedDocument(_ path: String, alias: String?) -> String? {
        // Only expand a standalone, local Markdown link. A preview may link
        // to another file, but never starts another round of disk reads.
        guard prefix.isEmpty, resources.embeds < 8, isLocalPath(path), !path.hasPrefix("#"),
              !(path.removingPercentEncoding ?? path).split(separator: "/").contains(".."),
              let resolved = DocumentLinkResolver.resolve(path, relativeTo: baseURL.appendingPathComponent("index.md")),
              resolved.fileURL.resolvingSymlinksInPath().path.hasPrefix(baseURL.resolvingSymlinksInPath().path + "/"),
              let info = try? resolved.fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              info.isRegularFile == true, let size = info.fileSize, size <= 1_048_576,
              let source = try? String(contentsOf: resolved.fileURL, encoding: .utf8) else { return nil }
        resources.embeds += 1
        let id = "embed-\(resources.embeds)-"
        let folder = resolved.fileURL.deletingLastPathComponent()
        let relative = folder.pathComponents.dropFirst(baseURL.standardizedFileURL.pathComponents.count)
        var child = HTMLBuilder(baseURL: folder, resources: resources, prefix: id,
                                relativeFolder: relative.map { $0 + "/" }.joined())
        let body = child.renderSource(source, section: resolved.headingID)
        guard !body.isEmpty else { return nil }
        return "<section class=\"md-embed\"><a href=\"\(escapeAttribute(path))\">\(escape(alias ?? path))</a>\(body)</section>"
    }

    private mutating func renderDefinitions(_ paragraph: Paragraph) -> String? {
        guard paragraph.childCount >= 3 else { return nil }
        let lines = paragraph.children.split(whereSeparator: { $0 is SoftBreak || $0 is LineBreak })
        guard lines.count > 1, lines.dropFirst().allSatisfy({ line in
            (line.first as? Markdown.Text)?.string.prefixMatch(of: /^:[ \t]+/) != nil
        }) else { return nil }
        let term = lines[0].map { render($0) }.joined()
        var html = "<dl><dt>\(term)</dt>"
        for line in lines.dropFirst() {
            let content = line.map { render($0) }.joined().dropFirst().drop(while: \.isWhitespace)
            html += "<dd>\(content)</dd>"
        }
        return html + "</dl>"
    }

    private mutating func renderChildren(_ markup: any Markup, skipping count: Int = 0, limit: Int = .max) -> String {
        // A disclosure cannot cross a list item or blockquote boundary.
        // Keep unmatched openers as source so they never hide later sections.
        var pending: [(index: Int, opening: String, summary: String?)] = []
        var keyboards: [Int] = []
        var chunks: [String] = []
        for child in markup.children.dropFirst(count).prefix(limit) {
            if let html = child as? InlineHTML {
                if html.rawHTML.lowercased() == "<kbd>" {
                    keyboards.append(chunks.count)
                } else if html.rawHTML.lowercased() == "</kbd>", let index = keyboards.popLast() {
                    chunks[index] = "<kbd>"
                    chunks.append("</kbd>")
                    continue
                }
            }
            guard let block = child as? HTMLBlock, let parts = DisclosurePart.parse(block.rawHTML) else {
                chunks.append(render(child))
                continue
            }
            for (part, source) in parts {
                let fallback = "<pre><code>\(escape(source))</code></pre>"
                switch part {
                case .start(let open):
                    pending.append((chunks.count, open ? "<details open>" : "<details>", nil))
                    chunks.append(fallback)
                case .summary(let title) where pending.last?.index == chunks.count - 1:
                    pending[pending.count - 1].summary = "<summary>\(escape(title))</summary>"
                    chunks.append(fallback)
                case .end:
                    guard let start = pending.popLast() else {
                        chunks.append(fallback)
                        continue
                    }
                    chunks[start.index] = start.opening
                    if let summary = start.summary { chunks[start.index + 1] = summary }
                    chunks.append("</details>")
                case .text(let value):
                    chunks.append(escape(value))
                case .summary:
                    chunks.append(fallback)
                }
            }
        }
        return chunks.joined()
    }

    private mutating func renderTable(_ table: Table) -> String {
        let headerCells = Array(table.head.children)
        let columnCount = headerCells.count
        let headerTitles = headerCells.map { plainText($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        let isHistoryTable = headerTitles == ["时间", "版本", "描述", "作者", "审核人"]
        let isIssueTable = headerTitles == ["正式编号", "问题", "证据", "状态"]
        let hasLongDetailColumn = !isHistoryTable && !isIssueTable && columnCount >= 3 && table.body.children.contains { row in
            guard let lastCell = Array(row.children).last else { return false }
            return plainText(lastCell).count >= 40
        }
        let semanticClass = isHistoryTable ? " history-table" : (isIssueTable ? " issue-table" : (hasLongDetailColumn ? " wide-detail-table" : ""))
        let tableClasses = "columns-\(columnCount)\(semanticClass)"
        let minimumWidth = 200 + max(0, columnCount - 2) * 120 + 360
        let tableWidth = hasLongDetailColumn ? " style=\"min-width:\(minimumWidth)px\"" : ""
        let header = headerCells.map { cell in
            "<th>\(renderChildren(cell))</th>"
        }.joined()
        let rows = table.body.children.map { row in
            let cells = row.children.map { cell in
                "<td>\(renderChildren(cell))</td>"
            }.joined()
            return "<tr>\(cells)</tr>"
        }.joined()
        return "<div class=\"table-wrap\"><table class=\"\(tableClasses)\"\(tableWidth)><thead><tr>\(header)</tr></thead><tbody>\(rows)</tbody></table></div>"
    }

    private func plainText(_ markup: any Markup) -> String {
        if let text = markup as? Markdown.Text {
            guard !inlines.expressions.isEmpty else { return text.string }
            return text.string.replacing(/[\u{F0000}-\u{FFFFD}]/) { inlines.expressions[String($0.0)]?.original ?? String($0.0) }
        }
        if let code = markup as? InlineCode { return code.code }
        if let symbol = markup as? SymbolLink { return symbol.destination ?? "" }
        return markup.children.map(plainText).joined()
    }

    private mutating func uniqueSlug(_ value: String, explicit: String? = nil) -> String {
        let scalars = value.lowercased().unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) || scalar.value > 127 ? Character(String(scalar)) : "-"
        }
        var base = explicit ?? String(scalars).replacingOccurrences(of: "-+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        if base.isEmpty { base = "section" }
        var count = usedSlugs[base, default: 0]
        var candidate = count == 0 ? base : "\(base)-\(count)"
        while usedSlugs[candidate] != nil ||
                (!notes.definitions.isEmpty && candidate.wholeMatch(of: /fn(?:-\d+|ref-\d+-\d+)/) != nil) {
            count += 1
            candidate = "\(base)-\(count)"
        }
        usedSlugs[base] = count + 1
        usedSlugs[candidate] = max(1, usedSlugs[candidate, default: 0])
        return candidate
    }

    private func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private func escapeAttribute(_ value: String) -> String { escape(value) }

    private func safeImageSource(_ value: String) -> (url: String, isRemote: Bool)? {
        let candidate = value.hasPrefix("//") ? "https:" + value : value
        if let components = URLComponents(string: candidate), let scheme = components.scheme?.lowercased() {
            guard ["https", "http"].contains(scheme),
                  components.host?.isEmpty == false,
                  components.user == nil,
                  components.password == nil,
                  let url = components.url else { return nil }
            return (url.absoluteString, true)
        }
        guard let url = LocalImageResource.url(for: value, relativeTo: baseURL) else { return nil }
        return (url.absoluteString, false)
    }
}
