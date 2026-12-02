import Foundation

// What grows on the water and along it: clusters of tethered lily pads of many sizes (they sway on their
// stems and the whole cluster drifts a little, but they keep their place), their lotus and water lilies
// that open and shut on a slow breath of their own and close for the night, duckweed in the lee of each
// cluster, and the reeds, irises and cattails that lean out from the bank.

struct TetheredPad {
    let anchor: Vec2
    /// The shared pad model (its rim, notch and veins); never stepped by the pond.
    let pad: Lilypad
    let sprite: ColorPadSprite
    let style: ColorPadSprite.Style
    let cluster: Int
    let phase: Double
    let flower: Flower?
    let tone: ColorPadSprite.Tone
    /// The bloom's own cycle: seconds, and where in it it starts (0 … 1).
    let period: Double
    let turn: Double
    var open = 0.0
    /// Seconds left of a dip (a frog landed on it, or left it).
    var dip = 0.0
    /// Where it is this moment.
    var position: Vec2
}

struct Speck {
    let offset: Vec2
    let cluster: Int
    let ink: UInt8
}

/// A clump of waterweed on the floor of the deep water, its strands streaming and swaying.
struct Weed {
    let base: Vec2
    let strands: Int
    let length: Double
    let phase: Double
    /// Which way its strands stream.
    let lean: Double
}

final class PondFlora {
    private(set) var pads: [TetheredPad] = []
    private(set) var clusters: [Vec2] = []
    private(set) var drift: [Vec2] = []
    private(set) var specks: [Speck] = []
    /// The pads big enough to sit on.
    private(set) var seats: [Int] = []
    /// Waterweed down in the deep middle, where the floor would otherwise be bare.
    private(set) var weeds: [Weed] = []

    init(bank: PondBank, bounds: Vec2, unit u: Double, seed: UInt64) {
        var rng = SplitMix64(seed: seed &+ 0xF10A)
        // Cluster centres: in the water a little off the bank, spread over the pond; the last ones may
        // stand further out.
        var tries = 0
        while clusters.count < 7, tries < 500 {
            tries += 1
            let p = Vec2(rng.range(0.05, 0.95) * bounds.x, rng.range(0.08, 0.95) * bounds.y)
            let s = bank.distance(p) / u
            guard s > 17, s < (clusters.count >= 4 ? 120 : 52) else { continue }
            if clusters.contains(where: { $0.distance(to: p) < 74 * u }) { continue }
            clusters.append(p)
        }
        drift = Array(repeating: .zero, count: clusters.count)
        for (ci, centre) in clusters.enumerated() {
            var here: [(Vec2, Double)] = []
            for j in 0..<rng.int(5, 8) {
                let pick = rng.unit()
                let r = (j == 0 ? rng.range(11, 14.5)
                    : (pick < 0.4 ? rng.range(3.4, 5.2) : (pick < 0.8 ? rng.range(6, 9) : rng.range(9.5, 12.5)))) * u
                var p = centre
                if !here.isEmpty {
                    let (q, qr) = here[rng.int(0, here.count - 1)]
                    p = q + Vec2.angle(rng.range(0, 2 * .pi)) * ((qr + r) * rng.range(0.72, 1.02))
                }
                guard bank.distance(p) > r + 3 * u, p.x > r, p.y > r, p.x < bounds.x - r, p.y < bounds.y - r else { continue }
                // No pad's heart under another.
                if here.contains(where: { $0.0.distance(to: p) < max($0.1, r) * 0.8 }) { continue }
                here.append((p, r))
                let model = Lilypad(position: p, radius: r, rng: &rng)
                let young = r < 5.3 * u && rng.chance(0.6)
                var flower: Flower?
                if r > 6.5 * u, rng.chance(0.55) {
                    flower = Flower(offset: Vec2.angle(rng.range(0, 2 * .pi)) * (r * rng.range(0.1, 0.3)),
                                    radius: max(3.4, r * rng.range(0.46, 0.6)), twist: rng.range(0, 1),
                                    petals: rng.int(7, 9))
                }
                let tone = rng.unit()
                pads.append(TetheredPad(anchor: p, pad: model, sprite: ColorPadSprite(pad: model),
                                        style: young ? .young : .tethered, cluster: ci, phase: rng.range(0, 6.28),
                                        flower: flower, tone: tone < 0.45 ? .pink : (tone < 0.75 ? .white : .yellow),
                                        period: rng.range(380, 640), turn: rng.unit(), position: p))
            }
            // Duckweed gathers in the lee of the cluster (down and to the right of its pads).
            for _ in 0..<rng.int(24, 38) where !here.isEmpty {
                let (q, qr) = here[rng.int(0, here.count - 1)]
                let p = q + Vec2.angle(rng.range(-0.3, 1.9)) * (qr + rng.range(1, 7) * u)
                guard bank.distance(p) > 2 * u else { continue }
                specks.append(Speck(offset: p - centre, cluster: ci, ink: rng.chance(0.5) ? Ink.padMid : Ink.padVein))
            }
        }
        // Big ones first, so the small sit on top.
        pads.sort { $0.pad.radius > $1.pad.radius }
        seats = pads.indices.filter { pads[$0].pad.radius > 7.5 * u && pads[$0].style == .tethered }
        for i in pads.indices { pads[i].open = Self.breath(pads[i], time: 0) }
        // Waterweed in the deep water, clear of the banks and the pads.
        var weedTries = 0
        let current = rng.range(0, 2 * .pi)
        while weeds.count < 9, weedTries < 400 {
            weedTries += 1
            let p = Vec2(rng.range(0.06, 0.94) * bounds.x, rng.range(0.1, 0.94) * bounds.y)
            guard bank.distance(p) > 30 * u else { continue }
            if clusters.contains(where: { $0.distance(to: p) < 26 * u }) { continue }
            if weeds.contains(where: { $0.base.distance(to: p) < 40 * u }) { continue }
            weeds.append(Weed(base: p, strands: rng.int(4, 7), length: rng.range(15, 26) * u, phase: rng.range(0, 6.28),
                              lean: current + rng.range(-0.5, 0.5)))
        }
    }

    /// The waterweed on the pond floor: each strand four links that sway on their own slow wave.
    func paintWeeds(onto frame: IndexCanvas, time t: Double, unit u: Double) {
        for wd in weeds {
            let across = Vec2.angle(wd.lean).perpendicular
            for j in 0..<wd.strands {
                let off = Double(j) - Double(wd.strands - 1) / 2
                var a = wd.lean + off * 0.28
                var p = wd.base + across * (off * 1.6 * u)
                let seg = wd.length * (0.65 + 0.35 * Noise.hash(j, Int(wd.phase * 100), 31)) / 4
                for k in 0..<4 {
                    a += 0.2 * sin(t * 0.55 + wd.phase + Double(j) * 0.9 + Double(k) * 0.7)
                    let q = p + Vec2.angle(a) * seg
                    frame.line(from: p, to: q, k < 2 ? Ink.padDark : Ink.padVein)
                    // A leaflet now and then.
                    if k > 0, (j + k) % 2 == 0 {
                        let side = Vec2.angle(a).perpendicular * (k % 2 == 0 ? 1.6 * u : -1.6 * u)
                        frame.plot(ifloor(q.x + side.x), ifloor(q.y + side.y), Ink.padVein)
                    }
                    p = q
                }
            }
        }
    }

    /// How open a bloom's own cycle has it: open well under half the time (nothing bright stays still).
    static func breath(_ p: TetheredPad, time t: Double) -> Double {
        smoothstep(0.1, 0.5, sin(2 * .pi * (t / p.period + p.turn)))
    }

    func update(dt: Double, time t: Double, unit u: Double, daylight: Double) {
        for c in clusters.indices {
            let k = Double(c) * 2.3
            drift[c] = Vec2(sin(t / 61 + k), cos(t / 83 + k * 1.7)) * (3.2 * u)
        }
        for i in pads.indices {
            let ph = pads[i].phase
            pads[i].position = pads[i].anchor + drift[pads[i].cluster]
                + Vec2(sin(t * 0.33 + ph), cos(t * 0.27 + ph * 1.7)) * (1.3 * u)
            if pads[i].dip > 0 { pads[i].dip -= dt }
            if pads[i].flower != nil {
                pads[i].open += (Self.breath(pads[i], time: t) * daylight - pads[i].open) * approach(dt, 5)
            }
        }
    }

    func dip(_ i: Int, for seconds: Double) {
        if pads.indices.contains(i) { pads[i].dip = seconds }
    }

    func paint(onto frame: IndexCanvas) {
        for s in specks {
            let p = clusters[s.cluster] + drift[s.cluster] + s.offset
            frame.plot(ifloor(p.x), ifloor(p.y), s.ink)
        }
        for i in pads.indices {
            pads[i].sprite.update(pad: pads[i].pad, flower: pads[i].flower, tone: pads[i].tone, open: pads[i].open,
                                  style: pads[i].style)
            let d = pads[i].dip > 0 ? 1.0 : 0.0
            pads[i].sprite.stamp(at: pads[i].position + Vec2(d, d), onto: frame)
        }
    }
}

extension IndexCanvas {
    /// Darken a line of what is there (a blade's shadow), each pixel once.
    func shadeLine(from a: Vec2, to b: Vec2) {
        guard a.isFinite, b.isFinite else { return }
        let d = b - a
        let steps = max(1, Int(min(2048, max(abs(d.x), abs(d.y)) * 1.5)))
        var lx = Int.min, ly = Int.min
        for k in 0...steps {
            let p = a + d * (Double(k) / Double(steps))
            let x = ifloor(p.x), y = ifloor(p.y)
            if x == lx, y == ly { continue }
            lx = x; ly = y
            shade(x, y)
        }
    }

    /// The reeds, irises and cattails of one clump, leaning out over the water and swaying; or, with
    /// `shadow`, the shadows they throw on it.
    func clump(_ c: PondBank.Clump, time t: Double, gust: Double, unit u: Double, shadow: Bool) {
        let base = c.lean.heading
        let off = KoiPainter.light * (-4.5 * u)
        for j in 0..<c.blades {
            let h = Noise.hash(j, Int(c.phase * 100), 7)
            let spread = (Double(j) - Double(c.blades - 1) / 2) * 0.25
            let sway = (0.09 + 0.1 * gust) * sin(t * 0.8 + c.phase + Double(j) * 0.7) + 0.04 * sin(t * 2.1 + Double(j))
            let a = base + spread + sway
            let len = c.length * (0.5 + 0.5 * h)
            let mid = c.root + Vec2.angle(a) * (len * 0.55)
            let tip = mid + Vec2.angle(a + sway * 1.5 + spread * 0.4) * (len * 0.45)
            if shadow {
                shadeLine(from: c.root + off * 0.2, to: mid + off * 0.6)
                shadeLine(from: mid + off * 0.6, to: tip + off)
                continue
            }
            line(from: c.root, to: mid, Ink.padVein)
            line(from: mid, to: tip, Ink.padMid)
            let x = ifloor(tip.x), y = ifloor(tip.y)
            if c.kind == 1, j % 2 == 0 {
                // An iris: three falls round a darker heart.
                for (dx, dy) in [(1, 1), (-1, 1), (1, -1), (-1, -1)] { plot(x + dx, y + dy, Ink.irisDark) }
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { plot(x + dx, y + dy, Ink.iris) }
                plot(x, y, Ink.pinkDark)
            } else if c.kind == 2, j % 2 == 1 {
                // A cattail's brown head, lying along the blade.
                let back = tip - (tip - mid).normalized * (5 * u)
                line(from: back, to: tip, Ink.brownSh)
                line(from: back + Vec2(1, 0), to: tip + Vec2(1, 0), Ink.brown)
            }
        }
    }
}
