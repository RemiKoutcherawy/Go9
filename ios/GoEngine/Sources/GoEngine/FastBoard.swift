typealias Bits = UInt128
struct Tables: @unchecked Sendable {
    let bit: UnsafeMutablePointer<Bits>
    let nbr: UnsafeMutablePointer<Bits>
    let diag: UnsafeMutablePointer<Bits>
    let rim: UnsafeMutablePointer<Int>
    let all: Bits
    static let shared = Tables()
    init() {
        bit = .allocate(capacity: 128)
        nbr = .allocate(capacity: 128)
        diag = .allocate(capacity: 128)
        rim = .allocate(capacity: 128)
        nbr.initialize(repeating: 0, count: 128)
        diag.initialize(repeating: 0, count: 128)
        rim.initialize(repeating: 0, count: 128)
        for i in 0..<128 { (bit + i).initialize(to: Bits(1) << Bits(i)) }
        var a: Bits = 0
        for p in boardPoints { a |= bit[p] }
        all = a
        for p in boardPoints {
            for d in orthogonalSteps { nbr[p] |= bit[p + d] & a }
            for d in diagonalSteps {
                if bit[p + d] & a == 0 { rim[p] = 1 }
                diag[p] |= bit[p + d] & a
            }
        }
    }
}
@inline(__always) func dilate(_ x: Bits) -> Bits { (x &<< 1) | (x &>> 1) | (x &<< 11) | (x &>> 11) }
@inline(__always) func single(_ x: Bits) -> Bool { x & (x &- 1) == 0 }
@inline(__always) func low(_ x: Bits) -> Int { x.trailingZeroBitCount }
struct FastBoard {
    let t = Tables.shared
    let head: UnsafeMutablePointer<UInt8> = .allocate(capacity: 128)
    let stones: UnsafeMutablePointer<Bits> = .allocate(capacity: 128)
    let libs: UnsafeMutablePointer<Bits> = .allocate(capacity: 128)
    var black: Bits = 0
    var white: Bits = 0
    var empty: Bits = 0
    var atari: Bits = 0
    var ko = 0
    var turn: UInt8 = blackStone
    var last = 0
    var passes = 0
    var moves = 0
    init() {
        head.initialize(repeating: 0, count: 128)
        stones.initialize(repeating: 0, count: 128)
        libs.initialize(repeating: 0, count: 128)
    }
    init(_ b: Board) {
        self.init()
        for p in boardPoints {
            if b.c[p] == blackStone { black |= t.bit[p] } else if b.c[p] == whiteStone { white |= t.bit[p] }
        }
        empty = t.all & ~(black | white)
        for own in [black, white] {
            var rest = own
            while rest != 0 {
                let h = low(rest)
                var g = t.bit[h]
                while true {
                    let n = (g | dilate(g)) & own
                    if n == g { break }
                    g = n
                }
                rest &= ~g
                stones[h] = g
                libs[h] = dilate(g) & empty
                if single(libs[h]) { atari |= g }
                var m = g
                while m != 0 { head[low(m)] = UInt8(h); m &= m &- 1 }
            }
        }
        ko = b.ko
        turn = b.turn
        last = b.last
        passes = b.passes
        moves = b.moves
    }
    func free() {
        head.deallocate()
        stones.deallocate()
        libs.deallocate()
    }
    @inline(__always) mutating func copyFrom(_ o: FastBoard) {
        head.update(from: o.head, count: 128)
        stones.update(from: o.stones, count: 112)
        libs.update(from: o.libs, count: 112)
        black = o.black
        white = o.white
        empty = o.empty
        atari = o.atari
        ko = o.ko
        turn = o.turn
        last = o.last
        passes = o.passes
        moves = o.moves
    }
    func toBoard() -> Board {
        var b = Board()
        for p in boardPoints {
            if black & t.bit[p] != 0 { b.c[p] = blackStone } else if white & t.bit[p] != 0 { b.c[p] = whiteStone }
        }
        b.ko = ko
        b.turn = turn
        b.last = last
        b.passes = passes
        b.moves = moves
        return b
    }
    @inline(__always) var mine: Bits { turn == blackStone ? black : white }
    @inline(__always) var theirs: Bits { turn == blackStone ? white : black }
    @inline(__always) func libsAt(_ q: Int) -> Bits { libs[Int(head[q])] }
    mutating func pass() {
        ko = 0
        passes &+= 1
        turn = 3 - turn
        last = passMove
        moves &+= 1
    }
    mutating func playLegal(_ p: Int) {
        let bp = t.bit[p]
        let np = t.nbr[p]
        var me = mine
        var op = theirs
        var captured = 0
        var capPt = 0
        empty &= ~bp
        var m = np & op
        while m != 0 {
            let q = low(m)
            m &= m &- 1
            let h = Int(head[q])
            let l = libs[h] & ~bp
            libs[h] = l
            if l != 0 {
                if single(l) { atari |= stones[h] }
                continue
            }
            let dead = stones[h]
            atari &= ~dead
            op &= ~dead
            m &= ~dead
            empty |= dead
            captured &+= dead.nonzeroBitCount
            capPt = q
            var s = dead
            while s != 0 {
                let x = low(s)
                s &= s &- 1
                var r = t.nbr[x] & me
                while r != 0 {
                    let k = Int(head[low(r)])
                    libs[k] |= t.bit[x]
                    if !single(libs[k]) { atari &= ~stones[k] }
                    r &= r &- 1
                }
            }
        }
        var group = bp
        var free = np & empty
        var keep = p
        var o = np & me
        while o != 0 {
            let h = Int(head[low(o)])
            let g = stones[h]
            o &= ~g
            free |= libs[h]
            if keep == p {
                keep = h
            } else {
                var s = g
                while s != 0 { head[low(s)] = UInt8(truncatingIfNeeded: keep); s &= s &- 1 }
            }
            group |= g
        }
        free &= ~bp
        head[p] = UInt8(truncatingIfNeeded: keep)
        stones[keep] = group
        libs[keep] = free
        if single(free) { atari |= group } else { atari &= ~group }
        me |= bp
        ko = captured == 1 && group == bp && single(free) ? capPt : 0
        if turn == blackStone { black = me; white = op } else { white = me; black = op }
        turn = 3 - turn
        last = p
        passes = 0
        moves &+= 1
    }
    @inline(__always) func legal(_ p: Int) -> Bool {
        if p == ko || t.bit[p] & empty == 0 { return false }
        let np = t.nbr[p]
        if np & empty != 0 { return true }
        return (np & mine & ~atari) | (np & theirs & atari) != 0
    }
    @inline(__always) func eyeish(_ p: Int) -> Bool {
        if t.nbr[p] & ~mine != 0 { return false }
        return (t.diag[p] & theirs).nonzeroBitCount + t.rim[p] < 2
    }
    @inline(__always) func selfAtari(_ p: Int) -> Bool {
        let np = t.nbr[p]
        var l = np & empty
        if !single(l) { return false }
        var m = np & mine
        if m == 0 { return false }
        let bp = t.bit[p]
        var g = bp
        while m != 0 {
            let h = Int(head[low(m)])
            l |= libs[h]
            g |= stones[h]
            m &= m &- 1
        }
        l &= ~bp
        if !single(l) { return false }
        m = np & theirs
        if m != 0 {
            let around = dilate(g)
            while m != 0 {
                let h = Int(head[low(m)])
                if single(libs[h]) { l |= stones[h] & around }
                m &= m &- 1
            }
        }
        return single(l)
    }
    @inline(__always) func tacticalScan(_ visit: (Int) -> Bool) {
        if last <= passMove { return }
        if (t.nbr[last] | t.bit[last]) & atari == 0 { return }
        let me = mine
        let op = theirs
        for i in -1..<4 {
            let q = i < 0 ? last : last &+ step(i)
            if t.bit[q] & op != 0 {
                let l = libsAt(q)
                if single(l) && visit(low(l)) { return }
            }
        }
        for i in 0..<4 {
            let q = last &+ step(i)
            if t.bit[q] & me == 0 { continue }
            let l = libsAt(q)
            if !single(l) { continue }
            let g = stones[Int(head[q])]
            let targets = dilate(g) & op & atari
            if targets != 0 && rescue(q, g, targets, visit) { return }
            let esc = low(l)
            if (t.nbr[esc] & empty).nonzeroBitCount >= 2 && visit(esc) { return }
        }
    }
    @inline(never) func rescue(_ q: Int, _ g: Bits, _ targets: Bits, _ visit: (Int) -> Bool) -> Bool {
        withUnsafeTemporaryAllocation(of: Int.self, capacity: 128) { st in
            var sp = 1
            st[0] = q
            var todo = g & ~t.bit[q]
            while sp > 0 {
                sp -= 1
                let s = st[sp]
                for j in 0..<4 {
                    let r = s + step(j)
                    if t.bit[r] & targets != 0 && visit(low(libsAt(r))) { return true }
                }
                for j in 0..<4 {
                    let r = s + step(j)
                    if t.bit[r] & todo != 0 {
                        todo &= ~t.bit[r]
                        st[sp] = r
                        sp += 1
                    }
                }
            }
            return false
        }
    }
    @inline(__always) func playoutMove(_ rng: inout Rng) -> Int {
        var found = 0
        tacticalScan { p in
            if legal(p) && !selfAtari(p) { found = p; return true }
            return false
        }
        if found != 0 { return found }
        let start = Int(rng.next() * 81.0)
        let below = t.bit[(start / 9 + 1) * 11 + start % 9 + 1] &- 1
        let cand = empty & ~t.bit[ko] & (dilate(empty) | dilate(mine & ~atari) | dilate(theirs & atari))
        let open = dilate(empty | theirs)
        var part = cand & ~below
        for _ in 0..<2 {
            while part != 0 {
                let p = low(part)
                part &= part &- 1
                if t.bit[p] & open == 0 && eyeish(p) { continue }
                if selfAtari(p) && rng.next() < 0.9 { continue }
                return p
            }
            part = cand & below
        }
        return passMove
    }
}
@inline(__always) func step(_ i: Int) -> Int {
    switch i {
    case 0: return 1
    case 1: return -1
    case 2: return 11
    default: return -11
    }
}
