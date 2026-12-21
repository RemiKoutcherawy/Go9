{
  const G = window.GoEngine, $ = id => document.getElementById(id), NS = "http://www.w3.org/2000/svg";
  const M = 40, STEP = 55, KEY = "go9.v1", STATUS = { 6: "vivant sans condition", 5: "vivant", 4: "probablement vivant", 3: "instable", 2: "probablement mort", 1: "mort" };
  const COLOR = { 1: "Noir", 2: "Blanc" };
  const svg = $("board");
  let S, prefs, worker = null, reqId = 0, pending = new Map(), thinking = false, kbd = false;
  const loadPrefs = () => {
    try { return JSON.parse(localStorage.getItem(KEY)) || {}; } catch { return {}; }
  };
  const save = () => {
    try { localStorage.setItem(KEY, JSON.stringify({ ...prefs, game: S })); } catch {}
  };
  const fresh = () => ({ moves: [], human: +prefs.color || 1, komi: +(prefs.komi ?? 6.5), over: false, result: "", hint: 0, cursor: G.pt(4, 4), own: null, ownAt: -1, scoring: null, analyse: false, resume: 0 });
  const build = upto => {
    const b = new G.Board(), hist = new Set([b.hash]);
    for (const m of S.moves.slice(0, upto ?? S.moves.length)) { if (!G.play(b, m)) G.play(b, G.PASS); hist.add(b.hash); }
    return { b, hist };
  };
  const xy = p => [M + G.px(p) * STEP, M + G.py(p) * STEP];
  const el = (tag, attrs) => {
    const e = document.createElementNS(NS, tag);
    for (const k in attrs) e.setAttribute(k, attrs[k]);
    return e;
  };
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
  const statusLine = (text, small) => {
    $("status").innerHTML = "";
    $("status").append(text);
    if (small) { const s = document.createElement("small"); s.textContent = small; $("status").append(s); }
  };
  const render = () => {
    const { b } = build(), parts = [defs, `<rect width="520" height="520" rx="8" fill="url(#wood)"/>`, grain];
    for (let i = 0; i < 9; i++) {
      const a = M + i * STEP;
      parts.push(`<line x1="${M}" y1="${a}" x2="${M + 8 * STEP}" y2="${a}" stroke="#3d2a14" stroke-width="${i % 8 ? 1.2 : 2}"/><line x1="${a}" y1="${M}" x2="${a}" y2="${M + 8 * STEP}" stroke="#3d2a14" stroke-width="${i % 8 ? 1.2 : 2}"/>`);
      parts.push(`<text x="${a}" y="512" text-anchor="middle" font-size="13" fill="#4a3317" font-family="Inter,sans-serif">${"ABCDEFGHJ"[i]}</text><text x="15" y="${a + 4}" text-anchor="middle" font-size="13" fill="#4a3317" font-family="Inter,sans-serif">${9 - i}</text>`);
    }
    for (const [x, y] of [[2, 2], [6, 2], [4, 4], [2, 6], [6, 6]]) parts.push(`<circle cx="${M + x * STEP}" cy="${M + y * STEP}" r="4" fill="#3d2a14"/>`);
    const own = (S.analyse && S.own) || null, sc = S.scoring;
    if (own && !sc) for (const p of G.POINTS) {
      const o = own[p], v = b.c[p];
      if (Math.abs(o) < 0.25 || (v === (o > 0 ? 1 : 2))) continue;
      const [x, y] = xy(p), s = 8 + 12 * Math.min(1, Math.abs(o));
      parts.push(`<rect x="${x - s / 2}" y="${y - s / 2}" width="${s}" height="${s}" fill="${o > 0 ? "#111" : "#fff"}" fill-opacity="${(0.25 + 0.5 * Math.abs(o)).toFixed(2)}" rx="2"/>`);
    }
    for (const p of G.POINTS) {
      const v = b.c[p];
      if (v !== 1 && v !== 2) continue;
      const [x, y] = xy(p), dead = sc && sc.dead.has(p);
      parts.push(`<g opacity="${dead ? 0.45 : 1}"><ellipse cx="${x + 3}" cy="${y + 4}" rx="25" ry="24" fill="#000" fill-opacity=".3"/><circle cx="${x}" cy="${y}" r="25.5" fill="url(#g${v === 1 ? "B" : "W"})"/></g>`);
      if (dead) parts.push(`<path d="M${x - 10} ${y - 10}L${x + 10} ${y + 10}M${x + 10} ${y - 10}L${x - 10} ${y + 10}" stroke="#e4572e" stroke-width="4" stroke-linecap="round"/>`);
    }
    if (sc) for (const p of sc.score.seki) {
      const [x, y] = xy(p);
      parts.push(`<circle cx="${x}" cy="${y}" r="6" fill="none" stroke="#e4572e" stroke-width="2.5"/>`);
    }
    if (sc) for (const col of [1, 2]) for (const p of sc.score.territory[col]) {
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
    $("nameB").textContent = S.human === 1 ? "Vous" : "Ordinateur";
    $("nameW").textContent = S.human === 2 ? "Vous" : "Ordinateur";
    const caps = n => `${n} prisonnier${n > 1 ? "s" : ""}`;
    $("capB").textContent = caps(b.caps[1]);
    $("capW").textContent = caps(b.caps[2]) + (S.komi ? ` · komi ${String(S.komi).replace(".", ",")}` : "");
    $("plB").classList.toggle("turn", !S.over && b.turn === 1);
    $("plW").classList.toggle("turn", !S.over && b.turn === 2);
    $("lvl").textContent = G.rankName(prefs.level);
    $("bAnal").setAttribute("aria-pressed", String(S.analyse));
    const myTurn = !S.over && !thinking && !S.scoring && b.turn === S.human;
    for (const id of ["bPass", "bHint", "bResign"]) $(id).disabled = !myTurn;
    $("bUndo").disabled = thinking || !S.moves.some((_, i) => i % 2 === S.human - 1);
    renderStats();
  };
  const renderStats = () => {
    const st = prefs.stats || [];
    $("sGames").textContent = st.length;
    $("sWins").textContent = st.filter(g => g.won).length;
    if (!st.length) { for (const id of ["sAvg", "sCommon", "sBest"]) $(id).textContent = "–"; return; }
    const avg = Math.round(st.reduce((a, g) => a + g.level, 0) / st.length);
    const cnt = {};
    st.forEach(g => cnt[g.level] = (cnt[g.level] || 0) + 1);
    const common = +Object.keys(cnt).sort((a, b) => cnt[b] - cnt[a] || b - a)[0];
    const won = st.filter(g => g.won).map(g => g.level);
    $("sAvg").textContent = G.rankName(avg);
    $("sCommon").textContent = G.rankName(common);
    $("sBest").textContent = won.length ? G.rankName(Math.max(...won)) : "–";
  };
  const ask = (kind, extra) => {
    const msg = { id: ++reqId, kind, moves: S.moves, komi: S.komi, level: prefs.level, seed: (Date.now() & 0xffffff) | 1, ...extra };
    if (worker) return new Promise(res => { pending.set(msg.id, res); worker.postMessage(msg); });
    return new Promise(res => setTimeout(() => {
      const { b, hist } = build();
      if (kind === "analyse") { const r = G.search(b, { komi: S.komi, playouts: 1500, timeMs: 2000, seed: msg.seed, history: hist }); res({ ownership: Array.from(r.ownership) }); }
      else res(G.genmove(b, { level: kind === "hint" ? 30 : prefs.level, komi: S.komi, seed: msg.seed, history: hist, timeMs: 2500, playouts: kind === "hint" ? 4000 : undefined }));
    }, 30));
  };
  try {
    worker = new Worker("worker.js");
    worker.onmessage = e => { const r = pending.get(e.data.id); pending.delete(e.data.id); r && r(e.data); };
    worker.onerror = () => { worker = null; for (const [, r] of pending) r({ move: 0, ownership: null }); pending.clear(); };
  } catch { worker = null; }
  const commit = () => {
    S.hint = 0;
    save();
  };
  const afterMove = async () => {
    const { b } = build();
    render();
    if (S.over || S.scoring) return;
    if (b.passes >= 2 && S.moves.length - (S.resume || 0) >= 2) return startScoring();
    if (b.turn !== S.human) return engineTurn();
    const last = S.moves[S.moves.length - 1];
    if (last === G.PASS && S.moves.length) statusLine("L'ordinateur passe. À vous de jouer.", "Passez à votre tour pour compter les points.");
    else if (last) statusLine("À vous de jouer.", `Dernier coup de l'ordinateur : ${G.toCoord(last)}${S.why ? " — " + S.why : ""}`);
    else statusLine("À vous de jouer.", "Noir commence. Cliquez sur une intersection.");
  };
  const engineTurn = async () => {
    thinking = true;
    render();
    statusLine("L'ordinateur réfléchit…", G.rankName(prefs.level));
    const t0 = Date.now(), at = S.moves.length;
    const r = await ask("genmove");
    await new Promise(res => setTimeout(res, Math.max(0, 450 - (Date.now() - t0))));
    thinking = false;
    if (S.moves.length !== at || S.over) return render();
    if (r.ownership) { S.own = r.ownership; S.ownAt = S.moves.length; }
    if (r.resign) return finish(S.human, "L'ordinateur abandonne. Vous gagnez !", null);
    const { b } = build();
    const m = r.move && G.wouldBeLegal(b, r.move, b.turn) ? r.move : G.PASS;
    S.moves.push(m);
    S.why = m === r.move ? r.reason || "" : "";
    commit();
    afterMove();
  };
  const humanPlay = p => {
    if (S.over || thinking || S.scoring) return;
    const { b } = build();
    if (b.turn !== S.human) return;
    if (p !== G.PASS) {
      if (b.c[p] === 1 || b.c[p] === 2) return showGroup(b, p);
      const t = b.clone();
      if (p === b.ko) return statusLine("Coup interdit : ko.", "Jouez d'abord ailleurs avant de reprendre.");
      if (!G.play(t, p)) return statusLine("Coup interdit : suicide.", "Ce coup laisserait votre groupe sans liberté.");
    }
    S.moves.push(p);
    S.why = "";
    commit();
    afterMove();
  };
  const showGroup = async (b, p) => {
    if (!S.own || S.ownAt !== S.moves.length) {
      $("info").textContent = "Analyse du groupe…";
      const r = await ask("analyse");
      if (!r.ownership) return;
      S.own = r.ownership; S.ownAt = S.moves.length;
    }
    const st = G.groupStatus(b, p, S.own), a = st.army, l = st.group.libs.length, f = v => String(Math.round(v * 10) / 10).replace(".", ","), pl = (n, w) => `${n} ${w}${n > 1 ? "s" : ""}`;
    const chain = st.tactical === "dead" ? " Cette chaîne est prise même si elle joue en premier." : st.tactical === "unsettled" ? " Cette chaîne peut être capturée si l'adversaire joue en premier." : l === 1 ? " Cette chaîne est en atari." : "";
    const mc = st.own === null ? "" : ` Monte-Carlo : ${Math.round((st.own + 1) * 50)} % de survie.`;
    $("info").textContent = `Armée ${COLOR[st.group.color] === "Noir" ? "noire" : "blanche"} de ${pl(a.stones, "pierre")} en ${pl(a.chains, "chaîne")}, ${a.libs} libert${a.libs > 1 ? "és" : "é"}, yeux ${f(a.eyes)}, potentiel ${f(a.potential)} : ${STATUS[st.code]}.${chain}${mc}`;
    render();
  };
  const startScoring = async () => {
    thinking = true;
    render();
    statusLine("Deux passes : calcul du score…", "Repérage des pierres mortes");
    const r = await ask("analyse");
    thinking = false;
    const { b } = build();
    const own = r.ownership || new Array(G.SIZE).fill(0);
    S.own = own; S.ownAt = S.moves.length;
    const dead = G.deadStones(b, own), score = G.territoryScore(b, dead, S.komi);
    S.scoring = { dead, score };
    render();
    const f = v => String(v).replace(".", ",");
    const terr = c => score.territory[c].length;
    const rows = [["Territoire", terr(1), terr(2)], ["Prisonniers", score.prisoners[1], score.prisoners[2]], ["Komi", 0, f(S.komi)], ["Total", f(score.black), f(score.white)]];
    $("scoreBody").innerHTML = rows.map(r => `<tr><td>${r[0]}</td><td>${r[1]}</td><td>${r[2]}</td></tr>`).join("");
    const m = Math.abs(score.margin), w = score.margin > 0 ? 1 : 2;
    $("scoreResult").textContent = m === 0 ? "Égalité (jigo)" : `${COLOR[w]} gagne de ${f(m)} point${m > 1 ? "s" : ""}`;
    statusLine("Partie terminée par deux passes.", $("scoreResult").textContent);
    $("dScore").showModal();
  };
  const finish = (winner, text, margin) => {
    S.over = true; S.scoring = S.scoring || null; S.result = `${winner === 1 ? "B" : "W"}+${margin === null ? "R" : String(Math.abs(margin))}`;
    const won = winner === S.human;
    prefs.stats = [...(prefs.stats || []), { level: prefs.level, won, date: new Date().toLocaleDateString("fr-FR") }];
    if (prefs.adapt !== false) prefs.level = Math.max(0, Math.min(30, prefs.level + (won ? 1 : -1)));
    commit();
    render();
    statusLine(text, prefs.adapt !== false ? `Force de l'ordinateur pour la prochaine partie : ${G.rankName(prefs.level)}` : "");
  };
  $("bAccept").onclick = () => {
    $("dScore").close();
    const sc = S.scoring.score, w = sc.margin > 0 ? 1 : 2;
    finish(w, w === S.human ? `Vous gagnez de ${String(Math.abs(sc.margin)).replace(".", ",")} points !` : `L'ordinateur gagne de ${String(Math.abs(sc.margin)).replace(".", ",")} points.`, sc.margin);
  };
  $("bDispute").onclick = () => {
    $("dScore").close();
    S.scoring = null;
    const { b } = build();
    if (b.turn !== S.human) S.moves.push(G.PASS);
    S.resume = S.moves.length;
    commit();
    render();
    statusLine("La partie continue.", "Jouez pour régler les groupes contestés, puis passez.");
  };
  $("bPass").onclick = () => humanPlay(G.PASS);
  $("bResign").onclick = () => $("dResign").showModal();
  $("bResignNo").onclick = () => $("dResign").close();
  $("bResignYes").onclick = () => { $("dResign").close(); finish(3 - S.human, "Vous avez abandonné. L'ordinateur gagne.", null); };
  $("bNew").onclick = () => { S = fresh(); $("info").textContent = ""; commit(); afterMove(); };
  $("bUndo").onclick = () => {
    if (thinking) return;
    S.why = "";
    S.over = false; S.scoring = null; S.result = "";
    let i = S.moves.length;
    while (i > 0 && (i - 1) % 2 !== S.human - 1) i--;
    if (i === 0) return;
    S.moves = S.moves.slice(0, i - 1);
    S.resume = Math.min(S.resume || 0, S.moves.length);
    commit();
    $("info").textContent = "";
    afterMove();
  };
  $("bHint").onclick = async () => {
    thinking = true; render();
    statusLine("Recherche d'un indice…", "");
    const at = S.moves.length, r = await ask("hint");
    thinking = false;
    if (S.moves.length !== at) return render();
    S.hint = r.move || 0;
    render();
    statusLine(S.hint ? `Indice : ${G.toCoord(S.hint)}${r.reason ? " — " + r.reason : ""}` : "Indice : passer.", r.winrate !== undefined ? `Chances estimées : ${Math.round(r.winrate * 100)} %` : "");
  };
  $("bAnal").onclick = async () => {
    S.analyse = !S.analyse;
    render();
    if (S.analyse && S.ownAt !== S.moves.length && !thinking) {
      const r = await ask("analyse");
      if (r.ownership) { S.own = r.ownership; S.ownAt = S.moves.length; }
      render();
    }
  };
  $("bReset").onclick = () => { prefs.level = 0; commit(); render(); };
  $("oColor").onchange = e => { prefs.color = +e.target.value; save(); };
  $("oKomi").onchange = e => { prefs.komi = +e.target.value; save(); };
  $("oAdapt").onchange = e => { prefs.adapt = e.target.checked; save(); };
  const toSgf = () => {
    const f = v => String(v).replace(/[\]\\]/g, "\\$&");
    const pb = S.human === 1 ? "Vous" : `Ordinateur ${G.rankName(prefs.level)}`, pw = S.human === 2 ? "Vous" : `Ordinateur ${G.rankName(prefs.level)}`;
    const head = `(;GM[1]FF[4]CA[UTF-8]AP[Go9x9:1]SZ[9]KM[${S.komi}]RU[Japanese]PB[${f(pb)}]PW[${f(pw)}]DT[${new Date().toLocaleDateString("sv-SE")}]${S.result ? `RE[${S.result}]` : ""}`;
    return head + S.moves.map((m, i) => `;${i % 2 ? "W" : "B"}[${G.toSgf(m)}]`).join("") + ")";
  };
  const parseSgf = t => {
    let i = 0;
    const ws = () => { while (i < t.length && /\s/.test(t[i])) i++; };
    const tree = () => {
      while (i < t.length && t[i] !== "(") i++;
      i++;
      const seq = [], kids = [];
      while (i < t.length) {
        const ch = t[i];
        if (ch === ";") {
          i++;
          const node = {};
          for (;;) {
            ws();
            const m = /^[A-Za-z]+/.exec(t.slice(i, i + 12));
            if (!m) break;
            i += m[0].length;
            const vals = [];
            ws();
            while (t[i] === "[") {
              let v = "";
              i++;
              while (i < t.length && t[i] !== "]") { if (t[i] === "\\") i++; v += t[i++]; }
              i++;
              vals.push(v);
              ws();
            }
            node[m[0].replace(/[a-z]/g, "")] = vals;
          }
          seq.push(node);
        } else if (ch === "(") kids.push(tree());
        else if (ch === ")") { i++; break; }
        else i++;
      }
      return seq.concat(kids[0] || []);
    };
    return tree();
  };
  const loadSgf = text => {
    const nodes = parseSgf(text), root = nodes[0] || {};
    if (!nodes.length) throw new Error("Fichier SGF illisible.");
    if (root.SZ && root.SZ[0] !== "9") throw new Error(`Plateau ${root.SZ[0]}×${root.SZ[0]} : seul le 9×9 est pris en charge.`);
    if (nodes.some(n => n.AB || n.AW)) throw new Error("Les positions de départ (AB/AW) ne sont pas prises en charge.");
    const moves = [], b = new G.Board();
    for (const n of nodes) {
      const k = n.B ? "B" : n.W ? "W" : null;
      if (!k) continue;
      const col = k === "B" ? 1 : 2;
      if (b.turn !== col) { G.play(b, G.PASS); moves.push(G.PASS); }
      const p = G.fromSgf(n[k][0]);
      if (!G.play(b, p)) throw new Error(`Coup illégal dans le fichier : ${G.toCoord(p)}.`);
      moves.push(p);
    }
    S = { ...fresh(), moves, komi: root.KM ? parseFloat(root.KM[0]) || 0 : S.komi, resume: moves.length, over: !!root.RE, result: root.RE ? root.RE[0] : "" };
    if (S.over) { commit(); render(); $("info").textContent = `Partie chargée : ${moves.length} coups.`; return statusLine("Partie terminée.", `Résultat : ${S.result}`); }
    commit();
    $("info").textContent = `Partie chargée : ${moves.length} coups.`;
    afterMove();
  };
  let textMode = "copy";
  const openText = mode => {
    textMode = mode;
    $("tTitle").textContent = mode === "copy" ? "SGF de la partie" : "Coller un SGF";
    $("tGo").textContent = mode === "copy" ? "Copier" : "Charger";
    $("tArea").value = mode === "copy" ? toSgf() : "";
    $("tArea").readOnly = mode === "copy";
    $("tMsg").textContent = "";
    $("dText").showModal();
  };
  $("bSgf").onclick = () => openText("copy");
  $("bPaste").onclick = () => openText("paste");
  $("tClose").onclick = () => $("dText").close();
  $("tGo").onclick = async () => {
    if (textMode === "copy") {
      try { await navigator.clipboard.writeText($("tArea").value); $("tMsg").textContent = "Copié dans le presse-papiers."; }
      catch { $("tArea").select(); $("tMsg").textContent = "Copie refusée : le texte est sélectionné, utilisez Ctrl+C."; }
      return;
    }
    try { loadSgf($("tArea").value); $("dText").close(); } catch (e) { $("tMsg").textContent = e.message; }
  };
  $("fSgf").onchange = async e => {
    const f = e.target.files[0];
    if (!f) return;
    try { loadSgf(await f.text()); } catch (err) { statusLine(err.message, ""); }
    e.target.value = "";
  };
  $("bRules").onclick = () => $("dRules").showModal();
  $("rClose").onclick = () => $("dRules").close();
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
      $("info").textContent = G.toCoord(S.cursor);
    } else if (e.key === "Enter" || e.key === " ") { e.preventDefault(); humanPlay(S.cursor); }
  });
  document.addEventListener("keydown", e => {
    if (e.target.closest("dialog,textarea,select,input")) return;
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "z") { e.preventDefault(); $("bUndo").click(); }
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "n") { e.preventDefault(); $("bNew").click(); }
  });
  const start = data => {
    prefs = loadPrefs();
    prefs.level = Number.isInteger(prefs.level) ? prefs.level : 0;
    const g = data && Array.isArray(data.moves) ? data : prefs.game;
    delete prefs.game;
    S = g && Array.isArray(g.moves) ? { ...fresh(), ...g, scoring: null, hint: 0, own: null, ownAt: -1, analyse: !!g.analyse } : fresh();
    $("oColor").value = String(prefs.color || 1);
    $("oKomi").value = String(prefs.komi ?? 6.5);
    $("oAdapt").checked = prefs.adapt !== false;
    window.claude?.hot?.snapshot?.(() => ({ ...S, scoring: null, own: null }));
    if (S.over) { render(); statusLine("Partie terminée.", S.result ? `Résultat : ${S.result}` : ""); }
    else afterMove();
  };
  window.claude?.hot?.ready ? window.claude.hot.ready(start) : start(window.claude?.hot?.data ?? null);
}
