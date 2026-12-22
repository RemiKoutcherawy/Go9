import * as G from "./engine.js";
{
  const $ = id => document.getElementById(id);
  const M = 40, STEP = 55, KEY = "go9.v2";
  const svg = $("board");
  const pending = new Map();
  let S, prefs, worker = null, reqId = 0, thinking = false, kbd = false;
  const setupOf = (level = prefs.level) => G.levelSetup(level);
  const loadPrefs = () => {
    try { return JSON.parse(localStorage.getItem(KEY)) || {}; } catch { return {}; }
  };
  const save = () => {
    try { localStorage.setItem(KEY, JSON.stringify({ level: prefs.level, game: S, showScore: !!prefs.showScore, showDead: !!prefs.showDead, stats: prefs.stats || [] })); } catch { return; }
  };
  const fresh = () => {
    const setup = setupOf();
    return { moves: [], human: 1, komi: setup.komi, stones: setup.stones, strength: setup.strength, over: false, result: "", hint: 0, cursor: G.pt(4, 4), scoring: null, settled: false };
  };
  const build = upto => {
    const b = new G.Board(), hist = new Set();
    G.placeHandicap(b, S.stones || 0);
    hist.add(b.hash);
    for (const m of S.moves.slice(0, upto ?? S.moves.length)) { if (!G.play(b, m)) G.play(b, G.PASS); hist.add(b.hash); }
    return { b, hist };
  };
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
  const defs = `<defs><linearGradient id="wood" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#e2b565"/><stop offset="1" stop-color="#c58e3e"/></linearGradient><radialGradient id="gB" cx=".35" cy=".3" r=".8"><stop offset="0" stop-color="#707070"/><stop offset=".5" stop-color="#262626"/><stop offset="1" stop-color="#050505"/></radialGradient><radialGradient id="gW" cx=".35" cy=".3" r=".85"><stop offset="0" stop-color="#ffffff"/><stop offset=".6" stop-color="#ece7dc"/><stop offset="1" stop-color="#b9b2a3"/></radialGradient></defs>`;
  const statusLine = text => { $("status").textContent = text; };
  const render = () => {
    const { b } = build(), parts = [defs, `<rect width="520" height="520" rx="8" fill="url(#wood)"/>`, grain];
    for (let i = 0; i < 9; i++) {
      const a = M + i * STEP;
      parts.push(`<line x1="${M}" y1="${a}" x2="${M + 8 * STEP}" y2="${a}" stroke="#3d2a14" stroke-width="${i % 8 ? 1.2 : 2}"/><line x1="${a}" y1="${M}" x2="${a}" y2="${M + 8 * STEP}" stroke="#3d2a14" stroke-width="${i % 8 ? 1.2 : 2}"/>`);
    }
    for (const [x, y] of [[2, 2], [6, 2], [4, 4], [2, 6], [6, 6]]) parts.push(`<circle cx="${M + x * STEP}" cy="${M + y * STEP}" r="4" fill="#3d2a14"/>`);
    const sc = S.scoring || S.marks;
    const showDead = !!prefs.showDead, showScore = !!prefs.showScore;
    for (const p of G.POINTS) {
      const v = b.c[p];
      if (v !== 1 && v !== 2) continue;
      const [x, y] = xy(p), dead = showDead && sc && sc.dead.has(p);
      parts.push(`<g opacity="${dead ? 0.45 : 1}"><ellipse cx="${x + 3}" cy="${y + 4}" rx="25" ry="24" fill="#000" fill-opacity=".3"/><circle cx="${x}" cy="${y}" r="25.5" fill="url(#g${v === 1 ? "B" : "W"})"/></g>`);
      if (dead) parts.push(`<path d="M${x - 10} ${y - 10}L${x + 10} ${y + 10}M${x + 10} ${y - 10}L${x - 10} ${y + 10}" stroke="#e4572e" stroke-width="4" stroke-linecap="round"/>`);
    }
    if (showScore && sc) for (const p of sc.score.seki) {
      const [x, y] = xy(p);
      parts.push(`<circle cx="${x}" cy="${y}" r="6" fill="none" stroke="#e4572e" stroke-width="2.5"/>`);
    }
    if (showScore && sc) for (const col of [1, 2]) for (const p of sc.score.territory[col]) {
      const [x, y] = xy(p);
      parts.push(`<rect x="${x - 9}" y="${y - 9}" width="18" height="18" rx="2" fill="${col === 1 ? "#111" : "#fff"}" stroke="#3d2a14" stroke-width="1"/>`);
    }
    if (b.last > 0 && b.c[b.last]) {
      const [x, y] = xy(b.last);
      parts.push(`<circle cx="${x}" cy="${y}" r="8" fill="#e4572e"/>`);
    }
    if (S.hint) {
      const [x, y] = xy(S.hint);
      parts.push(`<circle cx="${x}" cy="${y}" r="22" fill="none" stroke="#e4572e" stroke-width="4" stroke-dasharray="6 5"/>`);
    }
    if (kbd && document.activeElement === svg && S.cursor) {
      const [x, y] = xy(S.cursor);
      parts.push(`<rect x="${x - 27}" y="${y - 27}" width="54" height="54" rx="6" fill="none" stroke="#ffd2c4" stroke-width="3"/>`);
    }
    parts.push(`<circle id="ghost" r="25" cx="-100" cy="-100" fill="url(#g${b.turn === 1 ? "B" : "W"})" opacity=".45" pointer-events="none"/>`);
    svg.innerHTML = parts.join("");
    $("level").textContent = setupOf(S.over ? prefs.level : (S.levelAtStart ?? prefs.level)).label;
    const myTurn = !S.over && !thinking && !S.scoring && b.turn === S.human;
    $("bPass").hidden = S.over;
    $("bUndo").hidden = S.over;
    $("bSuggest").hidden = S.over;
    $("bResign").hidden = S.over;
    $("bNext").hidden = !S.over;
    $("bPass").disabled = !myTurn;
    $("bSuggest").disabled = !myTurn;
    $("bResign").disabled = !myTurn;
    $("bUndo").disabled = S.over || thinking || !S.moves.some((_, i) => mover(i) === S.human);
    $("bNext").disabled = thinking;
  };
  const ask = (kind, extra) => {
    const msg = { id: ++reqId, kind, moves: S.moves, komi: S.komi, level: S.strength, stones: S.stones, seed: (Date.now() & 0xffffff) | 1, ...extra };
    if (worker) return new Promise(res => { pending.set(msg.id, res); worker.postMessage(msg); });
    return new Promise(res => setTimeout(() => {
      const { b, hist } = build();
      if (kind === "analyse") { const r = G.search(b, { komi: S.komi, playouts: 1500, timeMs: 2000, seed: msg.seed, history: hist }); res({ ownership: Array.from(r.ownership) }); }
      else if (kind === "hint") res(G.genmove(b, { level: 30, komi: S.komi, seed: msg.seed, history: hist, timeMs: 2500, playouts: 3000 }));
      else res(G.genmove(b, { level: S.strength, komi: S.komi, seed: msg.seed, history: hist, timeMs: 700 }));
    }, 30));
  };
  try {
    worker = new Worker(new URL("./worker.js", import.meta.url), { type: "module" });
    worker.onmessage = e => { const r = pending.get(e.data.id); pending.delete(e.data.id); r && r(e.data); };
    worker.onerror = () => { worker = null; for (const [, r] of pending) r({ move: 0, ownership: null }); pending.clear(); };
  } catch { worker = null; }
  const commit = () => { save(); };
  const afterMove = () => {
    const { b } = build();
    render();
    if (S.over || S.scoring) return;
    if (b.passes >= 2 && S.moves.length >= 2) return startScoring();
    if (b.turn !== S.human) return engineTurn();
    const last = S.moves[S.moves.length - 1];
    if (last === G.PASS) statusLine("L'ordinateur passe.");
    else statusLine("À vous de jouer.");
    if (prefs.showScore || prefs.showDead) refreshMarks();
  };
  const engineTurn = async () => {
    thinking = true;
    render();
    statusLine("L'ordinateur réfléchit…");
    const t0 = Date.now(), at = S.moves.length;
    const r = await ask("genmove");
    await new Promise(res => setTimeout(res, Math.max(0, 280 - (Date.now() - t0))));
    thinking = false;
    if (S.moves.length !== at || S.over) return render();
    if (r.resign) {
      finish(S.human, true);
      statusLine(`L'ordinateur abandonne. ${S.resultLine}`);
      return;
    }
    const { b } = build();
    const m = r.move && G.wouldBeLegal(b, r.move, b.turn) ? r.move : G.PASS;
    S.moves.push(m);
    commit();
    afterMove();
  };
  const humanPlay = p => {
    if (S.over || thinking || S.scoring) return;
    const { b } = build();
    if (b.turn !== S.human) return;
    if (p !== G.PASS) {
      if (b.c[p] === 1 || b.c[p] === 2) return;
      const t = b.clone();
      if (p === b.ko) return statusLine("Coup interdit : ko.");
      if (!G.play(t, p)) return statusLine("Coup interdit.");
    }
    S.moves.push(p);
    S.hint = 0;
    commit();
    afterMove();
  };
  const startScoring = async () => {
    thinking = true;
    render();
    statusLine("Deux passes…");
    const r = await ask("analyse");
    thinking = false;
    if (S.over) return render();
    const { b } = build();
    if (b.passes < 2) return afterMove();
    const own = r.ownership || new Array(G.SIZE).fill(0);
    const dead = G.deadStones(b, own), score = G.territoryScore(b, dead, S.komi);
    S.scoring = { dead, score };
    if (score.margin === 0) return finish(0, false);
    finish(score.margin > 0 ? 1 : 2, false);
  };
  const resultSentence = (won, stayed, label, tie) => {
    if (tie) return stayed ? `Égalité. Le niveau reste ${label}.` : `Égalité. ${label}.`;
    if (won) return stayed ? `Gagné. Le niveau reste ${label}.` : `Gagné. ${label}.`;
    return stayed ? `Perdu. Le niveau reste ${label}.` : `Perdu. ${label}.`;
  };
  const finish = (winner, byResign) => {
    if (S.over || S.settled) return;
    const tie = winner === 0;
    const won = !tie && winner === S.human;
    const before = prefs.level;
    S.over = true;
    S.settled = true;
    S.result = tie ? "0" : `${winner === 1 ? "B" : "W"}+${byResign ? "R" : ""}`;
    prefs.stats = [...(prefs.stats || []), { won, tie, level: before }];
    if (!tie) prefs.level = Math.max(G.LEVEL_FLOOR, Math.min(G.LEVEL_CEIL, prefs.level + (won ? 2 : -1)));
    const stayed = prefs.level === before;
    const label = setupOf().label;
    S.resultLine = resultSentence(won, stayed, label, tie);
    commit();
    render();
    statusLine(S.resultLine);
    fillOptions();
  };
  const newGame = () => {
    S = fresh();
    S.levelAtStart = prefs.level;
    S.marks = null;
    commit();
    afterMove();
  };
  $("bGear").onclick = () => { fillOptions(); $("dOpts").showModal(); if (prefs.showScore || prefs.showDead) refreshMarks(); };
  $("oClose").onclick = () => $("dOpts").close();
  $("oScore").onchange = e => { prefs.showScore = e.target.checked; save(); fillOptions(); refreshMarks(); };
  $("oDead").onchange = e => { prefs.showDead = e.target.checked; save(); refreshMarks(); };
  $("bSuggest").onclick = async () => {
    if (S.over || thinking || S.scoring) return;
    const { b } = build();
    if (b.turn !== S.human) return;
    thinking = true;
    render();
    statusLine("Recherche d'un coup…");
    const at = S.moves.length;
    const r = await ask("hint");
    thinking = false;
    if (S.moves.length !== at || S.over) return render();
    S.hint = r.move || 0;
    render();
    statusLine(S.hint ? "Coup conseillé." : "Conseil : passer.");
  };
  $("bPass").onclick = () => humanPlay(G.PASS);
  $("bResign").onclick = () => {
    if (S.over || thinking || S.scoring) return;
    finish(3 - S.human, true);
  };
  $("bNext").onclick = () => { if (S.over) newGame(); };
  $("bUndo").onclick = () => {
    if (thinking || S.over || S.settled) return;
    let i = S.moves.length;
    while (i > 0 && mover(i - 1) !== S.human) i--;
    if (i === 0) return;
    S.moves = S.moves.slice(0, i - 1);
    S.scoring = null;
    S.marks = null;
    S.hint = 0;
    commit();
    afterMove();
  };
  const fillOptions = () => {
    $("oScore").checked = !!prefs.showScore;
    $("oDead").checked = !!prefs.showDead;
    $("oLevel").textContent = `Niveau : ${setupOf().label}`;
    const st = prefs.stats || [];
    const wins = st.filter(g => g.won).length;
    const ties = st.filter(g => g.tie).length;
    $("oStats").textContent = st.length ? `${st.length} partie${st.length > 1 ? "s" : ""} jouée${st.length > 1 ? "s" : ""}, ${wins} victoire${wins > 1 ? "s" : ""}${ties ? `, ${ties} égalité${ties > 1 ? "s" : ""}` : ""}.` : "Aucune partie jouée.";
    const sc = S.scoring || S.marks;
    const f = v => String(v).replace(".", ",");
    if (prefs.showScore && sc) {
      const line = `Score : Noir ${f(sc.score.black)}, Blanc ${f(sc.score.white)}.`;
      $("oScoreLine").hidden = false;
      $("oScoreLine").textContent = line;
      $("score").hidden = false;
      $("score").textContent = line;
    } else if (prefs.showScore) {
      $("oScoreLine").hidden = true;
      $("oScoreLine").textContent = "";
      $("score").hidden = false;
      $("score").textContent = "Score…";
    } else {
      $("oScoreLine").hidden = true;
      $("oScoreLine").textContent = "";
      $("score").hidden = true;
      $("score").textContent = "";
    }
  };
  let markSeq = 0;
  const refreshMarks = async () => {
    if (!prefs.showScore && !prefs.showDead) { S.marks = null; render(); fillOptions(); return; }
    if (S.scoring) { S.marks = S.scoring; render(); fillOptions(); return; }
    const seq = ++markSeq, at = S.moves.length;
    const r = await ask("analyse");
    if (seq !== markSeq || S.moves.length !== at || S.over) return;
    const { b } = build();
    const own = r.ownership || new Array(G.SIZE).fill(0);
    const dead = G.deadStones(b, own);
    S.marks = { dead, score: G.territoryScore(b, dead, S.komi) };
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
    const g = $("ghost"), p = pointAt(e);
    if (!g) return;
    const { b } = build();
    if (!p || b.c[p] || S.over || thinking || b.turn !== S.human || e.pointerType === "touch") { g.setAttribute("cx", -100); return; }
    const [x, y] = xy(p);
    g.setAttribute("cx", x); g.setAttribute("cy", y);
  });
  svg.addEventListener("pointerleave", () => { const g = $("ghost"); g && g.setAttribute("cx", -100); });
  svg.addEventListener("blur", () => { if (kbd) { kbd = false; render(); } });
  svg.addEventListener("keydown", e => {
    const d = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key];
    if (d) {
      e.preventDefault();
      const x = Math.max(0, Math.min(8, G.px(S.cursor) + d[0])), y = Math.max(0, Math.min(8, G.py(S.cursor) + d[1]));
      S.cursor = G.pt(x, y);
      kbd = true;
      render();
    } else if (e.key === "Enter" || e.key === " ") { e.preventDefault(); humanPlay(S.cursor); }
  });
  document.addEventListener("keydown", e => {
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "z") { e.preventDefault(); if (!S.over) $("bUndo").click(); }
  });
  const start = () => {
    prefs = loadPrefs();
    prefs.level = Number.isInteger(prefs.level) ? Math.max(G.LEVEL_FLOOR, Math.min(G.LEVEL_CEIL, prefs.level)) : G.LEVEL_START;
    prefs.stats = Array.isArray(prefs.stats) ? prefs.stats : [];
    prefs.showScore = !!prefs.showScore;
    prefs.showDead = !!prefs.showDead;
    const g = prefs.game;
    delete prefs.game;
    if (g && Array.isArray(g.moves) && !g.over) {
      const setup = setupOf(Number.isInteger(g.levelAtStart) ? g.levelAtStart : prefs.level);
      S = { ...fresh(), ...g, stones: g.stones ?? setup.stones, komi: g.komi ?? setup.komi, strength: g.strength ?? setup.strength, scoring: null, hint: 0, over: false, settled: false, levelAtStart: g.levelAtStart ?? prefs.level };
      afterMove();
    } else if (g && g.over) {
      S = { ...fresh(), ...g, scoring: null, over: true, settled: true, levelAtStart: g.levelAtStart ?? prefs.level };
      render();
      const label = setupOf().label;
      statusLine(g.resultLine || `Partie terminée. ${label}.`);
      if (prefs.showScore || prefs.showDead) refreshMarks();
    } else {
      newGame();
    }
    fillOptions();
  };
  start();
}
