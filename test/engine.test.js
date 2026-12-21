const G = require("../engine.js");
const assert = require("assert");
const { Board, play, pt, PASS, BLACK, WHITE } = G;
const seq = (b, ms) => ms.forEach(m => assert(play(b, m === "pass" ? PASS : pt(m[0], m[1])), "illegal " + m));
{
  const b = new Board();
  seq(b, [[1, 0], [0, 0], [0, 1]]);
  assert.strictEqual(b.c[pt(0, 0)], 0);
  assert.strictEqual(b.caps[BLACK], 1);
  assert(!play(b, pt(0, 0)), "suicide refused");
}
{
  const b = new Board();
  seq(b, [[1, 0], [2, 0], [0, 1], [3, 1], [1, 2], [2, 2], [5, 5], [1, 1], [2, 1]]);
  assert.strictEqual(b.c[pt(1, 1)], 0);
  assert(!play(b, pt(1, 1)), "ko refused");
  seq(b, [[7, 7], [6, 6]]);
  assert(play(b, pt(1, 1)), "ko retake after threat");
}
{
  const b = new Board();
  const t = G.territoryScore(b, new Set(), 6.5);
  assert.strictEqual(t.margin, -6.5);
}
{
  const b = new Board();
  for (let y = 0; y < 9; y++) { b.c[pt(4, y)] = BLACK; }
  for (let y = 0; y < 9; y++) { b.c[pt(5, y)] = WHITE; }
  const t = G.territoryScore(b, new Set(), 0);
  assert.strictEqual(t.black, 36);
  assert.strictEqual(t.white, 27);
  const alive = G.bensonAlive(b, BLACK);
  assert.strictEqual(alive.size, 0);
}
{
  const b = new Board();
  for (const [x, y] of [[1, 0], [1, 1], [0, 2], [1, 2], [2, 2], [3, 2], [3, 1], [3, 0]]) b.c[pt(x, y)] = BLACK;
  const alive = G.bensonAlive(b, BLACK);
  assert.strictEqual(alive.size, 8, "two eyes alive");
}
{
  const b = new Board();
  for (const [x, y] of [[1, 0], [1, 1], [1, 2], [1, 3], [0, 3]]) b.c[pt(x, y)] = BLACK;
  for (const [x, y] of [[0, 1], [2, 0], [2, 1], [2, 2], [2, 3], [2, 4], [1, 4], [0, 4]]) b.c[pt(x, y)] = WHITE;
  const t = G.territoryScore(b, new Set(), 6.5);
  assert.strictEqual(t.seki.length, 6, "seki groups");
  assert(!t.territory[1].includes(pt(0, 0)) && !t.territory[2].includes(pt(0, 0)), "dame in seki is neutral");
  assert.strictEqual(t.territory[2].length, 81 - 13 - 2);
}
const t0 = Date.now();
const r = G.search(new Board(), { playouts: 20000, timeMs: 60000, komi: 6.5 });
console.log("playouts/s", Math.round(r.playouts / ((Date.now() - t0) / 1000)));
function game(levelA, levelB, seed, komi) {
  const b = new Board(), hist = new Set([b.hash]);
  let n = 0;
  while (b.passes < 2 && n++ < 200) {
    const lv = b.turn === BLACK ? levelA : levelB;
    const res = lv < 0 ? null : G.genmove(b, { level: lv, komi, seed: seed + n, history: hist });
    let m;
    if (!res) {
      const legal = G.POINTS.filter(p => G.wouldBeLegal(b, p, b.turn) && !G.isEyeish(b, p, b.turn));
      m = legal.length ? legal[Math.floor(Math.random() * legal.length)] : PASS;
    } else {
      if (res.resign) return b.turn === BLACK ? WHITE : BLACK;
      m = res.move;
    }
    if (!play(b, m)) play(b, PASS);
    hist.add(b.hash);
  }
  const res = G.genmove(b, { level: 20, komi, seed });
  const s = G.territoryScore(b, G.deadStones(b, res.ownership), komi);
  return s.margin > 0 ? BLACK : WHITE;
}
const games = +(process.argv[2] || 2);
let w = 0;
for (let i = 0; i < games; i++) if (game(i % 2 ? -1 : 12, i % 2 ? 12 : -1, i * 97 + 1, 0) === (i % 2 ? WHITE : BLACK)) w++;
console.log("level12 vs random", w, "/", games);
let w2 = 0;
for (let i = 0; i < games; i++) if (game(i % 2 ? 2 : 16, i % 2 ? 16 : 2, i * 31 + 5, 0) === (i % 2 ? WHITE : BLACK)) w2++;
console.log("level16 vs level2", w2, "/", games);
console.log("ok");
