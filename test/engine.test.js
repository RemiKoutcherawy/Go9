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
Deno.test("SGF", () => {
  for (const p of [pt(0, 0), pt(8, 8), pt(4, 2)]) assertEquals(G.fromSgf(G.toSgf(p)), p);
  assertEquals(G.fromSgf(""), PASS);
  assertEquals(G.toCoord(pt(3, 5)), "D4");
});
Deno.test("genmove joue un coup légal", () => {
  const b = new Board();
  seq(b, [[4, 4], [2, 2]]);
  const r = G.genmove(b, { level: 10, komi: 6.5, seed: 3, history: new Set([b.hash]) });
  assert(r.move === PASS || G.wouldBeLegal(b, r.move, b.turn));
  assertEquals(r.ownership.length, G.SIZE);
});
Deno.test("handicap et échelle de niveau", () => {
  const b = new Board();
  G.placeHandicap(b, 5);
  assertEquals(b.turn, WHITE);
  assertEquals(b.c[pt(4, 4)], BLACK);
  assertEquals(G.levelSetup(G.LEVEL_START).stones, 5);
  assertEquals(G.levelSetup(G.LEVEL_FLOOR).stones, 9);
  assertEquals(G.levelSetup(G.LEVEL_START - 1).stones, 6);
  assertEquals(G.levelSetup(9).label, "25 kyu");
  assertEquals(G.levelSetup(G.LEVEL_CEIL).label, "6 dan");
  assert(G.levelPlayouts(0) >= 1500, "plancher de simulations");
  assert(G.levelPlayouts(12) > G.levelPlayouts(0));
  assert(G.levelPlayouts(30) > G.levelPlayouts(12));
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
});
