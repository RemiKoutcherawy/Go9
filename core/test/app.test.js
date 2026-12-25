import { assert, assertEquals } from "@std/assert";
import * as G from "../engine.js";
import { TEXTS } from "../../web/i18n.js";
const KEY = "go9.v3";
// DOM minimal : de quoi exécuter app.js sans navigateur, donc sans worker.
const load = async (saved, tag, key = KEY, language = "fr-FR", worker = undefined) => {
  const els = {}, store = new Map([[key, JSON.stringify(saved)]]);
  const element = () => ({ textContent: "", innerHTML: "", addEventListener(type, f) { if (type === "close") this.onClose = f; }, setAttribute() {}, dataset: {}, showModal() {}, close() {} });
  globalThis.document = { getElementById: id => els[id] ??= element(), querySelectorAll: () => [], documentElement: {}, addEventListener() {}, activeElement: null };
  Object.defineProperty(globalThis, "navigator", { configurable: true, value: { language } });
  Object.defineProperty(globalThis, "localStorage", { configurable: true, value: { getItem: k => store.get(k) ?? null, setItem: (k, v) => store.set(k, v) } });
  globalThis.Worker = worker;
  await import(`../../web/app.js?${tag}`);
  return { els, state: () => JSON.parse(store.get(KEY)), game: () => JSON.parse(store.get(KEY)).game };
};
const until = async cond => {
  for (let i = 0; i < 200 && !cond(); i++) await new Promise(r => setTimeout(r, 50));
  assert(cond(), "délai dépassé");
};
const oldMarks = { dead: {}, score: { territory: { 1: [], 2: [] }, seki: [], black: 0, white: 6.5 } };
const game = { moves: [G.pt(4, 4), G.pt(2, 2)], human: 1, komi: 6.5, stones: 0, strength: 3, over: false, levelAtStart: 4, marks: oldMarks };
Deno.test("une ancienne sauvegarde avec pierres mortes se recharge", async () => {
  const { els, game: saved } = await load({ level: 4, showDead: true, showScore: true, game }, "reprise");
  assert(els.stones.innerHTML.includes('href="#sW"'), "goban dessiné");
  await until(() => els.score.textContent.startsWith("Score :"));
  els.bPass.onclick();
  await until(() => !els.bPass.disabled || els.bPass.hidden);
  assertEquals(saved().marks, null);
  assertEquals(saved().scoring, null);
  await until(() => els.score.textContent.startsWith("Score :"));
  await new Promise(r => setTimeout(r, 2500));
});
Deno.test("le score d'une partie finie revient après rechargement", async () => {
  const { els } = await load({ level: 4, showDead: true, showScore: true, game: { ...game, over: true } }, "finie");
  await until(() => els.score.textContent.startsWith("Score :"));
});
Deno.test("une sauvegarde de l'ancienne échelle repart de 12 kyu", async () => {
  const { els, state } = await load({ level: 14, showScore: false, showDead: false, stats: [{ won: true, tie: false, level: 13 }], game }, "ancienne", "go9.v2");
  assertEquals([state().level, state().force, state().stats], [0, G.FORCE_START, [{ won: true, tie: false }]]);
  assertEquals([state().game.stones, state().game.human], [4, 1]);
  assert(els.level.textContent.startsWith("12 kyu"));
  await until(() => !els.bPass.disabled);
});
const finished = (level, moves) => ({ level, force: 0, game: { ...game, ...G.levelSetup(level), levelAtStart: level, strength: 1, moves } });
Deno.test("une défaite fait descendre d'un kyu, sans passer sous 12 kyu", async () => {
  for (const [level, next] of [[4, 3], [0, 0]]) {
    const { els, state } = await load(finished(level, level ? [] : [G.pt(4, 4)]), `defaite${level}`);
    els.bResign.onclick();
    assertEquals(state().level, next);
  }
});
Deno.test("une victoire fait monter d'un kyu, sans dépasser 3 kyu", async () => {
  // Le joueur a toute la partie : un mur de sa couleur, puis deux passes et le score accepté.
  for (const [level, next] of [[4, 5], [9, 9]]) {
    const { human, stones } = G.levelSetup(level);
    const wall = [], other = G.PASS;
    for (let y = 0; y < 9; y++) for (const x of [3, 5]) wall.push(G.pt(x, y));
    const moves = wall.flatMap(p => [p, other]);
    const { els, state } = await load(finished(level, [...moves, G.PASS, G.PASS]), `victoire${level}`);
    await until(() => els.sResult.textContent);
    assert(els.sResult.textContent.startsWith(human === 1 ? "Noir" : "Blanc"), `${stones} pierres : ${els.sResult.textContent}`);
    els.dScore.onClose();
    assertEquals(state().level, next);
    assertEquals(els.status.textContent.includes("Félicitations"), level === G.LEVEL_CEIL);
  }
});
Deno.test("avec Blanc à égalité, l'ordinateur commence", async () => {
  const { els, game: saved } = await load({ level: 5, force: 0 }, "blanc");
  assertEquals(saved().human, 2);
  await until(() => saved().moves.length === 1 && !els.bPass.disabled);
  assert(els.bUndo.disabled, "aucun coup du joueur à annuler");
});
Deno.test("le worker analyse une partie terminée", async () => {
  const sent = [];
  globalThis.onmessage = null;
  globalThis.postMessage = m => sent.push(m);
  await import("../../web/worker.js");
  globalThis.onmessage({ data: { id: 7, kind: "analyse", moves: [G.pt(4, 4), G.PASS, G.PASS], komi: 6.5, stones: 0, seed: 3 } });
  assertEquals(sent[0].id, 7);
  assertEquals(sent[0].ownership.length, G.SIZE);
  globalThis.onmessage = null;
});
Deno.test("la langue suit le navigateur, puis le choix du joueur", async () => {
  const { els, state } = await load({ level: 4, game }, "langue", KEY, "en-US");
  assert(els.level.textContent.includes("you play Black"));
  assertEquals(els.status.textContent, "Your turn.");
  els.oLanguage.onchange({ target: { value: "fr" } });
  assertEquals(els.status.textContent, "À vous de jouer.");
  assertEquals(state().language, "fr");
});
Deno.test("les textes sont complets dans les deux langues", () => {
  for (const key of Object.keys(TEXTS.fr)) {
    assert(TEXTS.fr[key] && TEXTS.en[key], key);
    assertEquals(typeof TEXTS.en[key], typeof TEXTS.fr[key]);
  }
  const start = G.levelSetup(0);
  assertEquals([TEXTS.fr.level(start), TEXTS.en.level(start)], ["12 kyu · vous jouez Noir · 4 pierres de handicap", "12 kyu · you play Black · 4 handicap stones"]);
  assertEquals([TEXTS.fr.outcome(true, 1.5), TEXTS.en.outcome(false, null)], ["Gagné de 1,5 point.", "Lost by resignation."]);
  assertEquals([TEXTS.fr.games(2, 1, 1), TEXTS.en.games(1, 0, 0)], ["2 parties jouées, 1 victoire, 1 égalité.", "1 game played, 0 win."]);
  assertEquals([TEXTS.fr.hintLine(5, "eye", 0.5), TEXTS.en.hintLine(0, "", 0)], ["Conseil : faire un œil. Vos chances : 50 %.", "Hint: pass, no move gains anything."]);
});
Deno.test("jouer interrompt l'analyse en cours sans retarder l'ordinateur", async () => {
  const workers = [];
  class FakeWorker {
    constructor() { this.sent = []; workers.push(this); }
    postMessage(m) { this.sent.push(m); }
    terminate() { this.stopped = true; }
  }
  const { els } = await load({ level: 4, showScore: true, game }, "interruption", KEY, "fr-FR", FakeWorker);
  const [engine, analyst] = workers;
  assertEquals(analyst.sent.map(m => m.kind), ["analyse"]);
  els.bPass.onclick();
  assert(analyst.stopped, "analyse interrompue");
  assertEquals(engine.sent.map(m => m.kind), ["genmove"]);
});
