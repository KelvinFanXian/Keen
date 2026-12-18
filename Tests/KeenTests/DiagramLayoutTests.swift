import Foundation
import JavaScriptCore
import Testing
import WebKit
@testable import Keen

@Test func layoutPreservesAmbiguousAndAuthorControlledDiagrams() throws {
    let context = try #require(JSContext())
    let script = try #require(MarkdownRenderer.vendor("diagram-layout", "js"))
    context.evaluateScript(script)
    let result = context.evaluateScript(#"""
      (() => {
        const nodes = ['A', 'B', 'C', 'D', 'E'].map(id => ({id, label:id, attributes:[]}));
        const link = (start, end) => ({start, end, arrowTypeStart:'none', arrowTypeEnd:'arrow_point'});
        const flow = 'flowchart TD\n';
        const fork = [link('A','B'), link('A','C')];
        const layout = (edges, list = nodes) => keenDiagramLayout(flow, {nodes:list, edges});
        const relation = (start, end, label) => ({
          start, end, label, arrowTypeStart:'only_one', arrowTypeEnd:'zero_or_more'
        });
        const er = 'erDiagram\n';
        const arrange = edges => keenDiagramLayout(er, {nodes, edges});
        const shared = [relation('A','D','a_id'), relation('B','D','b_id')];
        const reversed = {...relation('E','A','a_id'), arrowTypeStart:'one_or_more', arrowTypeEnd:'only_one'};
        return [
          layout(fork).includes('LONGEST_PATH_SOURCE'),
          layout([link('A','B'), link('B','C')]) === flow,
          layout([...fork, link('C','A')]) === flow,
          layout([...fork, {...link('D','E'), arrowTypeEnd:'none'}]) === flow,
          layout(fork, [...nodes, {id:'G', isGroup:true}]) === flow,
          arrange(shared) === er,
          arrange([relation('A','B','a_id'), relation('B','A','b_id')]) === er,
          arrange([reversed, relation('B','E','code')]).endsWith('erDiagram\nA\nE\nB\nC\nD\n')
        ];
      })()
      """#)
    #expect(context.exception == nil)
    #expect(result?.toArray() as? [Bool] == Array(repeating: true, count: 8))
}

@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["KEEN_WEBKIT_INTEGRATION"] == "1"))
func webViewKeepsERFamiliesAndFlowBranchesTogether() async throws {
    let source = """
    ```mermaid
    erDiagram
        ITEM ||--o{ TOTAL : "item_code"
        TEAM ||--o{ TOTAL : "team_code"
        TASK ||--o{ TOTAL : "task_code"
        TEAM ||--o{ PLAN : "team_id"
        TASK ||--o{ PLAN : "task_code"
        ITEM ||--o{ REPORT : "item_code"
        TEAM ||--o{ REPORT : "team_code"
        REPORT ||--o{ LINE : "report_id"
        TASK ||--o{ LINE : "task_code"
        REPORT |o--o| REPORT : "上一版"
        CHANGE ||--o{ CHANGE_LINE : "change_id"
        TASK ||--o{ CHANGE_LINE : "task_code"
        REPORT ||--o{ HOURS : "report_id"
        REPORT ||--o{ TOTAL : "生效"
        CHANGE ||--o{ TOTAL : "修改"
        REPORT["汇报单"] {
          int id PK
        }
        LINE["汇报明细"] {
          int report_id FK
          string task_code FK
        }
        CHANGE_LINE {
          int change_id FK
          string task_code FK
        }
        SEQUENCE
    ```

    ```mermaid
    flowchart LR
        A[准备] --> B[版本]
        A --> C{检查}
        A --> D[审批]
        B --> Z[发布]
        C -->|通过| E[复核]
        E --> F[回读]
        D --> F
        F --> Z
        classDef done fill:#DCFCE7
        class C done
    ```

    ```mermaid
    flowchart TD
        subgraph QA[质检]
          X --> Y
          X --> V
        end
        Y --> W
    ```
    """
    let base = FileManager.default.temporaryDirectory
    let view = WKWebView(frame: .init(x: 0, y: 0, width: 980, height: 740))
    view.loadHTMLString(MarkdownRenderer().render(source: source, baseURL: base).html, baseURL: base)
    for _ in 0..<120 {
        if try await view.evaluateJavaScript("document.querySelectorAll('.mermaid svg').length") as? Int == 3 { break }
        try await Task.sleep(for: .milliseconds(100))
    }
    let result = try await view.evaluateJavaScript(#"""
      (() => {
        const [er, flow, grouped] = document.querySelectorAll('.mermaid svg');
        if (!grouped) return {rendered:false};
        const pos = (svg, id) => svg.querySelector('.node[id*="-' + id + '-"]').transform.baseVal.consolidate().matrix;
        const x = id => pos(er, id).e;
        const stages = id => pos(flow, id).e;
        const details = ['TOTAL','PLAN','LINE','HOURS','CHANGE_LINE'].sort((a,b) => x(a)-x(b));
        return {
          adjacent: Math.abs(details.indexOf('LINE') - details.indexOf('HOURS')) === 1,
          aligned: Math.abs(x('CHANGE') - x('CHANGE_LINE')) < Math.abs(x('CHANGE') - x('HOURS')),
          complete: er.querySelectorAll('.node').length === 11 && er.querySelectorAll('path.relationshipLine').length === 15,
          preserved: ['汇报单','汇报明细','上一版','FK','修改'].every(s => er.textContent.includes(s)),
          fork: stages('A') < stages('B') && stages('B') === stages('C') && stages('C') === stages('D'),
          merge: stages('C') < stages('E') && stages('E') < stages('F') && stages('F') < stages('Z'),
          labels: flow.querySelectorAll('path.flowchart-link').length === 8 &&
                  !!flow.querySelector('.node.done') && flow.textContent.includes('通过'),
          cluster: !!grouped.querySelector('.cluster') && grouped.textContent.includes('质检')
        };
      })()
      """#) as? [String: Bool]
    let checks = try #require(result)
    #expect(checks.filter { !$0.value }.isEmpty, "\(checks)")

    let tracing = try await view.evaluateJavaScript(#"""
      (() => {
        const svg = document.querySelector('.mermaid svg.erDiagram');
        const viewport = svg.closest('.mermaid-viewport');
        const paths = [...svg.querySelectorAll('path.relationshipLine')];
        const labels = [...svg.querySelectorAll('g.edgeLabel .label[data-id]')];
        const repeated = labels.filter(el => el.textContent.trim() === 'task_code');
        const pathFor = label => paths.find(p => p.dataset.id === label.dataset.id);
        const color = label => getComputedStyle(pathFor(label)).stroke;
        const selected = () => svg.querySelector('path.relationshipLine.keen-selected');
        const geometry = () => JSON.stringify(paths.map(p =>
          ['d','marker-start','marker-end'].map(key => p.getAttribute(key))));
        const original = geometry();
        const send = (el, type, x = 0) => el.dispatchEvent(new PointerEvent(type, {bubbles:true, clientX:x}));
        // Synthetic events have no system pointer. Simulate release on the capturing viewport.
        viewport.setPointerCapture = () => {};
        const click = el => { send(el, 'pointerdown'); send(viewport, 'pointerup'); };
        const tests = {
          colors: repeated.length === 4 && new Set(repeated.map(color)).size === 4,
          match: repeated.every(l => getComputedStyle(l.querySelector('p')).color === color(l)),
          isolated: !document.querySelector('svg.flowchart .keen-er-part'),
          curved: paths.some(p => p.getAttribute('d').includes(' C')),
          still: !svg.querySelector('.keen-er-pulse'),
          targets: svg.querySelectorAll('.keen-er-hit').length === paths.length
        };
        const label = repeated.find(l => pathFor(l).dataset.id.includes('CHANGE_LINE'));
        send(label.querySelector('p'), 'pointermove');
        const frames = [...svg.querySelectorAll('g.node.keen-end .keen-er-frame')];
        tests.hover = selected() === pathFor(label) && frames.length === 2 &&
          ['TASK','CHANGE_LINE'].every(id => frames.some(r => r.parentNode.id.includes('-' + id + '-'))) &&
          frames.every(r => getComputedStyle(r).stroke === color(label));
        click(label);
        send(viewport, 'pointerleave');
        send(paths[0], 'pointermove');
        const pulse = svg.querySelector('.keen-er-pulse');
        tests.lock = selected() === pathFor(label) && pulse?.getAttribute('d') === selected().getAttribute('d');
        tests.motion = matchMedia('(prefers-reduced-motion:reduce)').matches
          ? getComputedStyle(pulse).display === 'none'
          : getComputedStyle(pulse).animationName === 'keen-trace';
        tests.crossings = getComputedStyle(svg.querySelector('.keen-er-halo')).visibility === 'hidden';
        send(viewport, 'pointerdown', 12);
        send(viewport, 'pointermove', 25);
        send(viewport, 'pointerup', 25);
        tests.drag = selected() === pathFor(label);
        click(viewport);
        tests.clear = !selected() && !svg.querySelector('.keen-er-frame, .keen-er-pulse');
        send(svg.querySelector('.keen-er-hit'), 'pointermove');
        tests.hit = !!selected() && !svg.querySelector('.keen-er-pulse');
        send(pathFor(labels.find(l => l.textContent.includes('上一版'))), 'pointermove');
        tests.self = svg.querySelectorAll('.keen-er-frame').length === 1;
        send(viewport, 'pointerleave');
        tests.leave = !selected() && geometry() === original;

        const table = id => svg.querySelector('g.node[id*="-entity-' + id + '-"]');
        const total = table('TOTAL');
        const count = selector => svg.querySelectorAll(selector).length;
        const incident = () => paths.filter(p => p.classList.contains('keen-selected'));
        send(total.querySelector('.label'), 'pointermove');
        tests.nodeHover = incident().length === 5 &&
          incident().every(p => p.dataset.id.includes('_entity-TOTAL-')) &&
          count('.keen-er-frame') === 6 && count('.keen-er-pulse') === 0 &&
          total.classList.contains('keen-focus') && !table('PLAN').classList.contains('keen-end');
        click(total);
        send(viewport, 'pointerleave');
        send(label, 'pointermove');
        const pulses = [...svg.querySelectorAll('.keen-er-pulse')];
        tests.nodePin = incident().length === 5 && pulses.length === 5 &&
          incident().every(p => pulses.some(a => a.getAttribute('d') === p.getAttribute('d')));
        click(label);
        tests.singleAgain = incident().length === 1 && selected() === pathFor(label) &&
          count('.keen-er-pulse') === 1 && count('.keen-er-frame') === 2 && !count('.keen-focus');
        const report = table('REPORT');
        click(report.querySelector('.attribute-name'));
        tests.bothDirections = incident().length === 6 && count('.keen-er-pulse') === 6 &&
          count('.keen-er-frame') === 6 && report.classList.contains('keen-focus');
        click(report.querySelector('.name'));
        tests.nodeClear = !selected() && !count('.keen-er-frame, .keen-er-pulse, .keen-focus');
        send(table('SEQUENCE'), 'pointermove');
        tests.isolatedNode = !svg.classList.contains('keen-tracing') && geometry() === original;
        return tests;
      })()
      """#) as? [String: Bool]
    let traceChecks = try #require(tracing)
    #expect(traceChecks.filter { !$0.value }.isEmpty, "\(traceChecks)")
}
