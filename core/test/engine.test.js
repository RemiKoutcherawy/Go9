import { assert, assertEquals, assertNotEquals } from "@std/assert";
import * as G from "../engine.js";
const { Board, play, pt, PASS, BLACK, WHITE } = G;
const seq = (b, ms) => ms.forEach(m => assert(play(b, m === "pass" ? PASS : pt(m[0], m[1])), `coup illégal ${m}`));
const mk = (bl, wh, turn) => {
  const b = new Board();
  bl.forEach(([x, y]) => b.c[pt(x, y)] = BLACK);
  wh.forEach(([x, y]) => b.c[pt(x, y)] = WHITE);
  b.turn = turn; b.moves = 10;
  return b;
};
Deno.test("capture et suicide", () => {
  const b = new Board();
  seq(b, [[1, 0], [0, 0], [0, 1]]);
  assertEquals(b.c[pt(0, 0)], 0);
  assertEquals(b.caps[BLACK], 1);
  assert(!play(b, pt(0, 0)), "suicide refusé");
});
Deno.test("ko", () => {
  const b = new Board();
  seq(b, [[1, 0], [2, 0], [0, 1], [3, 1], [1, 2], [2, 2], [5, 5], [1, 1], [2, 1]]);
  assertEquals(b.c[pt(1, 1)], 0);
  assert(!play(b, pt(1, 1)), "reprise immédiate refusée");
  seq(b, [[7, 7], [6, 6]]);
  assert(play(b, pt(1, 1)), "reprise après une menace");
});
Deno.test("score japonais", () => {
  assertEquals(G.territoryScore(new Board(), new Set(), 6.5).margin, -6.5);
  const b = new Board();
  for (let y = 0; y < 9; y++) { b.c[pt(4, y)] = BLACK; b.c[pt(5, y)] = WHITE; }
  const t = G.territoryScore(b, new Set(), 0);
  assertEquals(t.black, 36);
  assertEquals(t.white, 27);
});
Deno.test("territoires d'une région encore ouverte", () => {
  const b = mk([[2, 4]], [[6, 4]], BLACK), own = new Array(G.SIZE).fill(0);
  for (const p of G.POINTS) own[p] = G.px(p) < 4 ? 0.8 : G.px(p) > 4 ? -0.8 : 0.1;
  const open = G.territoryScore(b, new Set(), 6.5, own);
  assertEquals([open.territory[1].length, open.territory[2].length], [35, 35]);
  const strict = G.territoryScore(b, new Set(), 6.5);
  assertEquals([strict.territory[1].length, strict.territory[2].length], [0, 0]);
});
Deno.test("seki", () => {
  const b = mk([[1, 0], [1, 1], [1, 2], [1, 3], [0, 3]], [[0, 1], [2, 0], [2, 1], [2, 2], [2, 3], [2, 4], [1, 4], [0, 4]], BLACK);
  const t = G.territoryScore(b, new Set(), 6.5);
  assertEquals(t.seki.length, 6);
  assert(!t.territory[1].includes(pt(0, 0)) && !t.territory[2].includes(pt(0, 0)), "point de seki neutre");
  assertEquals(t.territory[2].length, 81 - 13 - 2);
});
Deno.test("vie inconditionnelle de Benson", () => {
  const wall = new Board();
  for (let y = 0; y < 9; y++) wall.c[pt(4, y)] = BLACK;
  assertEquals(G.bensonAlive(wall, BLACK).size, 0);
  const eyes = mk([[1, 0], [1, 1], [0, 2], [1, 2], [2, 2], [3, 2], [3, 1], [3, 0]], [], WHITE);
  assertEquals(G.bensonAlive(eyes, BLACK).size, 8);
});
Deno.test("échelles", () => {
  const t = G.tactical(mk([[3, 4], [4, 3], [5, 5]], [[4, 4]], BLACK), pt(4, 4));
  assertEquals(t.status, "unsettled");
  assertEquals(t.attack, pt(5, 4));
  assertEquals(G.tactical(mk([[3, 4], [4, 3], [5, 5]], [[4, 4], [7, 1], [1, 7]], BLACK), pt(4, 4)).status, "safe");
});
Deno.test("armées et yeux", () => {
  const A = G.analyze(mk([[1, 0], [1, 1], [0, 2], [1, 2], [2, 2], [3, 2], [3, 1], [3, 0]], [], WHITE));
  assertEquals(A.armies.length, 1);
  assertEquals(A.armies[0].code, 6);
  assertEquals(A.armies[0].eyes, 2);
  const D = G.analyze(mk([[2, 2], [3, 3], [5, 2]], [], WHITE));
  assertEquals(D.aid[pt(2, 2)], D.aid[pt(3, 3)]);
  assertNotEquals(D.aid[pt(2, 2)], D.aid[pt(5, 2)]);
});
Deno.test("coups motivés", () => {
  assertEquals(G.suggest(mk([[1, 0], [6, 6]], [[0, 0], [4, 4]], BLACK)).map.get(pt(0, 1)).reason, "capture");
  assertEquals(G.suggest(mk([[3, 4], [4, 3], [5, 5]], [[4, 4]], BLACK)).map.get(pt(5, 4)).reason, "ladder");
  assertEquals(G.suggest(mk([[3, 4], [4, 3], [5, 5]], [[4, 4]], WHITE)).map.get(pt(5, 4)).reason, "save");
});
Deno.test("genmove joue un coup légal", () => {
  const b = new Board();
  seq(b, [[4, 4], [2, 2]]);
  const r = G.genmove(b, { level: 4, komi: 6.5, seed: 3, history: new Set([b.hash]) });
  assert(r.move === PASS || G.wouldBeLegal(b, r.move, b.turn));
  assertEquals(r.ownership.length, G.SIZE);
  assert(r.chance >= 0 && r.chance <= 1, "chances du coup joué");
  assertEquals(typeof r.reason, "string");
});
Deno.test("handicap et échelle de niveau", () => {
  const b = new Board();
  G.placeHandicap(b, 5);
  assertEquals(b.turn, WHITE);
  assertEquals(b.c[pt(4, 4)], BLACK);
  assertEquals(b.moves, 0, "les pierres de handicap ne sont pas des coups");
  const path = [[12, 1, 4], [11, 1, 3], [10, 1, 2], [9, 1, 1], [8, 1, 0], [7, 2, 0], [6, 2, 1], [5, 2, 2], [4, 2, 3], [3, 2, 4]];
  assertEquals(G.LEVEL_CEIL - G.LEVEL_FLOOR + 1, path.length);
  path.forEach(([kyu, human, stones], i) => {
    const s = G.levelSetup(i);
    assertEquals([s.level, s.kyu, s.human, s.stones, s.komi], [i, kyu, human, stones, stones ? 0.5 : 6.5]);
    assertEquals(G.replay([], stones).b.turn, stones >= 2 ? WHITE : BLACK, "Blanc commence à partir de 2 pierres");
  });
  assertEquals(G.levelSetup(G.LEVEL_START).kyu, 12);
  assertEquals(G.levelSetup(0).label, "12 kyu · vous jouez Noir · 4 pierres de handicap");
  assertEquals(G.levelSetup(5).label, "7 kyu · vous jouez Blanc");
  assertEquals(G.levelSetup(6).label, "6 kyu · vous jouez Blanc · 1 pierre de handicap");
  assertEquals(G.levelSetup(99).level, G.LEVEL_CEIL);
  assertEquals(G.levelSetup(-1).level, G.LEVEL_FLOOR);
  for (const f of G.FORCES) assert(G.STRENGTHS[f.strength], f.label);
  for (let i = 1; i < G.STRENGTHS.length; i++) assert(G.STRENGTHS[i].playouts > G.STRENGTHS[i - 1].playouts);
});
Deno.test("au plancher, une capture évidente est jouée", () => {
  const b = new Board();
  seq(b, [[1, 0], [8, 8], [4, 4], [0, 0]]);
  const r = G.genmove(b, { level: 0, komi: 0.5, seed: 11, history: new Set([b.hash]), playouts: 400, timeMs: 2000 });
  assertEquals(r.move, pt(0, 1));
});
Deno.test("après une passe, l'ordinateur passe si rien d'utile ne reste", () => {
  const b = new Board();
  for (let y = 0; y < 9; y++) for (let x = 0; x < 4; x++) b.c[pt(x, y)] = BLACK;
  for (let y = 0; y < 9; y++) for (let x = 5; x < 9; x++) b.c[pt(x, y)] = WHITE;
  b.turn = BLACK;
  b.moves = 40;
  assert(play(b, PASS));
  const r = G.genmove(b, { level: 4, komi: 0.5, seed: 9, history: new Set([b.hash]), playouts: 200, timeMs: 1500 });
  assertEquals(r.move, PASS);
});
Deno.test("l'ordinateur abandonne s'il est trop en retard", () => {
  const open = new Board();
  G.placeHandicap(open, 5);
  const early = G.genmove(open, { level: 0, komi: 0.5, seed: 2, history: new Set([open.hash]), playouts: 80, timeMs: 800 });
  assert(!early.resign, "pas d'abandon au début d'une partie à handicap");
  const b = new Board();
  for (let y = 0; y < 9; y++) b.c[pt(4, y)] = BLACK;
  for (let y = 3; y < 6; y++) { b.c[pt(7, y)] = WHITE; b.c[pt(8, y)] = WHITE; }
  b.turn = WHITE;
  b.moves = 30;
  const r = G.genmove(b, { level: 0, komi: 0.5, seed: 5, history: new Set([b.hash]), playouts: 250, timeMs: 1500 });
  assert(r.resign, "abandon quand le score est perdu");
  const hint = G.genmove(b, { level: 0, komi: 0.5, seed: 5, history: new Set([b.hash]), playouts: 250, timeMs: 1500, resign: false });
  assert(!hint.resign, "le conseil n'abandonne jamais");
});
const at = s => pt("ABCDEFGHJ".indexOf(s[0]), 9 - s[1]);
const place = (bl, wh, turn) => {
  const xy = s => [G.px(at(s)), G.py(at(s))];
  return mk(bl.map(xy), wh.map(xy), turn);
};
const column = c => [1, 2, 3, 4, 5, 6, 7, 8, 9].map(y => c + y);
const deadInside = turn => {
  const b = place([...column("E"), "B8", "B6", "B4", "B2"], [...column("F"), "C7", "C3"], turn);
  b.moves = 40;
  return b;
};
Deno.test("après deux passes, les pierres mortes sont retirées du score", () => {
  for (const turn of [BLACK, WHITE]) {
    const b = deadInside(turn);
    b.passes = 2;
    const dead = G.deadStones(b, G.estimateOwnership(b, { komi: 6.5, playouts: 1500, timeMs: 20000, seed: 3 }));
    assertEquals([...dead].sort(), [at("C7"), at("C3")].sort());
    assertEquals(G.territoryScore(b, dead, 6.5).margin, 0.5);
    assertEquals(b.passes, 2, "la partie n'est pas modifiée");
  }
});
Deno.test("après une passe, la capture vise la bonne liberté", () => {
  const b = place(["B8", "A7", "B6", "D7", "E7"], ["B7", "H2"], WHITE);
  play(b, PASS);
  assertEquals(G.genmove(b, { level: 5, komi: 6.5, playouts: 200, timeMs: 20000, seed: 3 }).move, at("C7"));
});
Deno.test("une passe en début de partie ne fait pas passer l'ordinateur", () => {
  for (const stones of [0, 5]) for (const seed of [1, 2, 3]) {
    const b = new Board();
    G.placeHandicap(b, stones);
    if (stones) play(b, at("C5"));
    play(b, PASS);
    assertNotEquals(G.genmove(b, { level: 0, komi: stones ? 0.5 : 6.5, playouts: 400, timeMs: 20000, seed }).move, PASS);
  }
});
Deno.test("pas d'abandon si la recherche donne la partie gagnable", () => {
  const rows = ["OX.......", ".X.......", "XX.......", "OXXXXXX..", "OOOOOXX..", "...OXXXO.", "...OXXXO.", "...OOX.O.", ".....OO.."];
  const b = new Board();
  rows.forEach((r, y) => [...r].forEach((c, x) => { if (c !== ".") b.c[pt(x, y)] = c === "X" ? BLACK : WHITE; }));
  b.moves = 40;
  assert(!G.genmove(b, { level: 5, komi: 6.5, playouts: 1500, timeMs: 20000, seed: 3 }).resign);
});
Deno.test("une pierre déjà morte n'est pas capturée à la place du gros coup", () => {
  const b = place(["B9", "B8", "A8", "C8", "D8", "D7", "D6", "C5", "D4", "B4"], ["C9", "F8", "F7", "F6", "F4", "G5", "F3", "D2"], BLACK);
  b.c[at("D9")] = 0; b.moves = 24;
  assertNotEquals(G.genmove(b, { level: 7, komi: 6.5, playouts: 3000, timeMs: 20000, seed: 3 }).move, at("D9"));
});
Deno.test("après une passe, une pierre déjà morte n'est pas capturée", () => {
  const b = place([...column("E"), "B9", "A8", "B7", "C7", "D8"], [...column("F"), "B8"], WHITE);
  b.moves = 40;
  play(b, PASS);
  assertEquals(G.genmove(b, { level: 5, komi: 6.5, playouts: 2000, timeMs: 20000, seed: 3 }).move, PASS);
});
