import { assert, assertEquals } from "@std/assert";
import * as G from "../engine.js";
const KEY = "go9.v2";
// DOM minimal : de quoi exécuter app.js sans navigateur, donc sans worker.
const load = async (saved, tag) => {
  const els = {}, store = new Map([[KEY, JSON.stringify(saved)]]);
  const element = () => ({ textContent: "", innerHTML: "", addEventListener() {}, setAttribute() {}, showModal() {}, close() {} });
  globalThis.document = { getElementById: id => els[id] ??= element(), addEventListener() {}, activeElement: null };
  Object.defineProperty(globalThis, "localStorage", { configurable: true, value: { getItem: k => store.get(k) ?? null, setItem: (k, v) => store.set(k, v) } });
  globalThis.Worker = undefined;
  await import(`../../web/app.js?${tag}`);
  return { els, game: () => JSON.parse(store.get(KEY)).game };
};
const until = async cond => {
  for (let i = 0; i < 200 && !cond(); i++) await new Promise(r => setTimeout(r, 50));
  assert(cond(), "délai dépassé");
};
const oldMarks = { dead: {}, score: { territory: { 1: [], 2: [] }, seki: [], black: 0, white: 6.5 } };
const game = { moves: [G.pt(4, 4), G.pt(2, 2)], human: 1, komi: 6.5, stones: 0, strength: 3, over: false, levelAtStart: 12, marks: oldMarks };
Deno.test("une ancienne sauvegarde avec pierres mortes se recharge", async () => {
  const { els, game: saved } = await load({ level: 12, showDead: true, showScore: true, game }, "reprise");
  assert(els.board.innerHTML.includes("url(#gW)"), "goban dessiné");
  await until(() => els.score.textContent.startsWith("Score :"));
  els.bPass.onclick();
  await until(() => !els.bPass.disabled || els.bPass.hidden);
  assertEquals(saved().marks, null);
  assertEquals(saved().scoring, null);
  await until(() => els.score.textContent.startsWith("Score :"));
  await new Promise(r => setTimeout(r, 2500));
});
Deno.test("le score d'une partie finie revient après rechargement", async () => {
  const { els } = await load({ level: 12, showDead: true, showScore: true, game: { ...game, over: true } }, "finie");
  await until(() => els.score.textContent.startsWith("Score :"));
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
