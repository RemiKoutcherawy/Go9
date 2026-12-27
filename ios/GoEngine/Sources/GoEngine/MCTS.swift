import Foundation
import Synchronization
public struct Node {
    var move: Int
    var color: UInt8
    var children: [Int]?
    var n = 0
    var w = 0
    var kn: SuggestResult?
}
public final class CancelToken: Sendable {
    private let flag = Atomic<Bool>(false)
    public init() {}
    public var isCancelled: Bool { flag.load(ordering: .relaxed) }
    public func cancel() { flag.store(true, ordering: .relaxed) }
}
public struct SearchOptions {
    public var komi: Double
    public var playouts: Int
    public var timeMs: Double
    public var seed: UInt32
    public var history: Set<Int32>?
    public var knowledge: Bool
    public var cancel: CancelToken?
    public init(komi: Double = 0, playouts: Int = 5000, timeMs: Double = 5000,
                seed: UInt32 = 12345, history: Set<Int32>? = nil, knowledge: Bool = true,
                cancel: CancelToken? = nil) {
        self.komi = komi
        self.playouts = playouts
        self.timeMs = timeMs
        self.seed = seed
        self.history = history
        self.knowledge = knowledge
        self.cancel = cancel
    }
}
public struct SearchResult {
    public let nodes: [Node]
    public let rootIndex: Int
    public let ownership: [Float]
    public let playouts: Int
    public let ms: Double
}
struct FastNode {
    var pw: Double
    var n: Int32 = 0
    var w: Int32 = 0
    var rn: Int32 = 0
    var rw: Int32 = 0
    var first: Int32 = -1
    var pn: Int16
    var count: UInt8 = 0
    var move: UInt8
    var color: UInt8
}
struct Arena {
    var ptr: UnsafeMutablePointer<FastNode>
    var count = 0
    var capacity: Int
    init(_ n: Int) { capacity = n; ptr = .allocate(capacity: n) }
    mutating func reserve(_ extra: Int) {
        if count + extra <= capacity { return }
        let bigger = UnsafeMutablePointer<FastNode>.allocate(capacity: capacity * 2)
        bigger.moveInitialize(from: ptr, count: count)
        ptr.deallocate()
        ptr = bigger
        capacity *= 2
    }
    mutating func add(_ n: FastNode) { (ptr + count).initialize(to: n); count += 1 }
    @inline(__always) func select(_ i: Int) -> Int {
        let logn = log(Double(ptr[i].n + 1))
        let first = Int(ptr[i].first)
        var best = -1
        var bv = -1.0
        var lastN: Int32 = -1
        var explore = 0.0
        for k in first..<(first + Int(ptr[i].count)) {
            let ch = ptr + k
            let n = Double(ch.pointee.n &+ Int32(ch.pointee.pn))
            let rn = Double(ch.pointee.rn)
            let val = (Double(ch.pointee.w) + ch.pointee.pw) / n
            if ch.pointee.n != lastN {
                lastN = ch.pointee.n
                explore = 0.15 * (logn / Double(lastN &+ 1)).squareRoot()
            }
            var v = val
            if ch.pointee.rn > 0 {
                let beta = rn / (rn + n + rn * n / 3000.0 + 1e-9)
                v = (1 - beta) * val + beta * (Double(ch.pointee.rw) / rn)
            }
            v += explore
            if v > bv { bv = v; best = k }
        }
        return best
    }
}
func fastPrior(_ f: FastBoard, _ p: Int, _ tac: Bits, _ kn: SuggestResult?) -> (Double, Int) {
    if p == passMove { return f.moves > 30 ? (0.5, 10) : (0.1, 20) }
    if let kn {
        if let k = kn.map[p] { return (k.value, k.weight) }
        if kn.pen[p] != nil { return (0.08, 40) }
    }
    var v = 0.5
    var wgt = 10
    if tac & f.t.bit[p] != 0 { v = 0.9; wgt = 30 }
    if f.selfAtari(p) { v = 0.1; wgt = 30 }
    let x = px(p)
    let y = py(p)
    if (x == 0 || y == 0 || x == 8 || y == 8) && f.moves < 20 { v -= 0.15; wgt += 10 }
    if f.last > passMove && abs(px(f.last) - x) + abs(py(f.last) - y) <= 2 { v += 0.1; wgt += 5 }
    return (max(0.02, min(0.98, v)), wgt)
}
func fastExpand(_ a: inout Arena, _ i: Int, _ f: FastBoard, _ root: Board?, _ history: Set<Int32>?, _ kn: SuggestResult?) {
    a.reserve(82)
    var tac: Bits = 0
    f.tacticalScan { p in tac |= f.t.bit[p]; return false }
    let first = a.count
    var m = f.empty
    while m != 0 {
        let p = low(m)
        m &= m &- 1
        if !f.legal(p) || f.eyeish(p) { continue }
        if let history, var s = root, !play(&s, p) || history.contains(s.hash) { continue }
        let (v, w) = fastPrior(f, p, tac, kn)
        a.add(FastNode(pw: v * Double(w), pn: Int16(w), move: UInt8(p), color: f.turn))
    }
    let (v, w) = fastPrior(f, passMove, tac, kn)
    a.add(FastNode(pw: v * Double(w), pn: Int16(w), move: 0, color: f.turn))
    a.ptr[i].first = Int32(first)
    a.ptr[i].count = UInt8(a.count - first)
}
struct Tally {
    var planes = [Bits](repeating: 0, count: 32)
    @inline(__always) mutating func add(_ x: Bits) {
        var carry = x
        var i = 0
        while carry != 0 {
            let next = planes[i] & carry
            planes[i] ^= carry
            carry = next
            i &+= 1
        }
    }
    func at(_ p: Int) -> Int {
        var s = 0
        for i in 0..<32 where planes[i] >> Bits(p) & 1 != 0 { s += 1 << i }
        return s
    }
}
public func search(_ root0: Board, _ opts: SearchOptions) -> SearchResult {
    let t0 = now()
    let root = FastBoard(root0)
    var b = FastBoard()
    defer { root.free(); b.free() }
    let t = root.t
    var rng = Rng(opts.seed)
    var a = Arena(1 << 14)
    defer { a.ptr.deallocate() }
    a.add(FastNode(pw: 0, pn: 0, move: 0, color: 3 - root0.turn))
    let rootKn = opts.knowledge ? suggest(root0) : nil
    fastExpand(&a, 0, root, root0, opts.history, rootKn)
    let capDiff = root0.caps[1] - root0.caps[2]
    var path = [Int](repeating: 0, count: 512)
    var blackTally = Tally()
    var whiteTally = Tally()
    var done = 0
    while done < opts.playouts && (done % 64 != 0 || (now() - t0 < opts.timeMs && opts.cancel?.isCancelled != true)) {
        b.copyFrom(root)
        var amafB: Bits = 0
        var amafW: Bits = 0
        var depth = 1
        var i = 0
        path[0] = 0
        @inline(__always) func record(_ p: Int) {
            let bp = t.bit[p]
            if (amafB | amafW) & bp != 0 { return }
            if b.turn == blackStone { amafB |= bp } else { amafW |= bp }
        }
        @inline(__always) func descend() {
            i = a.select(i)
            let p = Int(a.ptr[i].move)
            if p == passMove { b.pass() } else { record(p); b.playLegal(p) }
            if depth == path.count { path.append(contentsOf: repeatElement(0, count: depth)) }
            path[depth] = i
            depth &+= 1
        }
        while a.ptr[i].first >= 0 {
            descend()
            if b.passes >= 2 { break }
        }
        if b.passes < 2 && a.ptr[i].n >= 2 && a.ptr[i].first < 0 {
            let kn = rootKn != nil && depth == 2 ? suggest(b.toBoard()) : nil
            fastExpand(&a, i, b, nil, nil, kn)
            descend()
        }
        var limit = 200
        while b.passes < 2 && limit > 0 {
            limit &-= 1
            let p = b.playoutMove(&rng)
            if p == passMove { b.pass() } else { record(p); b.playLegal(p) }
        }
        let db = dilate(b.black)
        let dw = dilate(b.white)
        let ob = b.black | (b.empty & db & ~dw)
        let ow = b.white | (b.empty & dw & ~db)
        blackTally.add(ob)
        whiteTally.add(ow)
        let score = capDiff + (ob & ~root.black).nonzeroBitCount - (ow & ~root.white).nonzeroBitCount
            - (root.black & ~ob).nonzeroBitCount + (root.white & ~ow).nonzeroBitCount
        let winner: UInt8 = Double(score) - opts.komi > 0 ? blackStone : whiteStone
        for d in 0..<depth {
            let nd = a.ptr + path[d]
            nd.pointee.n &+= 1
            if nd.pointee.color == winner { nd.pointee.w &+= 1 }
            let first = Int(nd.pointee.first)
            if first < 0 { continue }
            let col = 3 - nd.pointee.color
            let hits = col == blackStone ? amafB : amafW
            let won: Int32 = col == winner ? 1 : 0
            for k in first..<(first + Int(nd.pointee.count)) {
                let ch = a.ptr + k
                let hit: Int32 = hits & t.bit[Int(ch.pointee.move)] != 0 ? 1 : 0
                ch.pointee.rn &+= hit
                ch.pointee.rw &+= hit & won
            }
        }
        done += 1
    }
    var ownership = [Float](repeating: 0, count: cellCount)
    for p in boardPoints {
        ownership[p] = Float(Double(blackTally.at(p) - whiteTally.at(p)) / Double(max(1, done)))
    }
    let first = Int(a.ptr[0].first)
    var nodes: [Node] = []
    let kids = Int(a.ptr[0].count)
    for k in [0] + Array(first..<(first + kids)) {
        let f = a.ptr[k]
        nodes.append(Node(move: Int(f.move), color: f.color, children: k == 0 ? Array(1...kids) : nil,
            n: Int(f.n), w: Int(f.w), kn: k == 0 ? rootKn : nil))
    }
    return SearchResult(nodes: nodes, rootIndex: 0, ownership: ownership, playouts: done, ms: now() - t0)
}
public func estimateOwnership(_ board: Board, _ opts: SearchOptions) -> [Float] {
    var b = board
    b.passes = 0
    return search(b, opts).ownership
}
