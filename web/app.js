import * as G from "./core/engine.js";
import { TEXTS, pickLanguage } from "./i18n.js";
{
  const byId = id => document.getElementById(id);
  const ui = {
    bGear: byId("bGear"),
    level: byId("level"),
    score: byId("score"),
    board: byId("board"),
    status: byId("status"),
    bPass: byId("bPass"),
    bUndo: byId("bUndo"),
    bResign: byId("bResign"),
    bSuggest: byId("bSuggest"),
    bNext: byId("bNext"),
    dOpts: byId("dOpts"),
    oScore: byId("oScore"),
    oDead: byId("oDead"),
    oLevel: byId("oLevel"),
    oForce: byId("oForce"),
    oLanguage: byId("oLanguage"),
    oScoreLine: byId("oScoreLine"),
    oStats: byId("oStats"),
    oClose: byId("oClose"),
    dScore: byId("dScore"),
    sBody: byId("sBody"),
    sResult: byId("sResult"),
    sAccept: byId("sAccept"),
    sDispute: byId("sDispute")
  };
  const M = 40, STEP = 55, KEY = "go9.v3", OLD_KEY = "go9.v2";
  const svg = ui.board;
  const pending = new Map();
  const REPLY_DELAY = 150;
  let S, prefs, T = TEXTS.fr, shown = null, say = null, reqId = 0, thinking = false, kbd = false;
  const setupOf = (level = prefs.level) => G.levelSetup(level);
  const loadPrefs = () => {
    try {
      const saved = JSON.parse(localStorage.getItem(KEY));
      if (saved) return saved;
      // Ancienne échelle à 17 niveaux : seuls les réglages et le bilan sont repris, le parcours commence à 12 kyu.
      const old = JSON.parse(localStorage.getItem(OLD_KEY)) || {};
      return { showScore: old.showScore, showDead: old.showDead, stats: Array.isArray(old.stats) ? old.stats.map(({ won, tie }) => ({ won, tie })) : [] };
    } catch { return {}; }
  };
  const save = () => {
    try { localStorage.setItem(KEY, JSON.stringify({ level: prefs.level, force: prefs.force, language: prefs.language, game: { ...S, marks: null, scoring: null }, showScore: !!prefs.showScore, showDead: !!prefs.showDead, stats: prefs.stats || [] })); } catch { /* stockage indisponible : la partie continue sans sauvegarde */ }
  };
  const fresh = () => {
    const setup = setupOf();
    return { moves: [], human: setup.human, komi: setup.komi, stones: setup.stones, strength: G.FORCES[prefs.force].strength, over: false, result: "", hint: 0, cursor: G.pt(4, 4), scoring: null, marks: null, resume: 0 };
  };
  const build = () => G.replay(S.moves, S.stones || 0);
  const mover = i => {
    const first = (S.stones || 0) >= 2 ? 2 : 1;
    return i % 2 === 0 ? first : 3 - first;
  };
  const xy = p => [M + G.px(p) * STEP, M + G.py(p) * STEP];
  const grain = (() => {
    const r = G.makeRng(42), out = [];
    for (let i = 0; i < 26; i++) {
      const y = r() * 520, a = 6 + r() * 14, f = 0.006 + r() * 0.01, ph = r() * 6;
      let d = `M0 ${y.toFixed(1)}`;
      for (let x = 20; x <= 520; x += 20) d += ` L${x} ${(y + a * Math.sin(x * f + ph)).toFixed(1)}`;
      out.push(`<path d="${d}" stroke="#7a4a17" stroke-opacity="${(0.06 + r() * 0.1).toFixed(2)}" stroke-width="${(1 + r() * 3).toFixed(1)}" fill="none"/>`);
    }
    return out.join("");
  })();
  const stoneShapes = ["B", "W"].map(c => `<g id="s${c}"><ellipse cx="3" cy="4" rx="25" ry="24" fill="#000" fill-opacity=".3"/><circle r="25.5" fill="url(#g${c})"/></g>`).join("");
  const defs = `<defs><linearGradient id="wood" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#e2b565"/><stop offset="1" stop-color="#c58e3e"/></linearGradient><radialGradient id="gB" cx=".35" cy=".3" r=".8"><stop offset="0" stop-color="#707070"/><stop offset=".5" stop-color="#262626"/><stop offset="1" stop-color="#050505"/></radialGradient><radialGradient id="gW" cx=".35" cy=".3" r=".85"><stop offset="0" stop-color="#ffffff"/><stop offset=".6" stop-color="#ece7dc"/><stop offset="1" stop-color="#b9b2a3"/></radialGradient>${stoneShapes}</defs>`;
  const grid = Array.from({ length: 9 }, (_, i) => {
    const a = M + i * STEP, end = M + 8 * STEP;
    return `<path d="M${M} ${a}H${end}M${a} ${M}V${end}" stroke="#3d2a14" stroke-width="${i % 8 ? 1.2 : 2}"/>`;
  }).join("");
  const hoshi = [[2, 2], [6, 2], [4, 4], [2, 6], [6, 6]].map(([x, y]) => `<circle cx="${M + x * STEP}" cy="${M + y * STEP}" r="4" fill="#3d2a14"/>`).join("");
  svg.innerHTML = `${defs}<rect width="520" height="520" rx="8" fill="url(#wood)"/>${grain}${grid}${hoshi}<g id="stones"></g><rect id="cursor" x="-100" y="-100" width="54" height="54" rx="6" fill="none" stroke="#ffd2c4" stroke-width="3" pointer-events="none"/><circle id="ghost" r="25" cx="-100" cy="-100" opacity=".45" pointer-events="none"/>`;
  const stones = byId("stones"), cursor = byId("cursor"), ghost = byId("ghost");
  const drawCursor = () => {
    const [x, y] = kbd && document.activeElement === svg && S.cursor ? xy(S.cursor) : [-73, -73];
    cursor.setAttribute("x", x - 27);
    cursor.setAttribute("y", y - 27);
  };
  const hideGhost = () => ghost.setAttribute("cx", "-100");
  let drawn = "";
  const statusLine = text => {
    say = text;
    ui.status.textContent = text();
  };
  const stoneMarkup = (p, color, dead) => {
    const [x, y] = xy(p), shape = color === 1 ? "B" : "W";
    if (!dead) return `<use href="#s${shape}" x="${x}" y="${y}"/>`;
    return `<use href="#s${shape}" x="${x}" y="${y}" opacity=".45"/><path d="M${x - 10} ${y - 10}L${x + 10} ${y + 10}M${x + 10} ${y - 10}L${x - 10} ${y + 10}" stroke="#e4572e" stroke-width="4" stroke-linecap="round"/>`;
  };
  const sekiMarkup = p => {
    const [x, y] = xy(p);
    return `<circle cx="${x}" cy="${y}" r="6" fill="none" stroke="#e4572e" stroke-width="2.5"/>`;
  };
  const territoryMarkup = (p, fill) => {
    const [x, y] = xy(p);
    return `<rect x="${x - 9}" y="${y - 9}" width="18" height="18" rx="2" fill="${fill}" stroke="#3d2a14" stroke-width="1"/>`;
  };
  const scoreMarkup = ({ seki, territory }) => [...seki.map(sekiMarkup), ...territory[1].map(p => territoryMarkup(p, "#111")), ...territory[2].map(p => territoryMarkup(p, "#fff"))];
  const lastMarkup = p => {
    const [x, y] = xy(p);
    return `<circle cx="${x}" cy="${y}" r="8" fill="#e4572e"/>`;
  };
  const hintMarkup = p => {
    const [x, y] = xy(p);
    return `<circle cx="${x}" cy="${y}" r="22" fill="none" stroke="#e4572e" stroke-width="4" stroke-dasharray="6 5"/>`;
  };
  const stonesLayer = b => {
    const sc = S.scoring || S.marks, review = !!S.scoring && !S.over;
    const dead = sc && (review || prefs.showDead) ? sc.dead : new Set();
    const parts = G.POINTS.filter(p => b.c[p] === 1 || b.c[p] === 2).map(p => stoneMarkup(p, b.c[p], dead.has(p)));
    if (sc && (review || prefs.showScore)) parts.push(...scoreMarkup(sc.score));
    if (b.last > 0 && b.c[b.last]) parts.push(lastMarkup(b.last));
    if (S.hint) parts.push(hintMarkup(S.hint));
    return parts.join("");
  };
  const render = () => {
    const { b } = build();
    shown = b;
    const layer = stonesLayer(b);
    if (layer !== drawn) {
      drawn = layer;
      stones.innerHTML = layer;
    }
    ghost.setAttribute("fill", `url(#g${b.turn === 1 ? "B" : "W"})`);
    hideGhost();
    drawCursor();
    ui.level.textContent = T.level(setupOf(S.over ? prefs.level : (S.levelAtStart ?? prefs.level)));
    const myTurn = !S.over && !thinking && !S.scoring && b.turn === S.human;
    ui.bPass.hidden = S.over;
    ui.bUndo.hidden = S.over;
    ui.bSuggest.hidden = S.over;
    ui.bResign.hidden = S.over;
    ui.bNext.hidden = !S.over;
    ui.bPass.disabled = !myTurn;
    ui.bSuggest.disabled = !myTurn;
    ui.bResign.disabled = !myTurn;
    ui.bUndo.disabled = S.over || thinking || !S.moves.some((_, i) => mover(i) === S.human);
    ui.bNext.disabled = thinking;
  };
  const openWorker = () => {
    try {
      const w = new Worker(new URL("./worker.js", import.meta.url), { type: "module" });
      w.onmessage = e => { const r = pending.get(e.data.id); pending.delete(e.data.id); r?.(e.data); };
      w.onerror = () => {
        worker = null;
        analyst = null;
        for (const [, r] of pending) {
          r({ move: 0, ownership: null });
        }
        pending.clear();
      };
      return w;
    } catch { return null; }
  };
  let worker = openWorker(), analyst = worker && openWorker(), background = 0, timer = 0;
  const cancelBackground = () => {
    clearTimeout(timer);
    if (!pending.delete(background) || !analyst) return;
    analyst.terminate();
    analyst = openWorker();
  };
  const ask = (kind, inBackground = false) => {
    cancelBackground();
    const msg = { id: ++reqId, kind, moves: S.moves, komi: S.komi, level: S.strength, stones: S.stones, seed: (Date.now() & 0xffffff) | 1 };
    if (inBackground) background = msg.id;
    const target = inBackground ? analyst : worker;
    if (target) return new Promise(res => { pending.set(msg.id, res); target.postMessage(msg); });
    return new Promise(res => {
      const id = setTimeout(() => res(G.answer(msg, true)), 30);
      if (inBackground) timer = id;
    });
  };
  // Lance une tâche asynchrone sans l'attendre ; en cas d'erreur, l'interface est débloquée au lieu de rester figée.
  const launch = task => {
    task().catch(err => {
      console.error(err);
      thinking = false;
      render();
      statusLine(() => T.error);
    });
  };
  const afterMove = () => {
    const { b } = build();
    render();
    if (S.over || S.scoring) return;
    if (b.passes >= 2 && S.moves.length - (S.resume || 0) >= 2) { launch(startScoring); return; }
    if (b.turn !== S.human) { launch(engineTurn); return; }
    const last = S.moves[S.moves.length - 1];
    if (last === G.PASS) statusLine(() => T.computerPasses);
    else statusLine(() => T.yourTurn);
    if (prefs.showScore || prefs.showDead) launch(refreshMarks);
  };
  const engineTurn = async () => {
    thinking = true;
    render();
    statusLine(() => T.thinking);
    const t0 = Date.now(), at = S.moves.length;
    const r = await ask("genmove");
    await new Promise(res => setTimeout(res, Math.max(0, REPLY_DELAY - (Date.now() - t0))));
    thinking = false;
    if (S.moves.length !== at || S.over) return render();
    if (r.resign) {
      finish(S.human, true);
      return;
    }
    const { b } = build();
    const m = r.move && G.wouldBeLegal(b, r.move, b.turn) ? r.move : G.PASS;
    S.moves.push(m);
    save();
    afterMove();
  };
  const humanPlay = p => {
    if (S.over || thinking || S.scoring) return;
    const { b } = build();
    if (b.turn !== S.human) return;
    if (p !== G.PASS) {
      if (b.c[p] === 1 || b.c[p] === 2) return;
      const t = b.clone();
      if (p === b.ko) return statusLine(() => T.ko);
      if (!G.play(t, p)) return statusLine(() => T.illegal);
    }
    S.moves.push(p);
    S.hint = 0;
    save();
    afterMove();
  };
  const startScoring = async () => {
    thinking = true;
    render();
    statusLine(() => T.twoPasses);
    const r = await ask("analyse");
    thinking = false;
    if (S.over) return render();
    const { b } = build();
    if (b.passes < 2) return afterMove();
    const own = r.ownership || new Array(G.SIZE).fill(0);
    const dead = G.deadStones(b, own), score = G.territoryScore(b, dead, S.komi, own);
    S.scoring = { dead, score };
    render();
    const rows = [[T.territory, score.territory[1].length, score.territory[2].length], [T.prisoners, score.prisoners[1], score.prisoners[2]], [T.komi, 0, T.number(S.komi)], [T.total, T.number(score.black), T.number(score.white)]];
    ui.sBody.innerHTML = rows.map(r => `<tr><th scope="row">${r[0]}</th><td>${r[1]}</td><td>${r[2]}</td></tr>`).join("");
    const m = Math.abs(score.margin);
    const result = () => m === 0 ? T.tie : T.wins(score.margin > 0, m);
    ui.sResult.textContent = result();
    statusLine(() => T.scored(result()));
    ui.dScore.showModal();
  };
  // Fermer la fenêtre du score sans contester (Échap compris) vaut acceptation.
  ui.dScore.addEventListener("close", () => {
    if (!S.scoring || S.over) return;
    const margin = S.scoring.score.margin, leader = margin > 0 ? G.BLACK : G.WHITE;
    finish(margin === 0 ? 0 : leader, false);
  });
  ui.sAccept.onclick = () => ui.dScore.close();
  ui.sDispute.onclick = () => {
    S.scoring = null;
    S.marks = null;
    const { b } = build();
    if (b.turn !== S.human) S.moves.push(G.PASS);
    S.resume = S.moves.length;
    save();
    ui.dScore.close();
    render();
    statusLine(() => T.continues);
    if (prefs.showScore || prefs.showDead) launch(refreshMarks);
  };
  // Le niveau qui en résulte est affiché en tête de page : le message ne donne que l'issue.
  const resultLine = game => {
    if (!game.outcome) return game.resultLine || T.over;
    const { winner, margin, completed } = game.outcome;
    const sentence = winner === 0 ? T.tie : T.outcome(winner === game.human, margin);
    return completed ? `${sentence} ${T.completed}` : sentence;
  };
  const finish = (winner, byResign) => {
    if (S.over) return;
    const tie = winner === 0;
    const won = !tie && winner === S.human;
    const before = prefs.level;
    S.over = true;
    const color = winner === G.BLACK ? "B" : "W", suffix = byResign ? "R" : "";
    S.result = tie ? "0" : `${color}+${suffix}`;
    prefs.stats = [...(prefs.stats || []), { won, tie, kyu: setupOf(before).kyu, strength: S.strength }];
    if (!tie) prefs.level = Math.max(G.LEVEL_FLOOR, Math.min(G.LEVEL_CEIL, prefs.level + (won ? 1 : -1)));
    S.outcome = { winner, margin: byResign ? null : Math.abs(S.scoring.score.margin), completed: won && before === G.LEVEL_CEIL };
    save();
    render();
    statusLine(() => resultLine(S));
    fillOptions();
  };
  const newGame = () => {
    S = fresh();
    S.levelAtStart = prefs.level;
    save();
    afterMove();
  };
  ui.bGear.onclick = () => { fillOptions(); ui.dOpts.showModal(); if (prefs.showScore || prefs.showDead) launch(refreshMarks); };
  ui.oClose.onclick = () => ui.dOpts.close();
  ui.oScore.onchange = e => { prefs.showScore = e.target.checked; save(); fillOptions(); launch(refreshMarks); };
  ui.oDead.onchange = e => { prefs.showDead = e.target.checked; save(); launch(refreshMarks); };
  // Une force choisie en cours de partie attend la partie suivante, sauf si le joueur n'a encore rien joué.
  ui.oForce.onchange = e => {
    prefs.force = Number(e.target.value);
    if (!S.over && !thinking && !S.moves.some((_, i) => mover(i) === S.human)) S.strength = G.FORCES[prefs.force].strength;
    save();
  };
  const suggestMove = async () => {
    if (S.over || thinking || S.scoring) return;
    const { b } = build();
    if (b.turn !== S.human) return;
    thinking = true;
    render();
    statusLine(() => T.searching);
    const at = S.moves.length;
    const r = await ask("hint");
    thinking = false;
    if (S.moves.length !== at || S.over) return render();
    S.hint = r.move || 0;
    render();
    statusLine(() => T.hintLine(r.move, r.reason, r.chance));
    if (prefs.showScore || prefs.showDead) launch(refreshMarks);
  };
  ui.bSuggest.onclick = () => launch(suggestMove);
  ui.bPass.onclick = () => humanPlay(G.PASS);
  ui.bResign.onclick = () => {
    if (S.over || thinking || S.scoring) return;
    finish(3 - S.human, true);
  };
  ui.bNext.onclick = () => { if (S.over) newGame(); };
  ui.bUndo.onclick = () => {
    if (thinking || S.over || S.scoring) return;
    let i = S.moves.length;
    while (i > 0 && mover(i - 1) !== S.human) i--;
    if (i === 0) return;
    S.moves = S.moves.slice(0, i - 1);
    S.resume = Math.min(S.resume || 0, S.moves.length);
    S.scoring = null;
    S.marks = null;
    S.hint = 0;
    save();
    afterMove();
  };
  const fillOptions = () => {
    ui.oScore.checked = !!prefs.showScore;
    ui.oDead.checked = !!prefs.showDead;
    ui.oLevel.textContent = T.level(setupOf());
    ui.oForce.value = String(prefs.force);
    ui.oLanguage.value = prefs.language;
    const st = prefs.stats || [];
    const wins = st.filter(g => g.won).length;
    const ties = st.filter(g => g.tie).length;
    ui.oStats.textContent = st.length ? T.games(st.length, wins, ties) : T.noGames;
    const sc = S.scoring || S.marks;
    const line = sc ? T.scoreLine(sc.score.black, sc.score.white) : T.scorePending;
    ui.score.hidden = !prefs.showScore;
    ui.score.textContent = prefs.showScore ? line : "";
    ui.oScoreLine.hidden = !prefs.showScore || !sc;
    ui.oScoreLine.textContent = ui.oScoreLine.hidden ? "" : line;
  };
  let markSeq = 0;
  const refreshMarks = async () => {
    if (!prefs.showScore && !prefs.showDead) { cancelBackground(); S.marks = null; render(); fillOptions(); return; }
    if (S.scoring) { S.marks = S.scoring; render(); fillOptions(); return; }
    const seq = ++markSeq, at = S.moves.length, game = S;
    const r = await ask("analyse", true);
    if (seq !== markSeq || S !== game || S.moves.length !== at) return;
    const { b } = build();
    const own = r.ownership || new Array(G.SIZE).fill(0);
    const dead = G.deadStones(b, own);
    S.marks = { dead, score: G.territoryScore(b, dead, S.komi, own) };
    render();
    fillOptions();
  };
  const pointAt = e => {
    const m = svg.getScreenCTM();
    if (!m) return 0;
    const q = new DOMPoint(e.clientX, e.clientY).matrixTransform(m.inverse());
    const x = Math.round((q.x - M) / STEP), y = Math.round((q.y - M) / STEP);
    return x >= 0 && x < 9 && y >= 0 && y < 9 ? G.pt(x, y) : 0;
  };
  svg.addEventListener("click", e => { const p = pointAt(e); if (p) { S.cursor = p; humanPlay(p); } });
  svg.addEventListener("pointermove", e => {
    const p = pointAt(e);
    if (!p || shown.c[p] || S.over || thinking || shown.turn !== S.human || e.pointerType === "touch") return hideGhost();
    const [x, y] = xy(p);
    ghost.setAttribute("cx", x);
    ghost.setAttribute("cy", y);
  });
  svg.addEventListener("pointerleave", hideGhost);
  svg.addEventListener("blur", () => { kbd = false; drawCursor(); });
  svg.addEventListener("keydown", e => {
    const d = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key];
    if (d) {
      e.preventDefault();
      const x = Math.max(0, Math.min(8, G.px(S.cursor) + d[0])), y = Math.max(0, Math.min(8, G.py(S.cursor) + d[1]));
      S.cursor = G.pt(x, y);
      kbd = true;
      drawCursor();
    } else if (e.key === "Enter" || e.key === " ") { e.preventDefault(); humanPlay(S.cursor); }
  });
  document.addEventListener("keydown", e => {
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "z") { e.preventDefault(); if (!S.over) ui.bUndo.click(); }
  });
  const translate = () => {
    T = TEXTS[prefs.language];
    document.documentElement.lang = prefs.language;
    for (const el of document.querySelectorAll("[data-text]")) el.textContent = T[el.dataset.text];
    for (const el of document.querySelectorAll("[data-label]")) el.setAttribute("aria-label", T[el.dataset.label]);
    ui.bGear.title = T.options;
    ui.oForce.innerHTML = T.forces.map((label, i) => `<option value="${i}">${label}</option>`).join("");
  };
  ui.oLanguage.onchange = e => {
    prefs.language = e.target.value;
    translate();
    save();
    render();
    fillOptions();
    ui.status.textContent = say();
  };
  const start = () => {
    prefs = loadPrefs();
    prefs.language = pickLanguage(prefs.language, navigator.language);
    translate();
    prefs.level = Number.isInteger(prefs.level) ? Math.max(G.LEVEL_FLOOR, Math.min(G.LEVEL_CEIL, prefs.level)) : G.LEVEL_START;
    prefs.force = G.FORCES[prefs.force] ? prefs.force : G.FORCE_START;
    prefs.stats = Array.isArray(prefs.stats) ? prefs.stats : [];
    prefs.showScore = !!prefs.showScore;
    prefs.showDead = !!prefs.showDead;
    const g = prefs.game;
    delete prefs.game;
    if (g && Array.isArray(g.moves) && !g.over) {
      S = { ...fresh(), ...g, scoring: null, marks: null, hint: 0, over: false, levelAtStart: g.levelAtStart ?? prefs.level };
      afterMove();
    } else if (g?.over) {
      S = { ...fresh(), ...g, scoring: null, marks: null, over: true, levelAtStart: g.levelAtStart ?? prefs.level };
      render();
      statusLine(() => resultLine(S));
      if (prefs.showScore || prefs.showDead) launch(refreshMarks);
    } else {
      newGame();
    }
    fillOptions();
  };
  start();
  try {
    await navigator.serviceWorker?.register(new URL("./sw.js", import.meta.url));
  } catch (error) {
    console.warn(error);
  }
}
