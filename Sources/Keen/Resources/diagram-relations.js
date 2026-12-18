// Use ELK's ports and passages between tables. Bend only inside completely empty
// bands, keeping the original route through each row and the original label anchors.
function curveERRoutes(svg, relations, nodes) {
  if (svg.querySelector('.cluster') || !svg.viewBox.baseVal.width) return;
  const routes = relations.map(edge => ({
    ...edge, points:JSON.parse(atob(edge.path.dataset.points))
  }));
  const first = routes.find(r => r.ends[0] !== r.ends[1]);
  if (!first) return;
  const same = (a,b) => Math.abs(a-b) < 0.01;
  const horizontal = same(first.points[0].y, first.points[1].y);
  const [x, y, size] = horizontal ? ['y','x','width'] : ['x','y','height'];
  const point = (a,b) => horizontal ? b + ',' + a : a + ',' + b;

  const groups = [...nodes.values(), ...svg.querySelectorAll('g.edgeLabel')];
  const boxes = groups.map(group => {
    const t = group.transform.baseVal.consolidate()?.matrix;
    if (!t || t.a !== 1 || t.d !== 1 || t.b || t.c) return null;
    const b = group.getBBox(), center = {x:t.e, y:t.f};
    const top = center[y] + b[y];
    return {group, center, top, bottom:top+b[size]};
  });
  if (boxes.includes(null)) return;
  const bands = [];
  let end = -Infinity;
  for (const b of boxes.filter(b => b.group.classList.contains('node')).sort((a,b) => a.top-b.top)) {
    if (Number.isFinite(end) && b.top - end > 64) bands.push({top:end, bottom:b.top, extra:0});
    end = Math.max(end, b.bottom);
  }
  if (!bands.length) return;
  const labels = new Map(boxes.map(b => [b.group, b.center]));

  for (const r of routes) {
    if (r.path.hasAttribute('transform')) return;
    const p = r.points;
    if (r.ends[0] === r.ends[1]) {
      const coords = p.map(a => a[y]);
      if (bands.some(b => Math.min(...coords) < b.bottom && Math.max(...coords) > b.top)) return;
      continue;
    }
    if (!same(p[0][x], p[1][x]) || !same(p.at(-1)[x], p.at(-2)[x])) return;
    r.reverse = p[0][y] > p.at(-1)[y];
    if (r.reverse) p.reverse();
    r.turns = [];
    for (let i = 1; i < p.length; i++) {
      const a = p[i-1], z = p[i];
      if (a[y] - z[y] > 0.01) return;
      if (same(a[x], z[x])) continue;
      const band = bands.find(b => a[y] > b.top && a[y] < b.bottom);
      if (!band || !same(a[y], z[y])) return;
      let turn = r.turns.at(-1);
      if (turn?.band !== band) {
        turn = {band, from:a[x]};
        r.turns.push(turn);
      }
      turn.to = z[x];
      // Long spans need more slope, but a single wide link must not dominate the page.
      band.extra = Math.max(band.extra, Math.min(340, 128 + Math.abs(z[x]-a[x])*0.11) - (band.bottom-band.top));
    }
  }

  const shift = v => bands.reduce((d,b) => d + (v > b.top ? b.extra : 0), 0);
  for (const r of routes) {
    if (!r.turns) {
      const offset = shift(r.points[0][y]);
      if (offset) r.path.setAttribute('transform', 'translate(' + point(0,offset) + ')');
      continue;
    }
    const start = r.points[0], finish = r.points.at(-1);
    const anchors = [[start[x], start[y]+shift(start[y])]];
    for (const {band, from, to} of r.turns) {
      const top = band.top+shift(band.top), bottom = band.bottom+shift(band.bottom);
      const label = labels.get(r.label);
      anchors.push([from, top+25]);
      if (label && label[y] > band.top && label[y] < band.bottom) {
        anchors.push([label[x], label[y]+shift(label[y])]);
      }
      anchors.push([to, bottom-25]);
    }
    anchors.push([finish[x], finish[y]+shift(finish[y])]);
    if (r.reverse) anchors.reverse();
    let d = 'M' + point(...anchors[0]);
    for (let i = 1; i < anchors.length; i++) {
      const [a,b] = anchors[i-1], [c,e] = anchors[i];
      const bend = (e-b)*0.38;
      d += same(a, c) ? ' L' + point(c,e)
        : ' C' + point(a,b+bend) + ' ' + point(c,e-bend) + ' ' + point(c,e);
    }
    r.path.setAttribute('d', d);
  }
  for (const {group, center} of boxes) {
    group.setAttribute('transform', 'translate(' + point(center[x], center[y]+shift(center[y])) + ')');
  }
  const extra = shift(Infinity);
  if (extra) svg.viewBox.baseVal[size] += extra;
}

// Match the rendered ER paths by Mermaid's IDs. Labels can be duplicated or absent.
function keenERRelations(svg) {
  const viewport = svg.closest('.mermaid-viewport');
  const nodes = new Map([...svg.querySelectorAll('g.node')].map(n => [n.id.slice(svg.id.length + 1), n]));
  const labels = new Map([...svg.querySelectorAll('g.edgeLabel .label[data-id]')].map(n =>
    [n.dataset.id, n.closest('g.edgeLabel')]));
  const relations = [];
  for (const path of svg.querySelectorAll('path.relationshipLine[data-id]')) {
    const match = /^id_(entity-.+?-\d+)_(entity-.+-\d+)_\d+$/.exec(path.dataset.id);
    if (!match || !nodes.has(match[1]) || !nodes.has(match[2])) return;
    const label = labels.get(path.dataset.id);
    relations.push({path, label, ends:[nodes.get(match[1]), nodes.get(match[2])],
      text:label?.textContent.trim()});
  }
  if (!relations.length) return;
  try { curveERRoutes(svg, relations, nodes); } catch { /* Unknown routing metadata: keep ELK paths. */ }
  for (const edge of relations) edge.box = edge.path.getBBox();

  // Spend contrast where it matters most: long parallel runs, shared ports and repeated names.
  const palette = ['#1966b1', '#b45012', '#087a69', '#7851b3', '#14758e', '#61761b', '#b13868', '#99533d'];
  const targets = new Map();
  const length = edge => edge.box.width + edge.box.height;
  relations.sort((a, b) => length(b) - length(a));
  for (const edge of relations) {
    const {path, label, ends, box} = edge;
    const cost = palette.map(() => 0);
    for (const other of relations) {
      if (other === edge) break;
      const b = other.box;
      const nearby = box.x < b.x + b.width + 30 && b.x < box.x + box.width + 30 &&
                     box.y < b.y + b.height + 30 && b.y < box.y + box.height + 30;
      cost[other.index] += 1 + (nearby ? 5 : 0) + (ends.some(n => other.ends.includes(n)) ? 12 : 0)
        + (edge.text && edge.text === other.text ? 12 : 0);
    }
    edge.index = cost.indexOf(Math.min(...cost));
    edge.color = path.style.stroke || palette[edge.index];

    // Keep the original markers at their native size. A wider invisible path handles pointing.
    const hit = document.createElementNS(svg.namespaceURI, 'path');
    hit.setAttribute('d', path.getAttribute('d'));
    if (path.hasAttribute('transform')) hit.setAttribute('transform', path.getAttribute('transform'));
    hit.setAttribute('class', 'keen-er-hit');
    path.parentNode.prepend(hit);
    const halo = hit.cloneNode();
    halo.setAttribute('class', 'keen-er-halo');
    path.before(halo);
    const accent = hit.cloneNode();
    accent.setAttribute('class', 'keen-er-accent');
    if (path.classList.contains('edge-pattern-dashed')) {
      accent.style.vectorEffect = 'none';
      accent.style.strokeDasharray = getComputedStyle(path).strokeDasharray;
    }
    path.before(accent);
    edge.parts = [path, accent, label].filter(Boolean);
    for (const item of edge.parts) {
      item.style.setProperty('--relation', edge.color);
      item.classList.add('keen-er-part');
    }
    const single = { edges: [edge] };
    for (const item of [hit, path, label].filter(Boolean)) targets.set(item, single);
    // Index only direct relationships. A self-reference has two ends on the same table.
    for (const node of new Set(ends)) {
      if (!targets.has(node)) {
        node.classList.add('keen-er-node');
        targets.set(node, { focus: node, edges: [] });
      }
      targets.get(node).edges.push(edge);
    }
  }

  let active = null, pinned = null, press = null;
  const frames = new Map();
  const pulses = [];
  function pin(selection) {
    pinned = selection;
    highlight(selection);
    for (const pulse of pulses) pulse.remove();
    pulses.length = 0;
    if (!selection) return;
    for (const {path} of selection.edges) {
      const pulse = document.createElementNS(svg.namespaceURI, 'path');
      pulse.setAttribute('class', 'keen-er-pulse');
      pulse.setAttribute('d', path.getAttribute('d'));
      if (path.hasAttribute('transform')) pulse.setAttribute('transform', path.getAttribute('transform'));
      path.after(pulse);
      pulses.push(pulse);
    }
  }
  function highlight(selection) {
    if (active === selection) return;
    for (const edge of active?.edges || []) {
      for (const part of edge.parts) part.classList.remove('keen-selected');
    }
    for (const [node, frame] of frames) {
      node.classList.remove('keen-end', 'keen-focus');
      node.style.removeProperty('--trace');
      frame.remove();
    }
    frames.clear();
    active = selection;
    svg.classList.toggle('keen-tracing', !!selection);
    if (!selection) return;

    for (const edge of selection.edges) {
      for (const part of edge.parts) part.classList.add('keen-selected');
      for (const node of edge.ends) {
        if (frames.has(node)) continue;
        node.classList.add('keen-end');
        if (node === selection.focus) node.classList.add('keen-focus');
        else node.style.setProperty('--trace', edge.color);
        const frame = document.createElementNS(svg.namespaceURI, 'rect');
        const bounds = node.getBBox();
        for (const key of ['x', 'y', 'width', 'height']) frame.setAttribute(key, bounds[key]);
        frame.setAttribute('class', 'keen-er-frame');
        node.append(frame);
        frames.set(node, frame);
      }
    }
  }
  const target = event => targets.get(event.target.closest('.keen-er-hit, .keen-er-part, .keen-er-node')) || null;
  viewport.addEventListener('pointermove', event => {
    if (press || pinned || event.buttons) return;
    highlight(target(event));
  });
  viewport.addEventListener('pointerleave', () => highlight(pinned));
  // The viewport captures pointers for panning. Remember the original target and ignore drags.
  viewport.addEventListener('pointerdown', event => {
    if (event.button === 0) press = {x:event.clientX, y:event.clientY, selection:target(event)};
  });
  viewport.addEventListener('pointerup', event => {
    if (press && Math.hypot(event.clientX - press.x, event.clientY - press.y) < 4) {
      pin(press.selection === pinned ? null : press.selection);
    }
    press = null;
  });
  viewport.addEventListener('lostpointercapture', () => { press = null; });
}
