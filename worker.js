import * as G from "./engine.js";
const rebuild = (moves, stones) => {
  const b = new G.Board();
  G.placeHandicap(b, stones || 0);
  const hist = new Set([b.hash]);
  for (const m of moves) { if (!G.play(b, m)) G.play(b, G.PASS); hist.add(b.hash); }
  return [b, hist];
};
onmessage = e => {
  const { id, kind, moves, komi, level, seed, stones } = e.data;
  const [b, hist] = rebuild(moves, stones);
  if (kind === "genmove") postMessage({ id, ...G.genmove(b, { level, komi, seed, history: hist, timeMs: 700 }) });
  else if (kind === "hint") postMessage({ id, ...G.genmove(b, { level: 30, komi, seed, history: hist, playouts: 6000, timeMs: 3500 }) });
  else if (kind === "analyse") {
    const r = G.search(b, { komi, playouts: 4000, timeMs: 4000, seed, history: hist });
    postMessage({ id, ownership: Array.from(r.ownership), playouts: r.playouts });
  }
};
