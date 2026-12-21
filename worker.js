importScripts("engine.js");
const G = self.GoEngine;
const rebuild = moves => {
  const b = new G.Board(), hist = new Set([b.hash]);
  for (const m of moves) { if (!G.play(b, m)) G.play(b, G.PASS); hist.add(b.hash); }
  return [b, hist];
};
onmessage = e => {
  const { id, kind, moves, komi, level, seed } = e.data;
  const [b, hist] = rebuild(moves);
  if (kind === "genmove") postMessage({ id, ...G.genmove(b, { level, komi, seed, history: hist }) });
  else if (kind === "hint") postMessage({ id, ...G.genmove(b, { level: 30, komi, seed, history: hist, playouts: 8000, timeMs: 5000 }) });
  else if (kind === "analyse") {
    const r = G.search(b, { komi, playouts: 4000, timeMs: 4000, seed, history: hist });
    postMessage({ id, ownership: Array.from(r.ownership), playouts: r.playouts });
  }
};
