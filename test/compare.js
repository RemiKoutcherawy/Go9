const G = require("../engine.js");
const { Board, play, PASS, BLACK, WHITE } = G;
const games = +(process.argv[2] || 10), level = +(process.argv[3] || 14), first = +(process.argv[4] || 0), komi = 6.5;
const game = (knBlack, seed) => {
  const b = new Board(), hist = new Set([b.hash]);
  let n = 0;
  while (b.passes < 2 && n++ < 160) {
    const kn = b.turn === BLACK ? knBlack : !knBlack;
    const r = G.genmove(b, { level, komi, seed: seed + n, history: hist, knowledge: kn });
    if (r.resign) return b.turn === BLACK ? WHITE : BLACK;
    if (!play(b, r.move)) play(b, PASS);
    hist.add(b.hash);
  }
  const r = G.genmove(b, { level: 20, komi, seed, knowledge: false });
  return G.territoryScore(b, G.deadStones(b, r.ownership), komi).margin > 0 ? BLACK : WHITE;
};
let wins = 0;
const t0 = Date.now();
for (let i = first; i < first + games; i++) {
  const knBlack = i % 2 === 0, w = game(knBlack, 1000 + i * 7919);
  if ((w === BLACK) === knBlack) wins++;
  console.log(`partie ${i + 1} : connaissances avec ${knBlack ? "Noir" : "Blanc"}, gagnant ${w === BLACK ? "Noir" : "Blanc"}`);
}
console.log(`connaissances ${wins} / ${games} au niveau ${G.rankName(level)} en ${Math.round((Date.now() - t0) / 1000)} s`);
