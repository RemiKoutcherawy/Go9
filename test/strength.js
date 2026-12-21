import * as G from "../engine.js";
const { Board, play, PASS, BLACK, WHITE } = G;
const games = +(Deno.args[0] || 4), komi = 6.5;
const t0 = Date.now(), r = G.search(new Board(), { playouts: 20000, timeMs: 60000, komi });
console.log(`simulations par seconde : ${Math.round(r.playouts / ((Date.now() - t0) / 1000))}`);
const game = (levelBlack, levelWhite, seed) => {
  const b = new Board(), hist = new Set([b.hash]), rng = G.makeRng(seed);
  let n = 0;
  while (b.passes < 2 && n++ < 200) {
    const lv = b.turn === BLACK ? levelBlack : levelWhite;
    let m;
    if (lv < 0) {
      const legal = G.POINTS.filter(p => G.wouldBeLegal(b, p, b.turn) && !G.isEyeish(b, p, b.turn));
      m = legal.length ? legal[Math.floor(rng() * legal.length)] : PASS;
    } else {
      const res = G.genmove(b, { level: lv, komi, seed: seed + n, history: hist });
      if (res.resign) return b.turn === BLACK ? WHITE : BLACK;
      m = res.move;
    }
    if (!play(b, m)) play(b, PASS);
    hist.add(b.hash);
  }
  const res = G.genmove(b, { level: 20, komi, seed });
  return G.territoryScore(b, G.deadStones(b, res.ownership), komi).margin > 0 ? BLACK : WHITE;
};
const match = (strong, weak, label) => {
  let w = 0;
  for (let i = 0; i < games; i++) {
    const strongBlack = i % 2 === 0, winner = strongBlack ? game(strong, weak, i * 97 + 1) : game(weak, strong, i * 97 + 1);
    if ((winner === BLACK) === strongBlack) w++;
  }
  console.log(`${label} : ${w} / ${games}`);
};
match(12, -1, "niveau 13 kyu contre aléatoire");
match(16, 2, "niveau 9 kyu contre 23 kyu");
