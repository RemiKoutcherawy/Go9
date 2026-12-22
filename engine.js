const N = 9, W = N + 2, SIZE = W * W, PASS = 0, EMPTY = 0, BLACK = 1, WHITE = 2, EDGE = 3;
const DIRS = [1, -1, W, -W], DIAG = [W + 1, W - 1, 1 - W, -1 - W];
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
function isSelfAtari(b, p, col, scratch) {
  let empties = 0;
  for (let i = 0; i < 4; i++) if (b.c[p + DIRS[i]] === EMPTY) empties++;
  if (empties >= 2) return false;
  scratch.copyFrom(b);
  scratch.turn = col;
  if (!play(scratch, p)) return true;
  return countLibs(scratch, p, 2) === 1 && groupSize >= 2;
}
function makeRng(seed) {
  let s = seed >>> 0 || 1;
  return () => { s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; };
}
function pushTac(out, m) {
  for (let i = 0; i < out.length; i++) if (out[i] === m) return;
  out.push(m);
}
function saveAtari(b, q, col, opp, out) {
  const g = groupOf(b, q), esc = g.libs[0];
  for (const s of g.stones) for (let j = 0; j < 4; j++) {
    const r = s + DIRS[j];
    if (b.c[r] === opp && countLibs(b, r, 2) === 1) pushTac(out, lastLib);
  }
  let gain = 0;
  for (let j = 0; j < 4; j++) if (b.c[esc + DIRS[j]] === EMPTY) gain++;
  if (gain >= 2) pushTac(out, esc);
}
function tacticalMoves(b, out) {
  const col = b.turn, opp = 3 - col;
  out.length = 0;
  if (b.last > PASS) {
    for (let i = -1; i < 4; i++) {
      const q = i < 0 ? b.last : b.last + DIRS[i];
      if (b.c[q] === opp && countLibs(b, q, 2) === 1) pushTac(out, lastLib);
    }
    for (let i = 0; i < 4; i++) {
      const q = b.last + DIRS[i];
      if (b.c[q] === col && countLibs(b, q, 2) === 1) saveAtari(b, q, col, opp, out);
    }
  }
  for (const p of POINTS) {
    if (b.c[p] === opp && countLibs(b, p, 2) === 1) pushTac(out, lastLib);
  }
  for (const p of POINTS) {
    if (b.c[p] === col && countLibs(b, p, 2) === 1) saveAtari(b, p, col, opp, out);
  }
  return out;
}
const tacBuf = [], locBuf = [];
function addLocal(b, p, col, scratch) {
  if (b.c[p] !== EMPTY || isEyeish(b, p, col) || !wouldBeLegal(b, p, col) || isSelfAtari(b, p, col, scratch)) return;
  for (let i = 0; i < locBuf.length; i++) if (locBuf[i] === p) return;
  locBuf.push(p);
}
function localMove(b, rng, scratch) {
  if (b.last <= PASS || rng() > 0.55) return 0;
  const col = b.turn;
  locBuf.length = 0;
  for (let i = 0; i < 4; i++) {
    addLocal(b, b.last + DIRS[i], col, scratch);
    addLocal(b, b.last + DIAG[i], col, scratch);
  }
  return locBuf.length ? locBuf[(rng() * locBuf.length) | 0] : 0;
}
function playoutMove(b, rng, scratch) {
  const col = b.turn;
  const tac = tacticalMoves(b, tacBuf);
  let chosen = 0, seenTac = 0;
  for (let i = 0; i < tac.length; i++) {
    if (!wouldBeLegal(b, tac[i], col) || isSelfAtari(b, tac[i], col, scratch)) continue;
    seenTac++;
    if (rng() * seenTac < 1) chosen = tac[i];
  }
  if (chosen) return chosen;
  const local = localMove(b, rng, scratch);
  if (local) return local;
  const start = (rng() * 81) | 0;
  for (let k = 0; k < 81; k++) {
    const p = POINTS[(start + k) % 81];
    if (b.c[p] !== EMPTY || isEyeish(b, p, col) || !wouldBeLegal(b, p, col)) continue;
    if (isSelfAtari(b, p, col, scratch) && rng() < 0.9) continue;
    return p;
  }
  return PASS;
}
const areaSeen = new Uint8Array(SIZE), areaStack = new Int16Array(SIZE), areaCells = new Int16Array(SIZE);
function areaOwner(b, own) {
  areaSeen.fill(0);
  for (const p of POINTS) {
    const v = b.c[p];
    if (v === BLACK || v === WHITE) { own[p] = v; continue; }
    if (areaSeen[p]) continue;
    let sp = 0, n = 0, bl = 0, wh = 0;
    areaStack[sp++] = p; areaSeen[p] = 1;
    while (sp) {
      const q = areaStack[--sp];
      areaCells[n++] = q;
      for (let i = 0; i < 4; i++) {
        const r = q + DIRS[i], c = b.c[r];
        if (c === EMPTY && !areaSeen[r]) { areaSeen[r] = 1; areaStack[sp++] = r; }
        else if (c === BLACK) bl = 1;
        else if (c === WHITE) wh = 1;
      }
    }
    const owner = bl && !wh ? BLACK : wh && !bl ? WHITE : EMPTY;
    for (let i = 0; i < n; i++) own[areaCells[i]] = owner;
  }
  return own;
}
function playout(b, rng, scratch, amaf, own) {
  let limit = 200;
  while (b.passes < 2 && limit-- > 0) {
    const col = b.turn, p = playoutMove(b, rng, scratch);
    if (p !== PASS && amaf[p] === 0) amaf[p] = col;
    if (!play(b, p)) play(b, PASS);
  }
  areaOwner(b, own);
  let s = 0;
  for (const p of POINTS) s += own[p] === BLACK ? 1 : own[p] === WHITE ? -1 : 0;
  return s;
}
class Node {
  constructor(move, color, parent) {
    this.move = move; this.color = color; this.parent = parent; this.children = null;
    this.n = 0; this.w = 0; this.rn = 0; this.rw = 0; this.pn = 0; this.pw = 0;
  }
}
function prior(b, p, col, scratch, tacSet, kn) {
  if (p === PASS) return b.moves > 30 ? [0.5, 10] : [0.1, 20];
  const k = kn && kn.map.get(p);
  if (k) return [k.value, k.weight];
  if (kn && kn.pen.has(p)) return [0.08, 40];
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
    let beta = ch.rn / (ch.rn + n + ch.rn * n / 3000 + 1e-9);
    if (ch.pn >= 30) beta *= 0.25;
    const rv = ch.rn ? ch.rw / ch.rn : 0.5;
    const v = (1 - beta) * val + beta * rv + 0.15 * Math.sqrt(logn / (ch.n + 1));
    if (v > bv) { bv = v; best = ch; }
  }
  return best;
}
function search(root0, opts) {
  const komi = opts.komi ?? 0, playouts = opts.playouts ?? 5000, timeLimit = opts.timeMs ?? 5000;
  const rng = makeRng(opts.seed ?? 12345), history = opts.history ?? null;
  const b = new Board(), scratch = new Board(), amaf = new Uint8Array(SIZE), own = new Uint8Array(SIZE);
  const ownSum = new Float64Array(SIZE), root = new Node(PASS, 3 - root0.turn, null);
  const t0 = Date.now(), path = [];
  let done = 0;
  root.kn = opts.knowledge === false ? null : suggest(root0);
  expand(root, root0, scratch, history, root.kn);
  while (done < playouts && (done & 63 || Date.now() - t0 < timeLimit)) {
    b.copyFrom(root0);
    amaf.fill(0);
    path.length = 0;
    let node = root;
    path.push(node);
    while (node.children && node.children.length) {
      node = selectChild(node);
      play(b, node.move) || play(b, PASS);
      if (node.move !== PASS && amaf[node.move] === 0) amaf[node.move] = node.color;
      path.push(node);
      if (b.passes >= 2) break;
    }
    if (b.passes < 2 && node.n >= 2 && !node.children) {
      expand(node, b, scratch, null, opts.knowledge === false ? null : suggest(b));
      if (node.children.length) {
        node = selectChild(node);
        play(b, node.move) || play(b, PASS);
        if (node.move !== PASS && amaf[node.move] === 0) amaf[node.move] = node.color;
        path.push(node);
      }
    }
    const score = playout(b, rng, scratch, amaf, own) - komi;
    for (const p of POINTS) ownSum[p] += own[p] === BLACK ? 1 : own[p] === WHITE ? -1 : 0;
    const winner = score > 0 ? BLACK : WHITE;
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
    done++;
  }
  const ownership = new Float32Array(SIZE);
  for (const p of POINTS) ownership[p] = ownSum[p] / Math.max(1, done);
  return { root, ownership, playouts: done, ms: Date.now() - t0 };
}
function rankName(level) {
  return level < 25 ? `${25 - level} kyu` : `${level - 24} dan`;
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
const LEVEL_FLOOR = 0, LEVEL_START = 4, LEVEL_CEIL = 39;
function placeHandicap(b, n) {
  const pts = HANDICAP[n] || [];
  for (const [x, y] of pts) {
    const p = pt(x, y);
    b.c[p] = BLACK;
    b.hash ^= ZOB[BLACK * SIZE + p];
  }
  if (pts.length) { b.turn = WHITE; b.moves = pts.length; }
  return b;
}
function levelSetup(level) {
  const lv = Math.max(LEVEL_FLOOR, Math.min(LEVEL_CEIL, level | 0));
  if (lv <= 7) {
    const stones = 9 - lv;
    return { level: lv, stones, komi: 0.5, strength: 0, label: `25 kyu · ${stones} pierres` };
  }
  if (lv === 8) return { level: lv, stones: 0, komi: 0.5, strength: 0, label: "25 kyu · sans komi" };
  const strength = lv - 9;
  return { level: lv, stones: 0, komi: 6.5, strength, label: rankName(strength) };
}
function urgentReply(board) {
  const col = board.turn, opp = 3 - col, scratch = new Board();
  for (const p of POINTS) {
    if (board.c[p] !== opp || countLibs(board, p, 2) !== 1) continue;
    if (wouldBeLegal(board, lastLib, col)) return lastLib;
  }
  for (const p of POINTS) {
    if (board.c[p] !== col || countLibs(board, p, 2) !== 1) continue;
    const lib = lastLib;
    if (wouldBeLegal(board, lib, col) && !isSelfAtari(board, lib, col, scratch)) return lib;
    const g = groupOf(board, p);
    for (const s of g.stones) for (const d of DIRS) {
      const q = s + d;
      if (board.c[q] !== opp || countLibs(board, q, 2) !== 1) continue;
      if (wouldBeLegal(board, lastLib, col)) return lastLib;
    }
  }
  return 0;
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
function levelPlayouts(level) {
  const lv = Math.max(0, level | 0);
  return Math.min(150000, Math.round(1800 * Math.pow(1.11, lv)));
}
function genmove(board, opts) {
  const level = opts.level ?? 10, rng = makeRng((opts.seed ?? 7) ^ 0x5bd1e995);
  const res = search(board, { komi: opts.komi, playouts: opts.playouts ?? levelPlayouts(level), timeMs: opts.timeMs ?? 8000, seed: opts.seed, history: opts.history, knowledge: opts.knowledge });
  const col = board.turn, sign = col === BLACK ? 1 : -1;
  const kids = res.root.children.filter(c => c.n > 0).sort((a, b) => b.n - a.n);
  const passNode = res.root.children.find(c => c.move === PASS);
  const moves = kids.filter(c => c.move !== PASS);
  const winrate = c => c && c.n ? c.w / c.n : 0;
  const rootWin = res.root.n ? 1 - res.root.w / res.root.n : 0.5;
  const out = { ownership: Array.from(res.ownership), playouts: res.playouts, ms: res.ms, winrate: rootWin };
  if (!moves.length) return { ...out, move: PASS };
  let best = moves[0];
  const settled = p => Math.abs(res.ownership[p]) > 0.9;
  const ownScore = estimateScore(board, res.ownership, opts.komi ?? 0) * sign;
  const empties = POINTS.filter(p => board.c[p] === EMPTY), settledRatio = empties.filter(p => Math.abs(res.ownership[p]) > 0.7).length / Math.max(1, empties.length);
  if (board.last === PASS && board.passes === 1) {
    const urg = urgentReply(board);
    if (urg) return { ...out, move: urg };
    const dame = p => {
      let bl = 0, wh = 0;
      for (let i = 0; i < 4; i++) { const v = board.c[p + DIRS[i]]; if (v === BLACK) bl = 1; else if (v === WHITE) wh = 1; }
      return bl && wh;
    };
    const contested = POINTS.some(p => board.c[p] === EMPTY && !isEyeish(board, p, col) && !dame(p) && Math.abs(res.ownership[p]) < 0.6);
    if (!contested || ownScore >= 0 || settledRatio > 0.7) return { ...out, move: PASS };
  }
  if (board.last === PASS && board.moves > 0 && ownScore > 0 && settledRatio > 0.7) return { ...out, move: PASS };
  if (passNode && passNode.n >= 20 && board.moves > 16 && settled(best.move) && winrate(passNode) >= winrate(best) - 0.05) return { ...out, move: PASS };
  const behind = -ownScore;
  if (board.moves >= 16 && behind >= 10 && (behind > empties.length || behind >= 18 || (behind >= 12 && settledRatio > 0.65))) return { ...out, move: PASS, resign: true };
  if (rootWin < 0.04 && board.moves > 30 && res.playouts >= 2000) return { ...out, move: PASS, resign: true };
  const urgent = safeUrgent(board, opts.history);
  if (urgent) {
    const why = res.root.kn && res.root.kn.map.get(urgent);
    return { ...out, move: urgent, reason: why ? REASONS[why.reason] : "" };
  }
  const temp = Math.max(0, (12 - level) / 6);
  if (temp > 0) {
    const cand = moves.slice(0, 8), ws = cand.map(c => Math.pow(c.n, 1 / temp)), tot = ws.reduce((a, x) => a + x, 0);
    let r = rng() * tot;
    for (let i = 0; i < cand.length; i++) { r -= ws[i]; if (r <= 0) { best = cand[i]; break; } }
  }
  if (level < 8 && rng() < (8 - level) * 0.03) {
    const legal = moves.filter(c => !isEyeish(board, c.move, col));
    if (legal.length) best = legal[(rng() * legal.length) | 0];
  }
  const why = res.root.kn && res.root.kn.map.get(best.move);
  return { ...out, move: best.move, moveWinrate: winrate(best), passWinrate: winrate(passNode), reason: why ? REASONS[why.reason] : "" };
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
function territoryScore(board, dead, komi) {
  const c = board.c.slice(), terr = { 1: [], 2: [] }, prisoners = [0, board.caps[1], board.caps[2]];
  for (const p of dead) { prisoners[3 - c[p]]++; c[p] = EMPTY; }
  const seki = sekiStones(c);
  const seen = new Uint8Array(SIZE), region = [];
  for (const p of POINTS) {
    if (c[p] !== EMPTY || seen[p]) continue;
    region.length = 0;
    let touch = 0, inSeki = false;
    const st = [p];
    seen[p] = 1;
    while (st.length) {
      const q = st.pop();
      region.push(q);
      for (const d of DIRS) {
        const r = q + d, v = c[r];
        if (v === EMPTY && !seen[r]) { seen[r] = 1; st.push(r); }
        else if (v === BLACK || v === WHITE) { touch |= v; if (seki.has(r)) inSeki = true; }
      }
    }
    if ((touch === BLACK || touch === WHITE) && !inSeki) terr[touch].push(...region);
  }
  return { territory: { 1: terr[1], 2: terr[2] }, prisoners, black: terr[1].length + prisoners[1], white: terr[2].length + prisoners[2] + komi, margin: terr[1].length + prisoners[1] - terr[2].length - prisoners[2] - komi, seki: [...seki] };
}
function estimateScore(board, ownership, komi) {
  const s = territoryScore(board, deadStones(board, ownership), komi);
  return s.margin;
}
function bensonAlive(board, col) {
  const c = board.c, groups = new Map(), gid = new Int32Array(SIZE).fill(-1), regions = [];
  for (const p of POINTS) {
    if (c[p] !== col || gid[p] >= 0) continue;
    const g = groupOf(board, p), id = groups.size;
    g.stones.forEach(s => gid[s] = id);
    groups.set(id, g);
  }
  const rid = new Int32Array(SIZE).fill(-1);
  for (const p of POINTS) {
    if (c[p] === col || rid[p] >= 0) continue;
    const pts = [], st = [p], id = regions.length;
    rid[p] = id;
    while (st.length) {
      const q = st.pop();
      pts.push(q);
      for (const d of DIRS) { const r = q + d; if (c[r] !== col && c[r] !== EDGE && rid[r] < 0) { rid[r] = id; st.push(r); } }
    }
    const nb = new Set();
    for (const q of pts) for (const d of DIRS) if (c[q + d] === col) nb.add(gid[q + d]);
    regions.push({ pts, nb });
  }
  const live = new Set(regions.map((_, i) => i));
  let alive = new Set(groups.keys());
  for (;;) {
    for (const i of [...live]) if ([...regions[i].nb].some(g => !alive.has(g))) live.delete(i);
    const vital = new Map([...alive].map(g => [g, 0]));
    for (const i of live) {
      const r = regions[i];
      for (const g of r.nb) {
        if (!alive.has(g)) continue;
        const libs = new Set(groups.get(g).libs);
        if (r.pts.every(q => c[q] !== EMPTY || libs.has(q))) vital.set(g, vital.get(g) + 1);
      }
    }
    const next = new Set([...alive].filter(g => vital.get(g) >= 2));
    if (next.size === alive.size) break;
    alive = next;
  }
  const res = new Set();
  for (const g of alive) groups.get(g).stones.forEach(s => res.add(s));
  return res;
}
const REASONS = { capture: "capture", ladder: "prend en échelle", kill: "détruit un œil", save: "sauve une chaîne menacée", connect: "relie deux groupes", cut: "coupe deux groupes adverses", eye: "fait un œil", run: "renforce un groupe faible", center: "prend le centre", approach: "s'installe près du centre", lost: "échelle perdue" };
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
  return { status: defend ? "unsettled" : "dead", attack, defend: defend > 0 ? defend : 0 };
}
function analyze(b) {
  const chains = [], cid = new Int16Array(SIZE).fill(-1), c = b.c;
  for (const p of POINTS) {
    const v = c[p];
    if ((v !== BLACK && v !== WHITE) || cid[p] >= 0) continue;
    const g = groupOf(b, p);
    g.id = chains.length;
    g.stones.forEach(s => cid[s] = g.id);
    chains.push(g);
  }
  for (const g of chains) g.tac = g.libs.length <= 3 ? tactical(b, g.stones[0]) : { status: "safe", attack: 0, defend: 0 };
  const parent = chains.map((_, i) => i), find = i => parent[i] === i ? i : (parent[i] = find(parent[i])), union = (i, j) => { parent[find(i)] = find(j); };
  const shared = new Map();
  for (const g of chains) for (const l of g.libs) for (const d of DIRS) {
    const j = cid[l + d];
    if (j > g.id && chains[j].color === g.color) { const k = g.id * 1000 + j; if (!shared.has(k)) shared.set(k, new Set()); shared.get(k).add(l); }
  }
  for (const [k, s] of shared) if (s.size >= 2) union(Math.floor(k / 1000), k % 1000);
  for (const p of POINTS) {
    const v = c[p];
    if (v !== BLACK && v !== WHITE) continue;
    for (let i = 0; i < 4; i++) {
      const q = p + DIAG[i];
      if (c[q] === v && cid[q] !== cid[p] && c[p + CROSS[i][0]] !== 3 - v && c[p + CROSS[i][1]] !== 3 - v) union(cid[p], cid[q]);
    }
    for (const d of DIRS) {
      const m = p + d, q = p + 2 * d;
      if (q < 0 || q >= SIZE || c[m] !== EMPTY || c[q] !== v || cid[q] === cid[p]) continue;
      const side = d === 1 || d === -1 ? W : 1;
      if (c[m + side] !== 3 - v || c[m - side] !== 3 - v) union(cid[p], cid[q]);
    }
  }
  const deadMark = new Uint8Array(SIZE);
  for (const g of chains) if (g.tac.status === "dead") g.stones.forEach(s => deadMark[s] = 1);
  const regions = [], rid = new Int16Array(SIZE).fill(-1);
  for (const p of POINTS) {
    if ((c[p] !== EMPTY && !deadMark[p]) || rid[p] >= 0) continue;
    const pts = [], st = [p], border = new Set(), id = regions.length;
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
    const empties = pts.filter(q => c[q] === EMPTY);
    regions.push({ pts: empties, all: pts, touch, border: [...border] });
  }
  for (const r of regions) if ((r.touch === BLACK || r.touch === WHITE) && r.all.length <= 12 && r.border.length > 1) for (const j of r.border) union(r.border[0], j);
  const inf = new Float32Array(SIZE), w = [4, 3, 2, 1];
  for (const p of POINTS) {
    const v = c[p];
    if ((v !== BLACK && v !== WHITE) || deadMark[p]) continue;
    const s = v === BLACK ? 1 : -1;
    for (const q of POINTS) { const d = Math.abs(px(p) - px(q)) + Math.abs(py(p) - py(q)); if (d <= 3) inf[q] += s * w[d]; }
  }
  const armies = [], aidOf = new Map(), aid = new Int16Array(SIZE).fill(-1), benson = [null, bensonAlive(b, BLACK), bensonAlive(b, WHITE)];
  for (const g of chains) {
    const r = find(g.id);
    if (!aidOf.has(r)) { aidOf.set(r, armies.length); armies.push({ color: g.color, chains: [], stones: [], libs: new Set(), regions: [], eyes: 0, pot: 0, space: 0, code: 3 }); }
    const a = armies[aidOf.get(r)];
    a.chains.push(g); a.stones.push(...g.stones); g.libs.forEach(l => a.libs.add(l));
    g.stones.forEach(s => aid[s] = aidOf.get(r));
  }
  const eyeValue = (r, col) => {
    const n = r.pts.length, inR = new Set(r.all);
    if (n === 0) return r.all.length >= 3 ? 1 : 0.5;
    if (n === 1) return r.all.length === 1 && !isEyeish(b, r.pts[0], col) ? 0 : 1;
    if (n <= 3) return 1;
    if (n === 4 && r.all.every(q => DIRS.filter(d => inR.has(q + d)).length === 2)) return 1;
    if (n <= 5) return 1.5;
    return 2;
  };
  for (const r of regions) {
    if ((r.touch !== BLACK && r.touch !== WHITE) || r.all.length > 12 || !r.border.length) continue;
    const a = armies[aidOf.get(find(r.border[0]))];
    a.regions.push(r);
    a.eyes += eyeValue(r, r.touch);
  }
  for (const a of armies) {
    const s = a.color === BLACK ? 1 : -1, inRegion = new Set(a.regions.flatMap(r => r.all)), near = new Set();
    for (const p of a.stones) for (const q of POINTS) if (c[q] === EMPTY && !inRegion.has(q) && Math.abs(px(p) - px(q)) + Math.abs(py(p) - py(q)) <= 2) near.add(q);
    let terr = 0, space = 0;
    for (const q of near) { if (inf[q] * s >= 3) terr++; if (inf[q] * s >= -1) space++; }
    a.eyes = Math.min(3, a.eyes); a.pot = Math.min(1.5, terr / 6); a.space = space;
    const allDead = a.chains.every(g => g.tac.status === "dead"), unsettled = a.chains.some(g => g.tac.status !== "safe");
    if (a.stones.every(q => benson[a.color].has(q))) a.code = 6;
    else if (allDead) a.code = 1;
    else if (a.eyes >= 2 && !unsettled) a.code = 5;
    else if (a.eyes + a.pot >= 2) a.code = 4;
    else if (a.eyes + a.pot >= 1 || a.space >= 8 || a.libs.size >= 5) a.code = 3;
    else if (unsettled || a.eyes + a.pot >= 0.5 || a.space >= 4) a.code = 2;
    else a.code = 1;
  }
  return { chains, cid, armies, aid, inf, regions };
}
function suggest(b) {
  const A = analyze(b), col = b.turn, opp = 3 - col, map = new Map(), pen = new Map(), scratch = new Board();
  const add = (p, reason, value, weight) => {
    if (!p || p < 0 || b.c[p] !== EMPTY || !wouldBeLegal(b, p, col)) return;
    const o = map.get(p);
    if (!o || value > o.value) map.set(p, { reason, value, weight });
  };
  for (const g of A.chains) {
    const t = g.tac, big = Math.min(0.12, g.stones.length * 0.03);
    if (t.status === "safe") continue;
    if (g.color === opp && t.attack) add(t.attack, g.libs.length === 1 ? "capture" : "ladder", (t.status === "dead" ? 0.68 : 0.84) + big, 40);
    if (g.color === col && t.status === "unsettled" && t.defend) add(t.defend, "save", 0.84 + big, 40);
    if (g.color === col && t.status === "dead") for (const l of g.libs) pen.set(l, "lost");
  }
  for (const p of POINTS) {
    if (b.c[p] !== EMPTY) continue;
    const mine = new Set(), theirs = new Set();
    for (const d of DIRS) { const v = b.c[p + d]; if (v === col) mine.add(A.aid[p + d]); else if (v === opp) theirs.add(A.aid[p + d]); }
    if (mine.size >= 2 && [...mine].some(i => A.armies[i].code <= 3)) add(p, "connect", 0.62, 10);
    if (theirs.size >= 2 && [...theirs].some(i => A.armies[i].code <= 4) && !isSelfAtari(b, p, col, scratch)) add(p, "cut", 0.6, 10);
  }
  for (const a of A.armies) {
    if (a.code < 2 || a.code > 4) continue;
    for (const r of a.regions) {
      if (r.pts.length < 3 || r.pts.length > 6) continue;
      const inR = new Set(r.all);
      let vital = 0, best = -1;
      for (const q of r.pts) { const k = DIRS.filter(d => inR.has(q + d)).length; if (k > best) { best = k; vital = q; } }
      add(vital, a.color === col ? "eye" : "kill", 0.7, 15);
    }
    if (a.color === col && a.code <= 3 && a.libs.size <= 3) for (const l of a.libs) if (DIRS.filter(d => b.c[l + d] === EMPTY).length >= 3) add(l, "run", 0.58, 8);
  }
  if (b.moves <= 1) add(pt(4, 4), "center", 0.7, 20);
  if (b.moves <= 3) for (const [x, y] of [[2, 4], [6, 4], [4, 2], [4, 6], [2, 2], [6, 6], [2, 6], [6, 2]]) add(pt(x, y), "approach", 0.58, 8);
  for (const p of map.keys()) pen.delete(p);
  return { map, pen, analysis: A };
}
function groupStatus(board, p, ownership) {
  const A = analyze(board), a = A.armies[A.aid[p]], g = A.chains[A.cid[p]], sign = g.color === BLACK ? 1 : -1;
  const own = ownership ? a.stones.reduce((x, s) => x + ownership[s], 0) / a.stones.length * sign : null;
  return { group: g, code: a.code, own, tactical: g.tac.status, army: { stones: a.stones.length, chains: a.chains.length, libs: a.libs.size, eyes: a.eyes, potential: a.pot, space: a.space } };
}
function toCoord(p) {
  if (p === PASS) return "passe";
  return "ABCDEFGHJ"[px(p)] + (N - py(p));
}
function toSgf(p) {
  if (p === PASS) return "";
  return String.fromCharCode(97 + px(p)) + String.fromCharCode(97 + py(p));
}
function fromSgf(s) {
  if (!s || s === "tt") return PASS;
  return pt(s.charCodeAt(0) - 97, s.charCodeAt(1) - 97);
}
export { sekiStones, tactical, analyze, suggest, REASONS, N, W, SIZE, PASS, EMPTY, BLACK, WHITE, EDGE, DIRS, POINTS, pt, px, py, Board, play, groupOf, countLibs, wouldBeLegal, isEyeish, search, genmove, rankName, levelPlayouts, deadStones, territoryScore, bensonAlive, groupStatus, toCoord, toSgf, fromSgf, makeRng, placeHandicap, levelSetup, LEVEL_FLOOR, LEVEL_START, LEVEL_CEIL };
