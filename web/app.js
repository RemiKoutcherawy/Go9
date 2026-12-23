import * as G from "../core/engine.js";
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
  let S, prefs, worker = null, reqId = 0, thinking = false, kbd = false;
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
    try { localStorage.setItem(KEY, JSON.stringify({ level: prefs.level, force: prefs.force, game: { ...S, marks: null, scoring: null }, showScore: !!prefs.showScore, showDead: !!prefs.showDead, stats: prefs.stats || [] })); } catch { /* stockage indisponible : la partie continue sans sauvegarde */ }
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
  const defs = `<defs><linearGradient id="wood" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#e2b565"/><stop offset="1" stop-color="#c58e3e"/></linearGradient><radialGradient id="gB" cx=".35" cy=".3" r=".8"><stop offset="0" stop-color="#707070"/><stop offset=".5" stop-color="#262626"/><stop offset="1" stop-color="#050505"/></radialGradient><radialGradient id="gW" cx=".35" cy=".3" r=".85"><stop offset="0" stop-color="#ffffff"/><stop offset=".6" stop-color="#ece7dc"/><stop offset="1" stop-color="#b9b2a3"/></radialGradient></defs>`;
  const fmt = v => String(v).replace(".", ",");
  const percent = x => `${Math.round(x * 100)} %`;
  const statusLine = text => { ui.status.textContent = text; };
  const render = () => {
    const { b } = build(), parts = [defs, `<rect width="520" height="520" rx="8" fill="url(#wood)"/>`, grain];
    for (let i = 0; i < 9; i++) {
      const a = M + i * STEP;
      parts.push(`<line x1="${M}" y1="${a}" x2="${M + 8 * STEP}" y2="${a}" stroke="#3d2a14" stroke-width="${i % 8 ? 1.2 : 2}"/><line x1="${a}" y1="${M}" x2="${a}" y2="${M + 8 * STEP}" stroke="#3d2a14" stroke-width="${i % 8 ? 1.2 : 2}"/>`);
    }
    for (const [x, y] of [[2, 2], [6, 2], [4, 4], [2, 6], [6, 6]]) parts.push(`<circle cx="${M + x * STEP}" cy="${M + y * STEP}" r="4" fill="#3d2a14"/>`);
    const sc = S.scoring || S.marks;
    const review = !!S.scoring && !S.over, showDead = review || !!prefs.showDead, showScore = review || !!prefs.showScore;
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
    ui.level.textContent = setupOf(S.over ? prefs.level : (S.levelAtStart ?? prefs.level)).label;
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
  const ask = (kind, extra) => {
    const msg = { id: ++reqId, kind, moves: S.moves, komi: S.komi, level: S.strength, stones: S.stones, seed: (Date.now() & 0xffffff) | 1, ...extra };
    if (worker) return new Promise(res => { pending.set(msg.id, res); worker.postMessage(msg); });
    return new Promise(res => setTimeout(() => res(G.answer(msg, true)), 30));
  };
  try {
    worker = new Worker(new URL("./worker.js", import.meta.url), { type: "module" });
    worker.onmessage = e => { const r = pending.get(e.data.id); pending.delete(e.data.id); r && r(e.data); };
    worker.onerror = () => { worker = null; for (const [, r] of pending) r({ move: 0, ownership: null }); pending.clear(); };
  } catch { worker = null; }
  // Lance une tâche asynchrone sans l'attendre ; en cas d'erreur, l'interface est débloquée au lieu de rester figée.
  const launch = task => {
    task().catch(err => {
      console.error(err);
      thinking = false;
      render();
      statusLine("Erreur inattendue. Annulez le dernier coup ou rechargez la page.");
    });
  };
  const afterMove = () => {
    const { b } = build();
    render();
    if (S.over || S.scoring) return;
    if (b.passes >= 2 && S.moves.length - (S.resume || 0) >= 2) { launch(startScoring); return; }
    if (b.turn !== S.human) { launch(engineTurn); return; }
    const last = S.moves[S.moves.length - 1];
    if (last === G.PASS) statusLine("L'ordinateur passe.");
    else statusLine("À vous de jouer.");
    if (prefs.showScore || prefs.showDead) launch(refreshMarks);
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
      if (p === b.ko) return statusLine("Coup interdit : ko.");
      if (!G.play(t, p)) return statusLine("Coup interdit.");
    }
    S.moves.push(p);
    S.hint = 0;
    save();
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
    const dead = G.deadStones(b, own), score = G.territoryScore(b, dead, S.komi, own);
    S.scoring = { dead, score };
    render();
    const rows = [["Territoire", score.territory[1].length, score.territory[2].length], ["Prisonniers", score.prisoners[1], score.prisoners[2]], ["Komi", 0, fmt(S.komi)], ["Total", fmt(score.black), fmt(score.white)]];
    ui.sBody.innerHTML = rows.map(r => `<tr><td>${r[0]}</td><td>${r[1]}</td><td>${r[2]}</td></tr>`).join("");
    const m = Math.abs(score.margin);
    ui.sResult.textContent = m === 0 ? "Égalité." : `${score.margin > 0 ? "Noir" : "Blanc"} gagne de ${fmt(m)} point${m >= 2 ? "s" : ""}.`;
    statusLine(`Deux passes. ${ui.sResult.textContent}`);
    ui.dScore.showModal();
  };
  // Fermer la fenêtre du score sans contester (Échap compris) vaut acceptation.
  ui.dScore.addEventListener("close", () => {
    if (!S.scoring || S.over) return;
    const margin = S.scoring.score.margin;
    finish(margin === 0 ? 0 : margin > 0 ? 1 : 2, false);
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
    statusLine("La partie continue. Jouez pour régler les groupes contestés, puis passez.");
    if (prefs.showScore || prefs.showDead) launch(refreshMarks);
  };
  // Le niveau qui en résulte est affiché en tête de page : le message ne donne que l'issue.
  const resultSentence = (winner, byResign) => {
    if (winner === 0) return "Égalité.";
    const verdict = winner === S.human ? "Gagné" : "Perdu";
    if (byResign) return `${verdict} par abandon.`;
    const m = Math.abs(S.scoring.score.margin);
    return `${verdict} de ${fmt(m)} point${m >= 2 ? "s" : ""}.`;
  };
  const finish = (winner, byResign) => {
    if (S.over) return;
    const tie = winner === 0;
    const won = !tie && winner === S.human;
    const before = prefs.level;
    S.over = true;
    S.result = tie ? "0" : `${winner === 1 ? "B" : "W"}+${byResign ? "R" : ""}`;
    prefs.stats = [...(prefs.stats || []), { won, tie, kyu: setupOf(before).kyu, strength: S.strength }];
    if (!tie) prefs.level = Math.max(G.LEVEL_FLOOR, Math.min(G.LEVEL_CEIL, prefs.level + (won ? 1 : -1)));
    S.resultLine = resultSentence(winner, byResign);
    if (won && before === G.LEVEL_CEIL) S.resultLine += " Félicitations, vous avez terminé le parcours !";
    save();
    render();
    statusLine(S.resultLine);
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
  // Raisons de la couche de connaissances, formulées comme un conseil.
  const ADVICE = { capture: "capturer", ladder: "prendre en échelle", save: "sauver la chaîne menacée", connect: "relier vos groupes", cut: "couper les groupes adverses", eye: "faire un œil", kill: "détruire l'œil adverse", run: "renforcer le groupe faible", center: "prendre le centre", approach: "s'installer près du centre" };
  const suggestMove = async () => {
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
    const why = ADVICE[r.reason], chances = r.chance ? ` Vos chances : ${percent(r.chance)}.` : "";
    statusLine(S.hint ? `Conseil : ${why || "le coup marqué"}.${chances}` : `Conseil : passer, plus aucun coup ne rapporte.${chances}`);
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
    ui.oLevel.textContent = setupOf().label;
    ui.oForce.value = String(prefs.force);
    const st = prefs.stats || [];
    const wins = st.filter(g => g.won).length;
    const ties = st.filter(g => g.tie).length;
    ui.oStats.textContent = st.length ? `${st.length} partie${st.length > 1 ? "s" : ""} jouée${st.length > 1 ? "s" : ""}, ${wins} victoire${wins > 1 ? "s" : ""}${ties ? `, ${ties} égalité${ties > 1 ? "s" : ""}` : ""}.` : "Aucune partie jouée.";
    const sc = S.scoring || S.marks;
    const line = sc ? `Score : Noir ${fmt(sc.score.black)}, Blanc ${fmt(sc.score.white)}.` : "Score…";
    ui.score.hidden = !prefs.showScore;
    ui.score.textContent = prefs.showScore ? line : "";
    ui.oScoreLine.hidden = !prefs.showScore || !sc;
    ui.oScoreLine.textContent = ui.oScoreLine.hidden ? "" : line;
  };
  let markSeq = 0;
  const refreshMarks = async () => {
    if (!prefs.showScore && !prefs.showDead) { S.marks = null; render(); fillOptions(); return; }
    if (S.scoring) { S.marks = S.scoring; render(); fillOptions(); return; }
    const seq = ++markSeq, at = S.moves.length, game = S;
    const r = await ask("analyse");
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
    const g = byId("ghost"), p = pointAt(e);
    if (!g) return;
    const { b } = build();
    if (!p || b.c[p] || S.over || thinking || b.turn !== S.human || e.pointerType === "touch") { g.setAttribute("cx", "-100"); return; }
    const [x, y] = xy(p);
    g.setAttribute("cx", x); g.setAttribute("cy", y);
  });
  svg.addEventListener("pointerleave", () => { const g = byId("ghost"); g && g.setAttribute("cx", "-100"); });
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
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "z") { e.preventDefault(); if (!S.over) ui.bUndo.click(); }
  });
  const start = () => {
    ui.oForce.innerHTML = G.FORCES.map((f, i) => `<option value="${i}">${f.label}</option>`).join("");
    prefs = loadPrefs();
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
    } else if (g && g.over) {
      S = { ...fresh(), ...g, scoring: null, marks: null, over: true, levelAtStart: g.levelAtStart ?? prefs.level };
      render();
      statusLine(g.resultLine || "Partie terminée.");
      if (prefs.showScore || prefs.showDead) launch(refreshMarks);
    } else {
      newGame();
    }
    fillOptions();
  };
  start();
}
