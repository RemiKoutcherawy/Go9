const N = 9, W = N + 2, SIZE = W * W, PASS = 0, EMPTY = 0, BLACK = 1, WHITE = 2, EDGE = 3;
const DIRS = [1, -1, W, -W], DIAG = [W + 1, W - 1, 1 - W, -1 - W];
let now = () => Date.now();
const setClock = f => { now = f; };
const POINTS = [];
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) POINTS.push((y + 1) * W + x + 1);
const pt = (x, y) => (y + 1) * W + x + 1;
const px = p => p % W - 1, py = p => Math.floor(p / W) - 1;
const ZOB = new Int32Array(SIZE * 3);
{
  let s = 0x9e3779b9;
  for (let i = 0; i < ZOB.length; i++) {
    s ^= s << 13; s ^= s >>> 17; s ^= s << 5;
    ZOB[i] = s;
  }
}
const mark = new Uint32Array(SIZE), stack = new Int16Array(SIZE);
let stamp = 1, lastLib = 0, groupSize = 0;
const nextStamp = () => {
  if (++stamp === 0xffffffff) { mark.fill(0); stamp = 1; }
  return stamp;
};
class Board {
  constructor() {
    this.c = new Uint8Array(SIZE).fill(EDGE);
    for (const p of POINTS) this.c[p] = EMPTY;
    this.ko = 0; this.turn = BLACK; this.caps = [0, 0, 0]; this.hash = 0; this.last = 0; this.last2 = 0; this.passes = 0; this.moves = 0;
  }
  clone() { const b = new Board(); b.copyFrom(this); return b; }
  copyFrom(o) {
    this.c.set(o.c); this.ko = o.ko; this.turn = o.turn; this.caps[1] = o.caps[1]; this.caps[2] = o.caps[2];
    this.hash = o.hash; this.last = o.last; this.last2 = o.last2; this.passes = o.passes; this.moves = o.moves;
  }
}
function countLibs(b, p, max) {
  const col = b.c[p], s = nextStamp();
  let sp = 0, libs = 0;
  groupSize = 0;
  stack[sp++] = p; mark[p] = s;
  while (sp) {
    const q = stack[--sp];
    groupSize++;
    for (let i = 0; i < 4; i++) {
      const r = q + DIRS[i];
      if (mark[r] === s) continue;
      const v = b.c[r];
      if (v === EMPTY) { mark[r] = s; lastLib = r; if (++libs >= max) return libs; }
      else if (v === col) { mark[r] = s; stack[sp++] = r; }
    }
  }
  return libs;
}
function groupOf(b, p) {
  const col = b.c[p], s = nextStamp(), stones = [], libs = [];
  let sp = 0;
  stack[sp++] = p; mark[p] = s;
  while (sp) {
    const q = stack[--sp];
    stones.push(q);
    for (let i = 0; i < 4; i++) {
      const r = q + DIRS[i];
      if (mark[r] === s) continue;
      const v = b.c[r];
      if (v === EMPTY) { mark[r] = s; libs.push(r); }
      else if (v === col) { mark[r] = s; stack[sp++] = r; }
    }
  }
  return { color: col, stones, libs };
}
function removeGroup(b, p) {
  const col = b.c[p], z = col * SIZE;
  let sp = 0, n = 0;
  stack[sp++] = p; b.c[p] = EMPTY; b.hash ^= ZOB[z + p];
  while (sp) {
    const q = stack[--sp];
    n++;
    for (let i = 0; i < 4; i++) {
      const r = q + DIRS[i];
      if (b.c[r] === col) { b.c[r] = EMPTY; b.hash ^= ZOB[z + r]; stack[sp++] = r; }
    }
  }
  return n;
}
function play(b, p) {
  const col = b.turn, opp = 3 - col;
  if (p === PASS) {
    b.ko = 0; b.passes++; b.turn = opp; b.last2 = b.last; b.last = PASS; b.moves++;
    return true;
  }
  if (b.c[p] !== EMPTY || p === b.ko) return false;
  b.c[p] = col;
  let captured = 0, capPt = 0;
  for (let i = 0; i < 4; i++) {
    const q = p + DIRS[i];
    if (b.c[q] === opp && countLibs(b, q, 1) === 0) { captured += removeGroup(b, q); capPt = q; }
  }
  if (captured === 0 && countLibs(b, p, 1) === 0) { b.c[p] = EMPTY; return false; }
  b.hash ^= ZOB[col * SIZE + p];
  b.ko = 0;
  if (captured === 1 && countLibs(b, p, 2) === 1 && groupSize === 1) b.ko = capPt;
  b.caps[col] += captured; b.turn = opp; b.last2 = b.last; b.last = p; b.passes = 0; b.moves++;
  return true;
}
function playOrPass(b, p) {
  if (!play(b, p)) play(b, PASS);
}
function wouldBeLegal(b, p, col) {
  if (b.c[p] !== EMPTY || p === b.ko) return false;
  for (let i = 0; i < 4; i++) {
    const q = p + DIRS[i], v = b.c[q];
    if (v === EMPTY) return true;
    if (v === EDGE) continue;
    const l = countLibs(b, q, 2);
    if (v === col ? l >= 2 : l === 1) return true;
  }
  return false;
}
function isEyeish(b, p, col) {
  for (let i = 0; i < 4; i++) { const v = b.c[p + DIRS[i]]; if (v !== col && v !== EDGE) return false; }
  let bad = 0, edge = 0;
  for (let i = 0; i < 4; i++) { const v = b.c[p + DIAG[i]]; if (v === EDGE) edge = 1; else if (v === 3 - col) bad++; }
  return bad + edge < 2;
}
function countEmpty(b, p) {
  let empties = 0;
  for (let i = 0; i < 4; i++) if (b.c[p + DIRS[i]] === EMPTY) empties++;
  return empties;
}
function isSelfAtari(b, p, col, scratch) {
  if (countEmpty(b, p) >= 2) return false;
  scratch.copyFrom(b);
  scratch.turn = col;
  if (!play(scratch, p)) return true;
  return countLibs(scratch, p, 2) === 1 && groupSize >= 2;
}
function makeRng(seed) {
  let s = seed >>> 0 || 1;
  return () => { s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; };
}
// Ajoute à out les prises de groupes opp en atari au contact des pierres données.
function pushCounterCaptures(b, stones, opp, out) {
  for (const s of stones) for (let j = 0; j < 4; j++) {
    const r = s + DIRS[j];
    if (b.c[r] === opp && countLibs(b, r, 2) === 1) out.push(lastLib);
  }
}
function tacticalMoves(b, out) {
  const col = b.turn, opp = 3 - col;
  out.length = 0;
  if (b.last <= PASS) return out;
  for (let i = -1; i < 4; i++) {
    const q = i < 0 ? b.last : b.last + DIRS[i];
    if (b.c[q] === opp && countLibs(b, q, 2) === 1) out.push(lastLib);
  }
  for (let i = 0; i < 4; i++) {
    const q = b.last + DIRS[i];
    if (b.c[q] !== col || countLibs(b, q, 2) !== 1) continue;
    const g = groupOf(b, q), esc = g.libs[0];
    pushCounterCaptures(b, g.stones, opp, out);
    if (countEmpty(b, esc) >= 2) out.push(esc);
  }
  return out;
}
const tacBuf = [];
function playoutMove(b, rng, scratch) {
  const col = b.turn;
  const tac = tacticalMoves(b, tacBuf);
  for (const p of tac) if (wouldBeLegal(b, p, col) && !isSelfAtari(b, p, col, scratch)) return p;
  const start = Math.trunc(rng() * 81);
  for (let k = 0; k < 81; k++) {
    const p = POINTS[(start + k) % 81];
    if (b.c[p] !== EMPTY || isEyeish(b, p, col) || !wouldBeLegal(b, p, col)) continue;
    if (isSelfAtari(b, p, col, scratch) && rng() < 0.9) continue;
    return p;
  }
  return PASS;
}
// Couleurs au contact de p : 0, BLACK, WHITE, ou 3 pour les deux.
function touchMask(c, p) {
  let touch = 0;
  for (let i = 0; i < 4; i++) {
    const v = c[p + DIRS[i]];
    if (v === BLACK || v === WHITE) touch |= v;
  }
  return touch;
}
function colorSign(color) {
  if (color === BLACK) return 1;
  return color === WHITE ? -1 : 0;
}
function areaOwner(b, own) {
  for (const p of POINTS) {
    if (b.c[p] !== EMPTY) { own[p] = b.c[p]; continue; }
    const touch = touchMask(b.c, p);
    own[p] = touch === 3 ? EMPTY : touch;
  }
  return own;
}
function playout(b, rng, scratch, amaf, own) {
  let limit = 200;
  while (b.passes < 2 && limit-- > 0) {
    const col = b.turn, p = playoutMove(b, rng, scratch);
    if (p !== PASS && amaf[p] === 0) amaf[p] = col;
    playOrPass(b, p);
  }
  areaOwner(b, own);
}
// Décompte japonais d'une simulation, rapporté à la position de départ de la recherche :
// un point vide au départ compte pour celui qui le possède à la fin ; une pierre de départ prise donne un prisonnier
// à l'adversaire et son point à qui le possède. Combler son propre territoire ne rapporte donc rien.
function japaneseScore(rootC, capDiff, own) {
  let s = capDiff;
  for (const p of POINTS) {
    const r = rootC[p], o = own[p], v = colorSign(o);
    if (r === EMPTY) s += v;
    else if (o !== r) s += v - colorSign(r);
  }
  return s;
}
class Node {
  children = null;
  n = 0;
  w = 0;
  rn = 0;
  rw = 0;
  pn = 0;
  pw = 0;
  constructor(move, color, parent) {
    this.move = move; this.color = color; this.parent = parent;
  }
}
function prior(b, p, col, scratch, tacSet, kn) {
  if (p === PASS) return b.moves > 30 ? [0.5, 10] : [0.1, 20];
  const k = kn?.map.get(p);
  if (k) return [k.value, k.weight];
  if (kn?.pen.has(p)) return [0.08, 40];
  let v = 0.5, wgt = 10;
  if (tacSet.has(p)) { v = 0.9; wgt = 30; }
  if (isSelfAtari(b, p, col, scratch)) { v = 0.1; wgt = 30; }
  const x = px(p), y = py(p), line = Math.min(x, y, N - 1 - x, N - 1 - y);
  if (line === 0 && b.moves < 20) { v -= 0.15; wgt += 10; }
  if (b.last > PASS) {
    const d = Math.abs(px(b.last) - x) + Math.abs(py(b.last) - y);
    if (d <= 2) { v += 0.1; wgt += 5; }
  }
  return [Math.max(0.02, Math.min(0.98, v)), wgt];
}
function expand(node, b, scratch, history, kn) {
  const col = b.turn, tacSet = new Set(tacticalMoves(b, []));
  node.children = [];
  for (const p of POINTS) {
    if (!wouldBeLegal(b, p, col) || isEyeish(b, p, col)) continue;
    if (history && node.parent === null) {
      scratch.copyFrom(b);
      if (!play(scratch, p) || history.has(scratch.hash)) continue;
    }
    const ch = new Node(p, col, node), [pv, pw] = prior(b, p, col, scratch, tacSet, kn);
    ch.pn = pw; ch.pw = pv * pw;
    node.children.push(ch);
  }
  const ps = new Node(PASS, col, node);
  const [pv, pw] = prior(b, PASS, col, scratch, tacSet);
  ps.pn = pw; ps.pw = pv * pw;
  node.children.push(ps);
}
function selectChild(node) {
  let best = null, bv = -1;
  const logn = Math.log(node.n + 1);
  for (const ch of node.children) {
    const n = ch.n + ch.pn, val = n ? (ch.w + ch.pw) / n : 0.5;
    const beta = ch.rn / (ch.rn + n + ch.rn * n / 3000 + 1e-9);
    const rv = ch.rn ? ch.rw / ch.rn : 0.5;
    const v = (1 - beta) * val + beta * rv + 0.15 * Math.sqrt(logn / (ch.n + 1));
    if (v > bv) { bv = v; best = ch; }
  }
  return best;
}
function advance(b, node, amaf, path) {
  playOrPass(b, node.move);
  if (node.move !== PASS && amaf[node.move] === 0) amaf[node.move] = node.color;
  path.push(node);
}
// Descend dans l'arbre en jouant sur b, puis ajoute un niveau à une feuille déjà visitée deux fois.
function descend(root, b, scratch, amaf, path) {
  let node = root;
  path.push(node);
  while (node.children?.length && b.passes < 2) {
    node = selectChild(node);
    advance(b, node, amaf, path);
  }
  if (b.passes >= 2 || node.n < 2 || node.children) return;
  expand(node, b, scratch, null, root.kn && node.parent === root ? suggest(b) : null);
  advance(b, selectChild(node), amaf, path);
}
function backup(path, winner, amaf) {
  for (const nd of path) {
    nd.n++;
    if (nd.color === winner) nd.w++;
    if (!nd.children) continue;
    for (const ch of nd.children) {
      if (ch.move === PASS || amaf[ch.move] !== ch.color) continue;
      ch.rn++;
      if (ch.color === winner) ch.rw++;
    }
  }
}
function search(root0, opts) {
  const komi = opts.komi ?? 0, playouts = opts.playouts ?? 5000, timeLimit = opts.timeMs ?? 5000;
  const rng = makeRng(opts.seed ?? 12345), history = opts.history ?? null;
  const b = new Board(), scratch = new Board(), amaf = new Uint8Array(SIZE), own = new Uint8Array(SIZE);
  const ownSum = new Float64Array(SIZE), root = new Node(PASS, 3 - root0.turn, null);
  const t0 = now(), path = [], capDiff = root0.caps[BLACK] - root0.caps[WHITE];
  let done = 0;
  root.kn = opts.knowledge === false ? null : suggest(root0);
  expand(root, root0, scratch, history, root.kn);
  while (done < playouts && (done % 64 !== 0 || now() - t0 < timeLimit)) {
    b.copyFrom(root0);
    amaf.fill(0);
    path.length = 0;
    descend(root, b, scratch, amaf, path);
    playout(b, rng, scratch, amaf, own);
    const score = japaneseScore(root0.c, capDiff, own) - komi;
    for (const p of POINTS) ownSum[p] += colorSign(own[p]);
    backup(path, score > 0 ? BLACK : WHITE, amaf);
    done++;
  }
  const ownership = new Float32Array(SIZE);
  for (const p of POINTS) ownership[p] = ownSum[p] / Math.max(1, done);
  return { root, ownership, playouts: done, ms: now() - t0 };
}
// Après deux passes, la recherche s'arrêterait aussitôt et compterait vivantes toutes les pierres : on repart de zéro passe.
function estimateOwnership(board, opts) {
  const b = board.clone();
  b.passes = 0;
  return Array.from(search(b, opts).ownership);
}
const HANDICAP = {
  2: [[2, 6], [6, 2]],
  3: [[2, 6], [6, 2], [6, 6]],
  4: [[2, 2], [6, 2], [2, 6], [6, 6]],
  5: [[2, 2], [6, 2], [2, 6], [6, 6], [4, 4]],
  6: [[2, 2], [6, 2], [2, 6], [6, 6], [2, 4], [6, 4]],
  7: [[2, 2], [6, 2], [2, 6], [6, 6], [2, 4], [6, 4], [4, 4]],
  8: [[2, 2], [4, 2], [6, 2], [2, 4], [6, 4], [2, 6], [4, 6], [6, 6]],
  9: [[2, 2], [4, 2], [6, 2], [2, 4], [4, 4], [6, 4], [2, 6], [4, 6], [6, 6]]
};
// Forces de jeu : simulations par coup, part de hasard dans le choix (temp), probabilité d'un coup quelconque (blunder).
const STRENGTHS = [
  { playouts: 300, temp: 2, blunder: 0.24 },
  { playouts: 500, temp: 1.2, blunder: 0.12 },
  { playouts: 800, temp: 0.6, blunder: 0.04 },
  { playouts: 1500, temp: 0, blunder: 0 },
  { playouts: 3000, temp: 0, blunder: 0 },
  { playouts: 6000, temp: 0, blunder: 0 },
  { playouts: 15000, temp: 0, blunder: 0 },
  { playouts: 50000, temp: 0, blunder: 0 }
];
const MOVE_TIME = 5000;
const strengthOf = i => STRENGTHS[Math.max(0, Math.min(STRENGTHS.length - 1, Math.trunc(i) || 0))];
// Forces proposées au joueur, indépendantes de son kyu ; strength est un indice dans STRENGTHS.
const FORCES = [{ label: "Facile", strength: 1 }, { label: "Moyen", strength: 3 }, { label: "Fort", strength: 7 }], FORCE_START = 0;
// Niveaux 0 à 9, de 12 à 3 kyu : le joueur a Noir jusqu'à 8 kyu, Blanc ensuite. Noir reçoit de 4 à 0 pierres, puis de 0 à 4.
const LEVEL_FLOOR = 0, LEVEL_START = 0, LEVEL_CEIL = 9;
function placeHandicap(b, n) {
  const pts = HANDICAP[n] || [];
  for (const [x, y] of pts) {
    const p = pt(x, y);
    b.c[p] = BLACK;
    b.hash ^= ZOB[BLACK * SIZE + p];
  }
  if (pts.length) b.turn = WHITE;
  return b;
}
// Une pierre de handicap : Noir joue le premier coup, sans komi. Le komi de 6,5 ne vaut qu'à égalité.
function levelSetup(level) {
  const lv = Math.max(LEVEL_FLOOR, Math.min(LEVEL_CEIL, Math.trunc(level) || 0)), kyu = 12 - lv;
  const human = lv <= 4 ? BLACK : WHITE, stones = lv <= 4 ? 4 - lv : lv - 5, plural = stones > 1 ? "s" : "";
  const handicap = stones ? ` · ${stones} pierre${plural} de handicap` : "";
  return { level: lv, kyu, human, stones, komi: stones ? 0.5 : 6.5, label: `${kyu} kyu · vous jouez ${human === BLACK ? "Noir" : "Blanc"}${handicap}` };
}
function captureReply(board, settled) {
  const col = board.turn;
  for (const p of POINTS) {
    if (board.c[p] !== 3 - col || settled(p) || countLibs(board, p, 2) !== 1) continue;
    const lib = lastLib;
    if (wouldBeLegal(board, lib, col)) return lib;
  }
  return 0;
}
// Prise d'un groupe adverse en atari au contact des pierres données.
function counterCapture(board, stones) {
  const col = board.turn;
  for (const s of stones) for (const d of DIRS) {
    const q = s + d;
    if (board.c[q] !== 3 - col || countLibs(board, q, 2) !== 1) continue;
    const cap = lastLib;
    if (wouldBeLegal(board, cap, col)) return cap;
  }
  return 0;
}
function rescueReply(board, settled) {
  const col = board.turn, scratch = new Board();
  for (const p of POINTS) {
    if (board.c[p] !== col || settled(p) || countLibs(board, p, 2) !== 1) continue;
    const lib = lastLib;
    if (wouldBeLegal(board, lib, col) && !isSelfAtari(board, lib, col, scratch)) return lib;
    const cap = counterCapture(board, groupOf(board, p).stones);
    if (cap) return cap;
  }
  return 0;
}
// Après une passe adverse : prendre ou sauver ce qui est en atari, sauf les pierres au sort déjà réglé (les prendre coûterait un point).
function urgentReply(board, ownership) {
  const settled = p => Math.abs(ownership[p]) > 0.9;
  return captureReply(board, settled) || rescueReply(board, settled);
}
function safeUrgent(board, history) {
  const col = board.turn, opp = 3 - col, scratch = new Board(), seen = new Set();
  const repeat = p => {
    if (!history) return false;
    scratch.copyFrom(board);
    scratch.turn = col;
    return !play(scratch, p) || history.has(scratch.hash);
  };
  for (const p of POINTS) {
    if (board.c[p] !== opp || countLibs(board, p, 2) !== 1) continue;
    const lib = lastLib;
    if (seen.has(lib) || !wouldBeLegal(board, lib, col) || repeat(lib)) continue;
    seen.add(lib);
    const captured = groupOf(board, p).stones.length;
    scratch.copyFrom(board);
    scratch.turn = col;
    if (!play(scratch, lib)) continue;
    if (countLibs(scratch, lib, 2) >= 2 || captured >= 2) return lib;
  }
  return 0;
}
// L'ordinateur n'abandonne que si la recherche et le score estimé donnent tous deux la partie perdue.
const RESIGN_MOVES = 30, RESIGN_WINRATE = 0.2, RESIGN_MARGIN = 10;
const winrate = c => c?.n ? c.w / c.n : 0;
// Après une passe adverse : le coup urgent s'il existe, une passe si plus rien n'est disputé, sinon null pour jouer normalement.
function replyToPass(board, ownership) {
  const col = board.turn, urg = urgentReply(board, ownership);
  if (urg) return urg;
  const empties = POINTS.filter(p => board.c[p] === EMPTY);
  const settledRatio = empties.filter(p => Math.abs(ownership[p]) > 0.7).length / Math.max(1, empties.length);
  const dame = p => touchMask(board.c, p) === 3;
  const contested = empties.some(p => !isEyeish(board, p, col) && !dame(p) && Math.abs(ownership[p]) < 0.6);
  return !contested || settledRatio > 0.7 ? PASS : null;
}
// Tirage parmi les huit premiers coups, au prorata de leurs visites adoucies par temp.
function drawMove(moves, temp, rng) {
  const cand = moves.slice(0, 8), ws = cand.map(c => Math.pow(c.n, 1 / temp)), tot = ws.reduce((a, x) => a + x, 0);
  let r = rng() * tot;
  return cand.find((_, i) => { r -= ws[i]; return r <= 0; }) ?? moves[0];
}
const chooseBlunder = (board, moves, rng) => {
  const legal = moves.filter(c => !isEyeish(board, c.move, board.turn));
  return legal.length ? legal[Math.trunc(rng() * legal.length)] : null;
};
function genmove(board, opts) {
  const { playouts, temp, blunder } = strengthOf(opts.level ?? STRENGTHS.length - 1), rng = makeRng((opts.seed ?? 7) ^ 0x5bd1e995);
  const res = search(board, { komi: opts.komi, playouts: opts.playouts ?? playouts, timeMs: opts.timeMs ?? MOVE_TIME, seed: opts.seed, history: opts.history, knowledge: opts.knowledge });
  const moves = res.root.children.filter(c => c.n > 0 && c.move !== PASS).sort((a, b) => b.n - a.n);
  const passNode = res.root.children.find(c => c.move === PASS);
  const rootWin = res.root.n ? 1 - res.root.w / res.root.n : 0.5;
  const out = { ownership: Array.from(res.ownership), playouts: res.playouts, ms: res.ms, winrate: rootWin };
  if (!moves.length) return { ...out, move: PASS };
  let best = moves[0];
  const reply = board.last === PASS && board.passes === 1 ? replyToPass(board, res.ownership) : null;
  if (reply !== null) return { ...out, move: reply };
  const settled = Math.abs(res.ownership[best.move]) > 0.9;
  if (passNode?.n >= 20 && board.moves > 16 && settled && winrate(passNode) >= winrate(best) - 0.05) return { ...out, move: PASS };
  const ownScore = estimateScore(board, res.ownership, opts.komi ?? 0) * colorSign(board.turn);
  if (opts.resign !== false && board.moves >= RESIGN_MOVES && rootWin < RESIGN_WINRATE && ownScore <= -RESIGN_MARGIN) return { ...out, move: PASS, resign: true };
  // Aux niveaux tirés au hasard, une capture évidente reste jouée, sauf si la recherche la juge nettement moins bonne.
  const capture = temp > 0 ? safeUrgent(board, opts.history) : 0, urgent = capture && moves.find(c => c.move === capture);
  const chosen = c => ({ ...out, move: c.move, chance: winrate(c), reason: res.root.kn?.map.get(c.move)?.reason ?? "" });
  if (urgent && winrate(urgent) >= winrate(best) - 0.05) return chosen(urgent);
  if (temp > 0) best = drawMove(moves, temp, rng);
  if (rng() < blunder) best = chooseBlunder(board, moves, rng) ?? best;
  return chosen(best);
}
function deadStones(board, ownership) {
  const dead = new Set(), seen = new Set(), safe = [null, bensonAlive(board, BLACK), bensonAlive(board, WHITE)];
  for (const p of POINTS) {
    const v = board.c[p];
    if ((v !== BLACK && v !== WHITE) || seen.has(p)) continue;
    const g = groupOf(board, p);
    g.stones.forEach(s => seen.add(s));
    const avg = g.stones.reduce((a, s) => a + ownership[s], 0) / g.stones.length;
    if (!safe[v].has(p) && (v === BLACK ? avg < -0.3 : avg > 0.3)) g.stones.forEach(s => dead.add(s));
  }
  return dead;
}
function sekiStones(c) {
  const b = new Board(), seki = new Set();
  b.c.set(c);
  const selfAtari = (p, col) => {
    b.c[p] = col;
    let ok = true;
    for (let i = 0; i < 4 && ok; i++) { const q = p + DIRS[i]; if (b.c[q] === 3 - col && countLibs(b, q, 1) === 0) ok = false; }
    const res = ok && countLibs(b, p, 2) <= 1;
    b.c[p] = EMPTY;
    return res;
  };
  for (const p of POINTS) {
    if (c[p] !== EMPTY) continue;
    let touch = 0;
    for (let i = 0; i < 4; i++) { const v = c[p + DIRS[i]]; if (v === BLACK || v === WHITE) touch |= v; }
    if (touch !== 3 || !selfAtari(p, BLACK) || !selfAtari(p, WHITE)) continue;
    for (let i = 0; i < 4; i++) { const q = p + DIRS[i]; if (c[q] === BLACK || c[q] === WHITE) groupOf(b, q).stones.forEach(s => seki.add(s)); }
  }
  return seki;
}
// Seuil au-delà duquel un point d'une région encore ouverte est compté à celui que les simulations lui donnent.
const OWNED = 0.3;
// Une région bordée par une seule couleur lui revient entière. Avec ownership, une région encore ouverte (bordée par les deux
// couleurs) n'est plus ignorée : chacun de ses points va au camp qui le possède nettement, les frontières disputées restent neutres.
function territoryRegion(c, seki, seen, p) {
  const region = [], st = [p];
  let touch = 0, inSeki = false;
  seen[p] = 1;
  while (st.length) {
    const q = st.pop();
    region.push(q);
    for (const d of DIRS) {
      const r = q + d, v = c[r];
      if (v === EMPTY && !seen[r]) { seen[r] = 1; st.push(r); }
      else if (v === BLACK || v === WHITE) { touch |= v; inSeki ||= seki.has(r); }
    }
  }
  return { region, touch, inSeki };
}
function territoryScore(board, dead, komi, ownership = null) {
  const c = board.c.slice(), terr = { 1: [], 2: [] }, prisoners = [0, board.caps[1], board.caps[2]];
  for (const p of dead) { prisoners[3 - c[p]]++; c[p] = EMPTY; }
  const seki = sekiStones(c), seen = new Uint8Array(SIZE);
  for (const p of POINTS) {
    if (c[p] !== EMPTY || seen[p]) continue;
    const { region, touch, inSeki } = territoryRegion(c, seki, seen, p);
    if (inSeki) continue;
    if (touch === BLACK || touch === WHITE) terr[touch].push(...region);
    else if (ownership) {
      terr[BLACK].push(...region.filter(q => ownership[q] >= OWNED));
      terr[WHITE].push(...region.filter(q => ownership[q] <= -OWNED));
    }
  }
  return { territory: { 1: terr[1], 2: terr[2] }, prisoners, black: terr[1].length + prisoners[1], white: terr[2].length + prisoners[2] + komi, margin: terr[1].length + prisoners[1] - terr[2].length - prisoners[2] - komi, seki: [...seki] };
}
function estimateScore(board, ownership, komi) {
  return territoryScore(board, deadStones(board, ownership), komi, ownership).margin;
}
function bensonGroups(board, col) {
  const groups = [], gid = new Int32Array(SIZE).fill(-1);
  for (const p of POINTS) {
    if (board.c[p] !== col || gid[p] >= 0) continue;
    const g = groupOf(board, p), id = groups.length;
    g.stones.forEach(s => gid[s] = id);
    groups.push({ stones: g.stones, libs: new Set(g.libs) });
  }
  return { groups, gid };
}
// Région sans pierre de col contenant p, avec les groupes de col qui la bordent.
function bensonRegion(c, col, gid, seen, p) {
  const pts = [], st = [p], nb = new Set();
  seen[p] = 1;
  while (st.length) {
    const q = st.pop();
    pts.push(q);
    for (const d of DIRS) {
      const r = q + d;
      if (c[r] === col) nb.add(gid[r]);
      else if (c[r] !== EDGE && !seen[r]) { seen[r] = 1; st.push(r); }
    }
  }
  return { pts, nb: [...nb] };
}
function bensonAlive(board, col) {
  const c = board.c, { groups, gid } = bensonGroups(board, col), seen = new Uint8Array(SIZE);
  let live = [];
  for (const p of POINTS) if (c[p] !== col && !seen[p]) live.push(bensonRegion(c, col, gid, seen, p));
  // Une région est vitale pour un groupe si tous ses points vides en sont des libertés.
  const isVital = (r, g) => r.nb.includes(g) && r.pts.every(q => c[q] !== EMPTY || groups[g].libs.has(q));
  let alive = groups.map((_, i) => i), before;
  do {
    before = alive;
    live = live.filter(r => r.nb.every(g => before.includes(g)));
    alive = before.filter(g => live.filter(r => isVital(r, g)).length >= 2);
  } while (alive.length !== before.length);
  return new Set(alive.flatMap(g => groups[g].stones));
}
const CROSS = [[1, W], [-1, W], [1, -W], [-1, -W]];
let readBudget = 0;
function captureMove(b, p, depth) {
  const libs = countLibs(b, p, 3), lib = lastLib;
  if (libs === 1) return wouldBeLegal(b, lib, b.turn) ? lib : 0;
  if (libs > 2 || depth <= 0 || --readBudget < 0) return 0;
  for (const m of groupOf(b, p).libs) {
    const t = b.clone();
    if (!play(t, m) || t.c[p] === EMPTY) continue;
    if (!escapeMove(t, p, depth - 1)) return m;
  }
  return 0;
}
function escapeMove(b, p, depth) {
  const col = b.c[p], g = groupOf(b, p);
  if (g.libs.length >= 3 || depth <= 0 || --readBudget < 0) return -1;
  const cands = [...g.libs];
  for (const s of g.stones) for (const d of DIRS) if (b.c[s + d] === 3 - col && countLibs(b, s + d, 2) === 1) cands.push(lastLib);
  for (const m of cands) {
    const t = b.clone();
    if (!play(t, m) || t.c[p] === EMPTY) continue;
    const l = countLibs(t, p, 3);
    if (l >= 3 || (l === 2 && !captureMove(t, p, depth - 1))) return m;
  }
  return 0;
}
function tactical(b, p) {
  const col = b.c[p];
  if (countLibs(b, p, 4) >= 4) return { status: "safe", attack: 0, defend: 0 };
  const a = b.clone();
  a.ko = b.turn === 3 - col ? b.ko : 0; a.turn = 3 - col; readBudget = 400;
  const attack = captureMove(a, p, 30);
  if (!attack) return { status: "safe", attack: 0, defend: 0 };
  const d = b.clone();
  d.ko = b.turn === col ? b.ko : 0; d.turn = col; readBudget = 400;
  const defend = escapeMove(d, p, 30);
  return { status: defend ? "unsettled" : "dead", attack, defend: Math.max(0, defend) };
}
const isStone = v => v === BLACK || v === WHITE;
const distance = (p, q) => Math.abs(px(p) - px(q)) + Math.abs(py(p) - py(q));
function findChains(b) {
  const chains = [], cid = new Int16Array(SIZE).fill(-1);
  for (const p of POINTS) {
    if (!isStone(b.c[p]) || cid[p] >= 0) continue;
    const g = groupOf(b, p);
    g.id = chains.length;
    g.stones.forEach(s => cid[s] = g.id);
    chains.push(g);
  }
  for (const g of chains) g.tac = g.libs.length <= 3 ? tactical(b, g.stones[0]) : { status: "safe", attack: 0, defend: 0 };
  return { chains, cid };
}
function unionFind(n) {
  const parent = Array.from({ length: n }, (_, i) => i);
  const find = i => {
    if (parent[i] !== i) parent[i] = find(parent[i]);
    return parent[i];
  };
  const union = (i, j) => { parent[find(i)] = find(j); };
  return { find, union };
}
// Deux chaînes de même couleur qui partagent au moins deux libertés sont liées.
function linkBySharedLiberties(chains, cid, union) {
  for (const g of chains) {
    const shared = new Map();
    for (const l of g.libs) for (const j of new Set(DIRS.map(d => cid[l + d]))) shared.set(j, (shared.get(j) ?? 0) + 1);
    for (const [j, n] of shared) if (n >= 2 && j > g.id && chains[j].color === g.color) union(g.id, j);
  }
}
// Diagonale dont l'adversaire n'occupe aucun des deux points de coupe.
function linkDiagonals(c, cid, p, union) {
  const v = c[p];
  for (let i = 0; i < 4; i++) {
    const q = p + DIAG[i];
    if (c[q] === v && cid[q] !== cid[p] && c[p + CROSS[i][0]] !== 3 - v && c[p + CROSS[i][1]] !== 3 - v) union(cid[p], cid[q]);
  }
}
// Saut d'un point que l'adversaire n'encadre pas des deux côtés.
function linkJumps(c, cid, p, union) {
  const v = c[p];
  for (const d of DIRS) {
    const m = p + d, q = p + 2 * d;
    if (q < 0 || q >= SIZE || c[m] !== EMPTY || c[q] !== v || cid[q] === cid[p]) continue;
    const side = Math.abs(d) === 1 ? W : 1;
    if (c[m + side] !== 3 - v || c[m - side] !== 3 - v) union(cid[p], cid[q]);
  }
}
function analysisRegion(c, cid, deadMark, rid, p, id) {
  const pts = [], st = [p], border = new Set();
  let touch = 0;
  rid[p] = id;
  while (st.length) {
    const q = st.pop();
    pts.push(q);
    for (const d of DIRS) {
      const r = q + d, v = c[r];
      if (v === EDGE || rid[r] >= 0) continue;
      if (v === EMPTY || deadMark[r]) { rid[r] = id; st.push(r); }
      else { touch |= v; border.add(cid[r]); }
    }
  }
  return { pts: pts.filter(q => c[q] === EMPTY), all: pts, touch, border: [...border] };
}
function findRegions(c, cid, deadMark) {
  const regions = [], rid = new Int16Array(SIZE).fill(-1);
  for (const p of POINTS) {
    if ((c[p] !== EMPTY && !deadMark[p]) || rid[p] >= 0) continue;
    regions.push(analysisRegion(c, cid, deadMark, rid, p, regions.length));
  }
  return regions;
}
// Petite région bordée par une seule couleur : un œil possible.
const isEyeSpace = r => isStone(r.touch) && r.all.length <= 12;
function influence(c, deadMark) {
  const inf = new Float32Array(SIZE), w = [4, 3, 2, 1];
  for (const p of POINTS) {
    if (!isStone(c[p]) || deadMark[p]) continue;
    const s = colorSign(c[p]);
    for (const q of POINTS) {
      const d = distance(p, q);
      if (d <= 3) inf[q] += s * w[d];
    }
  }
  return inf;
}
function gatherArmies(chains, find) {
  const armies = [], aidOf = new Map(), aid = new Int16Array(SIZE).fill(-1);
  for (const g of chains) {
    const r = find(g.id);
    if (!aidOf.has(r)) {
      aidOf.set(r, armies.length);
      armies.push({ color: g.color, chains: [], stones: [], libs: new Set(), regions: [], eyes: 0, pot: 0, space: 0, code: 3 });
    }
    const a = armies[aidOf.get(r)];
    a.chains.push(g);
    a.stones.push(...g.stones);
    g.libs.forEach(l => a.libs.add(l));
    g.stones.forEach(s => aid[s] = aidOf.get(r));
  }
  return { armies, aid, aidOf };
}
function eyeValue(b, r) {
  const n = r.pts.length, inR = new Set(r.all);
  if (n === 0) return r.all.length >= 3 ? 1 : 0.5;
  if (n === 1) return r.all.length === 1 && !isEyeish(b, r.pts[0], r.touch) ? 0 : 1;
  if (n <= 3) return 1;
  if (n === 4 && r.all.every(q => DIRS.filter(d => inR.has(q + d)).length === 2)) return 1;
  if (n <= 5) return 1.5;
  return 2;
}
// Points vides à deux pas au plus de l'armée, hors de ses régions : ceux qu'elle influence et ceux où elle peut s'étendre.
function measureSpace(c, inf, a) {
  const s = colorSign(a.color), inRegion = new Set(a.regions.flatMap(r => r.all));
  const near = POINTS.filter(q => c[q] === EMPTY && !inRegion.has(q) && a.stones.some(p => distance(p, q) <= 2));
  a.eyes = Math.min(3, a.eyes);
  a.pot = Math.min(1.5, near.filter(q => inf[q] * s >= 3).length / 6);
  a.space = near.filter(q => inf[q] * s >= -1).length;
}
// De 6 (vie inconditionnelle) à 1 (morte).
function armyCode(a, benson) {
  const unsettled = a.chains.some(g => g.tac.status !== "safe"), shape = a.eyes + a.pot;
  if (a.stones.every(q => benson.has(q))) return 6;
  if (a.chains.every(g => g.tac.status === "dead")) return 1;
  if (a.eyes >= 2 && !unsettled) return 5;
  if (shape >= 2) return 4;
  if (shape >= 1 || a.space >= 8 || a.libs.size >= 5) return 3;
  if (unsettled || shape >= 0.5 || a.space >= 4) return 2;
  return 1;
}
function analyze(b) {
  const c = b.c, { chains, cid } = findChains(b), { find, union } = unionFind(chains.length);
  linkBySharedLiberties(chains, cid, union);
  for (const p of POINTS) {
    if (!isStone(c[p])) continue;
    linkDiagonals(c, cid, p, union);
    linkJumps(c, cid, p, union);
  }
  const deadMark = new Uint8Array(SIZE);
  for (const g of chains) if (g.tac.status === "dead") g.stones.forEach(s => deadMark[s] = 1);
  const regions = findRegions(c, cid, deadMark), eyeSpaces = regions.filter(isEyeSpace);
  for (const r of eyeSpaces) r.border.forEach(j => union(r.border[0], j));
  const inf = influence(c, deadMark), { armies, aid, aidOf } = gatherArmies(chains, find);
  for (const r of eyeSpaces) {
    const a = armies[aidOf.get(find(r.border[0]))];
    a.regions.push(r);
    a.eyes += eyeValue(b, r);
  }
  const benson = [null, bensonAlive(b, BLACK), bensonAlive(b, WHITE)];
  for (const a of armies) {
    measureSpace(c, inf, a);
    a.code = armyCode(a, benson[a.color]);
  }
  return { chains, cid, armies, aid, inf, regions };
}
function suggestTactical(b, A, add, pen) {
  const col = b.turn;
  for (const g of A.chains) {
    const t = g.tac, big = Math.min(0.12, g.stones.length * 0.03);
    if (t.status === "safe") continue;
    const dead = t.status === "dead";
    if (g.color !== col) add(t.attack, g.libs.length === 1 ? "capture" : "ladder", (dead ? 0.68 : 0.84) + big, 40);
    else if (dead) g.libs.forEach(l => pen.set(l, "lost"));
    else add(t.defend, "save", 0.84 + big, 40);
  }
}
function adjacentArmies(b, aid, p, color) {
  const ids = new Set();
  for (const d of DIRS) if (b.c[p + d] === color) ids.add(aid[p + d]);
  return [...ids];
}
function suggestLinks(b, A, add) {
  const col = b.turn, scratch = new Board();
  for (const p of POINTS) {
    if (b.c[p] !== EMPTY) continue;
    const mine = adjacentArmies(b, A.aid, p, col), theirs = adjacentArmies(b, A.aid, p, 3 - col);
    if (mine.length >= 2 && mine.some(i => A.armies[i].code <= 3)) add(p, "connect", 0.62, 10);
    if (theirs.length >= 2 && theirs.some(i => A.armies[i].code <= 4) && !isSelfAtari(b, p, col, scratch)) add(p, "cut", 0.6, 10);
  }
}
// Point de la région qui touche le plus d'autres points de la région, le premier à égalité.
function vitalPoint(r) {
  const inR = new Set(r.all);
  let vital = 0, best = -1;
  for (const q of r.pts) {
    const k = DIRS.filter(d => inR.has(q + d)).length;
    if (k > best) { best = k; vital = q; }
  }
  return vital;
}
function suggestEyes(b, a, add) {
  const own = a.color === b.turn;
  for (const r of a.regions) if (r.pts.length >= 3 && r.pts.length <= 6) add(vitalPoint(r), own ? "eye" : "kill", 0.7, 15);
  if (!own || a.code > 3 || a.libs.size > 3) return;
  for (const l of a.libs) if (countEmpty(b, l) >= 3) add(l, "run", 0.58, 8);
}
const APPROACHES = [[2, 4], [6, 4], [4, 2], [4, 6], [2, 2], [6, 6], [2, 6], [6, 2]];
function suggest(b) {
  const A = analyze(b), col = b.turn, map = new Map(), pen = new Map();
  const add = (p, reason, value, weight) => {
    if (!p || p < 0 || b.c[p] !== EMPTY || !wouldBeLegal(b, p, col)) return;
    const o = map.get(p);
    if (!o || value > o.value) map.set(p, { reason, value, weight });
  };
  suggestTactical(b, A, add, pen);
  suggestLinks(b, A, add);
  for (const a of A.armies) if (a.code >= 2 && a.code <= 4) suggestEyes(b, a, add);
  if (b.moves <= 1) add(pt(4, 4), "center", 0.7, 20);
  if (b.moves <= 3) for (const [x, y] of APPROACHES) add(pt(x, y), "approach", 0.58, 8);
  for (const p of map.keys()) pen.delete(p);
  return { map, pen, analysis: A };
}
function replay(moves, stones = 0) {
  const b = placeHandicap(new Board(), stones), history = new Set([b.hash]);
  for (const m of moves) {
    playOrPass(b, m);
    history.add(b.hash);
  }
  return { b, history };
}
// Requêtes de l'interface, du worker ou du fil principal ; quick réduit les budgets quand le moteur tourne sur le fil principal.
function answer({ kind, moves, komi, level, stones, seed }, quick = false) {
  const { b, history } = replay(moves, stones), base = { komi, seed, history };
  // Après un score contesté, la partie reprend malgré les passes accumulées : seule la dernière compte.
  if (b.passes >= 2) b.passes = 1;
  if (kind === "analyse") return { ownership: estimateOwnership(b, { ...base, playouts: quick ? 1500 : 4000, timeMs: quick ? 2000 : 4000 }) };
  if (kind === "hint") return genmove(b, { ...base, playouts: quick ? 4000 : 20000, timeMs: quick ? 2500 : 4000, resign: false });
  return genmove(b, { ...base, level, timeMs: quick ? 700 : MOVE_TIME });
}
export { tactical, analyze, suggest, SIZE, PASS, BLACK, WHITE, POINTS, pt, px, py, Board, play, wouldBeLegal, isEyeish, search, estimateOwnership, genmove, STRENGTHS, FORCES, FORCE_START, deadStones, territoryScore, bensonAlive, makeRng, placeHandicap, levelSetup, replay, answer, LEVEL_FLOOR, LEVEL_START, LEVEL_CEIL, setClock };
