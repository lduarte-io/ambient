import Foundation

// The pond in the hollow. A level water plane mirrors the sky about eye level, so the pond shows the
// sky above it upside down — its bands, clouds, the sun or the moon, the stars, the rainbow — a shade
// deeper, deepening further toward her feet (where one looks down into the water rather than across it),
// with the lone tree's reflection hanging in it. The wind ruffles it in little `~` marks; rain, a rising
// fish, a swallow or a click ring it; petals and leaves float on it and sink. In winter it freezes from
// its edges, snow settles on the ice, and a click cracks it. Reeds stand at its ends.
//
// A hand may click as often as it likes (VX-1035): every click cracks the ice or throws a stone. When
// the ice holds as many cracks as it can show, the oldest refreeze — they thin to a pale seam and are
// gone in a few seconds — and when the water holds as many rings as it can, the most spent fade out
// quickly. Until then nothing is different: a crack stays until the thaw, as it always did.

final class ValleyPond {
    struct Ring {
        var c: Vec2; var age: Double; var life: Double; var maxR: Double; var strength: Double
        /// Seconds of fading left once it makes room for a newer ring; infinity while it runs its course.
        var fading = Double.infinity
    }
    struct Ruffle { var p: Vec2; var age: Double; var life: Double; var large: Bool }
    struct Floater { var p: Vec2; var ink: UInt8; var age: Double; var life: Double }
    struct Reed { var x: Int; var base: Int; var height: Double; var head: Bool; var lean: Double; var phase: Double }
    /// One straight piece of a crack in the ice.
    struct Crack {
        var a: Vec2
        var b: Vec2
        /// Seconds of its refreezing left; infinity while it stands (until the thaw, as ever).
        var healing = Double.infinity
        var standing: Bool { healing.isInfinite }
    }

    /// The most crack pieces that stand at once (about seven clicks' worth): past it, the oldest refreeze.
    static let standingCracks = 240
    /// …and the most there are with those still refreezing: past it the furthest healed go at once.
    static let maxCracks = 480
    /// How long a crack takes to refreeze once a newer one needs its room.
    static let refreeze = 3.0
    /// The rings the weather and the fish may raise (as ever); a click's stones make room beyond them.
    static let weatherRings = 90
    static let maxRings = 140
    /// How long a ring takes to fade out once a stone needs its room.
    static let ringFade = 0.5
    static let maxDroplets = 60

    let geo: ValleyGeometry
    let land: ValleyLand
    var rng: SplitMix64
    var rings: [Ring] = []
    var ruffles: [Ruffle] = []
    var floaters: [Floater] = []
    var cracks: [Crack] = []
    /// Droplets thrown up by a stone: (position, velocity, age).
    var droplets: [(p: Vec2, v: Vec2, age: Double)] = []
    var reeds: [Reed] = []
    /// The row the tree's reflection hangs from.
    let treeMirror: Double
    let farShore: Int
    var nextFish: Double

    init(geo: ValleyGeometry, land: ValleyLand, seed: UInt64) {
        self.geo = geo
        self.land = land
        rng = SplitMix64(seed: seed)
        rings.reserveCapacity(Self.maxRings + 4)
        ruffles.reserveCapacity(40)
        floaters.reserveCapacity(80)
        cracks.reserveCapacity(Self.maxCracks + 100)
        droplets.reserveCapacity(64)
        farShore = geo.pondTop.filter { $0 >= 0 }.min() ?? geo.height
        let base = geo.treeBase.y
        treeMirror = base + (Double(farShore) - base) * 0.32
        nextFish = rng.range(20, 60)
        // Reeds: a stand at each end of the pond and a few along the far bank.
        let left = geo.pondTop.firstIndex { $0 >= 0 } ?? 0
        let right = geo.pondTop.lastIndex { $0 >= 0 } ?? geo.width - 1
        let u = geo.unit
        func stand(_ cx: Int, _ count: Int, _ tall: Double) {
            for _ in 0..<count {
                let x = clamp(cx + rng.int(-Int(9 * u), Int(9 * u)), 0, geo.width - 1)
                guard geo.pondTop[x] >= 0 || abs(x - cx) < Int(12 * u) else { continue }
                let top = geo.pondTop[x] >= 0 ? geo.pondTop[x] : geo.pondTop[cx]
                let bottom = geo.pondBottom[x] >= 0 ? geo.pondBottom[x] : geo.pondBottom[cx]
                let by = rng.chance(0.6) ? top + rng.int(0, 2) : bottom - rng.int(0, Int(4 * u))
                reeds.append(Reed(x: x, base: by, height: rng.range(5, 13) * u * tall, head: rng.chance(0.35),
                                  lean: rng.range(-0.25, 0.25), phase: rng.range(0, 6.28)))
            }
        }
        stand(left + Int(8 * u), Int(11 * max(0.6, u)), 1.0)
        stand(right - Int(10 * u), Int(13 * max(0.6, u)), 1.15)
        for _ in 0..<3 { stand(rng.int(left + Int(40 * u), max(left + Int(41 * u), right - Int(40 * u))), 3, 0.6) }
    }

    // MARK: Things on the water

    func ring(at p: Vec2, size: Double, strength: Double, life: Double) {
        guard rings.count < Self.weatherRings else { return }
        rings.append(Ring(c: p, age: 0, life: life, maxR: size, strength: strength))
    }

    /// A stone dropped in: rings spreading out (a splash's worth, three of them).
    func drop(at p: Vec2) {
        let u = geo.unit
        makeRoomForRings(3)
        rings.append(Ring(c: p, age: 0, life: 3.4, maxR: 46 * u, strength: 1))
        rings.append(Ring(c: p, age: 0, life: 3.0, maxR: 32 * u, strength: 0.8))
        rings.append(Ring(c: p, age: 0, life: 2.4, maxR: 18 * u, strength: 0.6))
        // A crown of droplets thrown up, falling back; the oldest specks (nearly down) give way.
        if droplets.count > Self.maxDroplets - 10 { droplets.removeFirst(droplets.count - (Self.maxDroplets - 10)) }
        for k in 0..<10 {
            let a = Double(k) / 10 * 2 * .pi + rng.range(-0.2, 0.2)
            droplets.append((p, Vec2(cos(a) * rng.range(8, 16) * u, -rng.range(22, 38) * u), 0))
        }
    }

    /// Room for `n` more rings: past what the weather may raise, the most spent of the running rings
    /// begin to fade out (over `ringFade`); past the hard cap the faintest of the fading go at once.
    private func makeRoomForRings(_ n: Int) {
        var running = rings.reduce(0) { $0 + ($1.fading.isInfinite ? 1 : 0) }
        while running + n > Self.weatherRings {
            var pick = -1, spent = -1.0
            for i in rings.indices where rings[i].fading.isInfinite && rings[i].age / rings[i].life > spent {
                pick = i; spent = rings[i].age / rings[i].life
            }
            guard pick >= 0 else { break }
            rings[pick].fading = Self.ringFade
            running -= 1
        }
        while rings.count + n > Self.maxRings {
            guard let i = rings.indices.filter({ rings[$0].fading.isFinite }).min(by: { rings[$0].fading < rings[$1].fading })
            else { break }
            rings.remove(at: i)
        }
    }

    /// The ice cracks from a point: jagged rays, each branching once or twice.
    func crack(at p: Vec2) {
        let u = geo.unit
        let rays = rng.int(5, 8)
        let start = rng.range(0, 2 * .pi)
        for k in 0..<rays {
            var a = start + Double(k) / Double(rays) * 2 * .pi + rng.range(-0.3, 0.3)
            var q = p
            for s in 0..<rng.int(3, 6) {
                let len = rng.range(4, 10) * u * (1 - Double(s) * 0.1)
                // Squashed vertically: the ice is a plane seen at a slant.
                let next = q + Vec2(cos(a) * len, sin(a) * len * 0.32)
                cracks.append(Crack(a: q, b: next))
                if rng.chance(0.3) {
                    let b = a + (rng.chance(0.5) ? 0.8 : -0.8)
                    let tip = next + Vec2(cos(b) * len * 0.6, sin(b) * len * 0.2)
                    cracks.append(Crack(a: next, b: tip))
                }
                q = next
                a += rng.range(-0.4, 0.4)
            }
        }
        // Past what the ice can show, the oldest standing pieces begin to refreeze. Pieces are kept in
        // the order they cracked and are set refreezing oldest first, so the refreezing ones are always
        // the front of the list, the furthest healed first.
        var standing = cracks.reduce(0) { $0 + ($1.standing ? 1 : 0) }
        var i = 0
        while standing > Self.standingCracks, i < cracks.count {
            if cracks[i].standing { cracks[i].healing = Self.refreeze; standing -= 1 }
            i += 1
        }
        if cracks.count > Self.maxCracks { cracks.removeFirst(cracks.count - Self.maxCracks) }
    }

    func update(dt: Double, time: Double, wind: Double, gust: Double, ice: Double, summerEvening: Bool) {
        let u = geo.unit
        for i in rings.indices {
            rings[i].age += dt
            if rings[i].fading.isFinite { rings[i].fading -= dt }
        }
        rings.removeAll { $0.age >= $0.life || $0.fading <= 0 }
        for i in droplets.indices {
            droplets[i].age += dt
            droplets[i].v.y += 90 * u * dt
            droplets[i].p += droplets[i].v * dt
        }
        droplets.removeAll { $0.age > 0.8 }
        // The wind ruffles the open water.
        for i in ruffles.indices {
            ruffles[i].age += dt
            ruffles[i].p.x += wind * 0.35 * u * dt
        }
        ruffles.removeAll { $0.age >= $0.life || !geo.inPond(Int($0.p.x), Int($0.p.y)) }
        let want = Int((4 + 26 * gust) * (1 - ice))
        if ruffles.count < want, rng.chance(dt * 6) {
            let x = rng.range(geo.pondCenter.x - geo.pondRadius.x, geo.pondCenter.x + geo.pondRadius.x)
            let xi = clamp(Int(x), 0, geo.width - 1)
            if geo.pondTop[xi] >= 0 {
                let y = Double(rng.int(geo.pondTop[xi] + 2, max(geo.pondTop[xi] + 2, geo.pondBottom[xi] - 1)))
                let depth = (y - Double(farShore)) / max(1, geo.pondRadius.y * 2)
                ruffles.append(Ruffle(p: Vec2(x, y), age: 0, life: rng.range(3, 8), large: depth > 0.45 && u > 0.7))
            }
        }
        for i in floaters.indices {
            floaters[i].age += dt
            floaters[i].p.x += (wind * 0.25 + sin(time * 0.3 + Double(i)) * 1.5) * u * dt
        }
        floaters.removeAll { $0.age >= $0.life || !geo.inPond(Int($0.p.x), Int($0.p.y)) }
        if ice > 0.3 { floaters.removeAll(keepingCapacity: true) }
        if ice < 0.25 { cracks.removeAll(keepingCapacity: true) }
        if let first = cracks.first, !first.standing {
            for i in cracks.indices where !cracks[i].standing { cracks[i].healing -= dt }
            cracks.removeAll { $0.healing <= 0 }
        }
        // Now and then a fish rises (most on summer evenings).
        nextFish -= dt * (summerEvening ? 3 : 1)
        if nextFish <= 0 {
            nextFish = rng.range(30, 90)
            if ice < 0.1, let p = randomPoint() { ring(at: p, size: 12 * u, strength: 0.7, life: 2.6) }
        }
    }

    func float(_ p: Vec2, ink: UInt8) {
        guard floaters.count < 70 else { return }
        floaters.append(Floater(p: p, ink: ink, age: 0, life: rng.range(40, 90)))
        ring(at: p, size: 4 * geo.unit, strength: 0.4, life: 1.0)
    }

    func randomPoint() -> Vec2? {
        for _ in 0..<8 {
            let x = rng.range(geo.pondCenter.x - geo.pondRadius.x * 0.85, geo.pondCenter.x + geo.pondRadius.x * 0.85)
            let xi = clamp(Int(x), 0, geo.width - 1)
            guard geo.pondTop[xi] >= 0, geo.pondBottom[xi] - geo.pondTop[xi] > 4 else { continue }
            return Vec2(x, Double(rng.int(geo.pondTop[xi] + 2, geo.pondBottom[xi] - 2)))
        }
        return nil
    }

    /// Is this pixel open water (not ice) at this much freeze?
    @inline(__always) func open(_ i: Int, iceLevel: UInt8) -> Bool { land.iceAt[i] >= iceLevel }

    // MARK: Drawing

    /// The water (or ice) into the frame, after the sky, the land and the tree are painted. `night` 0…1.
    func draw(_ f: ValleyFrame, tree: ValleyTree, time: Double, gust: Double, ice: Double, snow: Double, night: Double) {
        let W = geo.width, eye = geo.eye
        let iceLevel = UInt8(clamp(Int(ice * 1.08 * 254), 0, 255))
        // Snow drifts onto the ice from the banks; the middle stays clear ice.
        let snowLevel = UInt8(clamp(Int(snow * 0.7 * 254), 0, 255))
        let wob = 0.35 + 1.1 * gust
        let span = max(1.0, Double(geo.pondBottom.max() ?? 0) - Double(farShore))
        let mirror2 = Int((2 * treeMirror).rounded())
        for x in 0..<W {
            let top = geo.pondTop[x]
            guard top >= 0 else { continue }
            for y in top...geo.pondBottom[x] {
                let i = y * W + x
                if land.iceAt[i] < iceLevel {
                    // Ice: pale, streaked, snow on it once the cover is deep.
                    // Ice: smooth, with long faint streaks where it froze in sheets.
                    var ink = valleyHash((x + y * 3) / 9, y, 9) < 0.09 ? VInk.iceShade : VInk.ice
                    if land.snowAt[i] < snowLevel { ink = land.snowInk[i] }
                    f.ink[i] = ink
                    continue
                }
                let w = Int((sin(Double(y) * 0.9 + time * 2.4 + Double(x) * 0.045) * wob).rounded())
                var ink: UInt8
                let tr = tree.ink(at: x + w, mirror2 - y)
                if tr != 0 {
                    ink = VInk.reflected[Int(tr)]
                } else {
                    let sy = 2 * eye - y
                    let sx = clamp(x + w, 0, W - 1)
                    if sy >= 0, sy < geo.height {
                        let si = sy * W + sx
                        ink = land.kind[si] == VLayer.sky && tree.ink(at: sx, sy) == 0 ? f.ink[si] : land.backdrop[si]
                    } else {
                        ink = VInk.sky0
                    }
                    ink = VInk.reflected[Int(ink)]
                }
                // The far bank's own reflection, then deeper water toward her feet.
                let fromTop = y - top
                if fromTop < 1 || (fromTop < 2 && valleyBayer(x, y) < 0.5) { ink = VInk.grass0 }
                let depth = Float(Double(y - farShore) / span)
                if valleyBayer(x, y) < depth * depth * 0.42 { ink = VInk.water }
                f.ink[i] = ink
            }
        }
        // The water's marks: ruffles, rings, floating things.
        let ruffleInk = night > 0.5 ? VInk.glint : VInk.water
        for r in ruffles {
            let a = sin(.pi * r.age / r.life)
            guard a > 0.25 else { continue }
            let g: VGlyph = a > 0.6 ? .tilde : .dash
            drawOnWater(f, g, large: r.large, Int(r.p.x), Int(r.p.y), ruffleInk, iceLevel: iceLevel)
        }
        for r in rings {
            let t = r.age / r.life
            let rad = 1 + r.maxR * pow(t, 0.7)
            var strength = r.strength * (1 - t)
            if r.fading.isFinite { strength *= max(0, r.fading / Self.ringFade) }
            guard strength > 0.05 else { continue }
            let ry = max(1, rad * 0.3)
            let steps = max(12, Int(rad * 4))
            for k in 0..<steps {
                let a = Double(k) / Double(steps) * 2 * .pi
                let x = Int(r.c.x + cos(a) * rad), y = Int(r.c.y + sin(a) * ry)
                guard geo.inPond(x, y), x >= 0, y >= 0, x < W, y < geo.height else { continue }
                let i = y * W + x
                guard open(i, iceLevel: iceLevel) else { continue }
                if Double(valleyBayer(x, y)) < strength * 1.6 {
                    f.ink[i] = sin(a) < 0 ? VInk.glint : VInk.water
                }
            }
        }
        for fl in floaters {
            let x = Int(fl.p.x), y = Int(fl.p.y)
            let sink = fl.age / fl.life
            guard Double(valleyBayer(x, y)) > sink * 0.9 else { continue }
            f.plot(x, y, fl.ink)
            f.plot(x + 1, y, VInk.reflected[Int(fl.ink)])
        }
        // Cracks show the dark water under the ice; a refreezing one thins to a pale seam, then nothing.
        for c in cracks {
            if c.standing { f.line(c.a, c.b, VInk.water) } else { drawHealing(f, c) }
        }
        for d in droplets { f.plot(Int(d.p.x), Int(d.p.y), d.age < 0.4 ? VInk.glint : VInk.snowShade) }
    }

    /// A crack refreezing: the dark line thins by the dither, its last stretch a pale seam of new ice.
    private func drawHealing(_ f: ValleyFrame, _ c: Crack) {
        let left = Float(clamp(c.healing / Self.refreeze, 0, 1))
        let ink = left > 0.45 ? VInk.water : VInk.iceShade
        let d = c.b - c.a
        let steps = max(1, Int(min(2048, max(abs(d.x), abs(d.y)) * 1.5)))
        for k in 0...steps {
            let p = c.a + d * (Double(k) / Double(steps))
            let x = ifloor(p.x), y = ifloor(p.y)
            if valleyBayer(x, y) < left * 1.25 { f.plot(x, y, ink) }
        }
    }

    private func drawOnWater(_ f: ValleyFrame, _ g: VGlyph, large: Bool, _ x: Int, _ y: Int, _ ink: UInt8, iceLevel: UInt8) {
        let s = g.shape(large: large)
        for k in 0..<s.dx.count {
            let px = x + Int(s.dx[k]), py = y + Int(s.dy[k])
            guard geo.inPond(px, py), px >= 0, py >= 0, px < geo.width, py < geo.height else { continue }
            let i = py * geo.width + px
            if open(i, iceLevel: iceLevel), py > geo.pondTop[px] + 1 { f.ink[i] = ink }
        }
    }

    /// The reeds, swaying, with their reflections; dry and bent in winter. `dry` 0…1.
    func drawReeds(_ f: ValleyFrame, time: Double, gust: Double, dry: Double, ice: Double) {
        let u = geo.unit
        let iceLevel = UInt8(clamp(Int(ice * 1.08 * 254), 0, 255))
        for r in reeds {
            let bend = r.lean + gust * 0.5 * sin(time * 1.7 + r.phase) + gust * 0.35 + dry * 0.25
            let stalk: UInt8 = dry > 0.5 ? VInk.barkLight : (r.head ? VInk.leaf0 : VInk.grass0)
            let n = Int(r.height)
            var tipX = r.x, tipY = r.base
            for k in 0..<n {
                let f01 = Double(k) / max(1, r.height)
                let x = r.x + Int((bend * f01 * f01 * r.height * 0.45).rounded())
                let y = r.base - k
                f.plot(x, y, stalk)
                tipX = x; tipY = y
                // Its reflection, upside down below the base, on open water.
                let ry = r.base + k + 1
                if geo.inPond(x, ry) {
                    let i = ry * geo.width + x
                    if open(i, iceLevel: iceLevel), valleyBayer(x, ry) < 0.75 { f.ink[i] = VInk.grass0 }
                }
            }
            if r.head && dry < 0.85 {
                for k in 0..<Int(max(2, 2.5 * u)) { f.plot(tipX, tipY + 1 + k, VInk.bark) }
            }
        }
    }
}
