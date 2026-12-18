// Use Mermaid's parsed relationships. Only the temporary render input gets layout hints.
function keenDiagramLayout(source, {nodes, edges}) {
  if (nodes.length < 3 || nodes.some(n => n.isGroup || n.parentId)) return source;
  const children = new Map(nodes.map(n => [n.id, []]));
  const hint = setting => '---\nconfig:\n  elk:\n    ' + setting + '\n---\n';

  if (/^\s*(?:flowchart|graph)\b/i.test(source)) {
    // Rank branches from their entry. A join must wait for its longest upstream path.
    const incoming = new Map(nodes.map(n => [n.id, 0]));
    for (const edge of edges) {
      if (edge.arrowTypeStart !== 'none' || edge.arrowTypeEnd !== 'arrow_point') return source;
      children.get(edge.start).push(edge.end);
      incoming.set(edge.end, incoming.get(edge.end) + 1);
    }
    if (![...children.values()].some(list => new Set(list).size > 1)) return source;
    const queue = nodes.map(n => n.id).filter(id => !incoming.get(id));
    for (const id of queue) {
      for (const next of children.get(id)) {
        incoming.set(next, incoming.get(next) - 1);
        if (!incoming.get(next)) queue.push(next);
      }
    }
    return queue.length === nodes.length ? hint('layeringStrategy: LONGEST_PATH_SOURCE') + source : source;
  }

  // Only a one-to-many relation can suggest ownership. Resolve competing parents
  // by the child's FK and the parent's name. Equal evidence leaves the child free.
  const byId = new Map(nodes.map(n => [n.id, n]));
  const candidates = new Map();
  const many = type => type === 'zero_or_more' || type === 'one_or_more';
  for (const edge of edges) {
    const reverse = many(edge.arrowTypeStart);
    if (edge.start === edge.end || reverse === many(edge.arrowTypeEnd)) continue;
    const parent = byId.get(reverse ? edge.end : edge.start);
    const child = byId.get(reverse ? edge.start : edge.end);
    const key = edge.label.trim().toLowerCase();
    const fk = child.attributes.some(a => a.name.toLowerCase() === key && a.keys.includes('FK'));
    // Prefer e.g. report_id -> sales_report over shared code lookups.
    const ownerKey = key.endsWith('_id') && ('_' + parent.label.toLowerCase()).endsWith('_' + key.slice(0, -3));
    const score = Number(fk) * 2 + Number(ownerKey);
    const best = candidates.get(child.id);
    if (!best || score > best.score) candidates.set(child.id, {score, parent: parent.id});
    else if (score === best.score && parent.id !== best.parent) best.parent = null;
  }

  const owned = new Set();
  for (const {id} of nodes) {
    const parent = candidates.get(id)?.parent;
    if (parent) {
      children.get(parent).push(id);
      owned.add(id);
    }
  }
  if (!owned.size) return source;
  // Stable pre-order keeps each family together, even with interleaved declarations.
  const order = [];
  const stack = nodes.map(n => n.id).filter(id => !owned.has(id)).reverse();
  while (stack.length) {
    const id = stack.pop();
    order.push(id);
    for (const child of children.get(id).reverse()) stack.push(child);
  }
  if (order.length !== nodes.length) return source;
  if (order.some((id, i) => id !== nodes[i].id)) {
    const names = order.map(id => byId.get(id).label);
    // Never interpolate aliases, quoted names or other Mermaid syntax.
    if (!names.every(name => /^[A-Za-z_][A-Za-z_0-9]*$/.test(name))) return source;
    source = source.replace(/^\s*erDiagram[ \t]*\r?\n/i, header => header + names.join('\n') + '\n');
  }
  return hint('forceNodeModelOrder: true') + source;
}

async function keenDiagramSource(source) {
  // Leave author config, explicit clusters and other diagram types to Mermaid.
  if (!/^\s*(?:erDiagram|(?:flowchart|graph)\s+(?:TD|TB|BT|LR|RL))[ \t]*\r?\n/i.test(source)
      || /%%\{|^\s*subgraph\b/im.test(source) || source.length > 100000) return source;
  try {
    const diagram = await mermaid.mermaidAPI.getDiagramFromText(source);
    const prepared = keenDiagramLayout(source, diagram.db.getData());
    return prepared.length <= 100000 ? prepared : source;
  } catch {
    return source;
  }
}
