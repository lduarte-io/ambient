import Foundation

// The people of the piazza: strollers (some with a gelato), a nun, a priest on a bicycle, tourists who
// stop over a map, the dawn's street sweeper, the café's waiter and whoever sits at his tables, the old
// man with his paper on the bench, a busker with an accordion, two children and a ball at the church
// wall, and now and then someone at a window shaking out a cloth or lowering a basket.

struct RomeWalker {
    /// 0 a stroller, 1 a nun, 2 the priest on his bicycle, 3 a tourist, 4 the sweeper.
    var kind = 0
    var x = 0.0
    var y = 0
    var dir = 1.0
    var speed = 9.0
    var seed: UInt32 = 0
    /// Seconds left standing still.
    var pause = 0.0
    var gelato = false
    /// 0 walks by the houses, 2 across the middle of the piazza (behind the fountain), 1 in front of it.
    var band = 0
}

struct RomeWaiter {
    var x = 0.0, y = 0.0
    /// 0 waits at the door, 1 carries the tray out, 2 serves, 3 walks back.
    var state = 0
    var timer = 4.0
    var table = 0
    var dir = 1.0
    /// Where along the café's front he idles between orders (he moves about: wiping a table, leaning in
    /// the doorway, looking down the street — never one spot for long).
    var idleX = 0.0
}

extension RomeScene {
    static let hairInks: [UInt32] = [0x2A1C14, 0x4A3020, 0x1A1614, 0x8A6A3A, 0xB8B0A8, 0x6A2A1A]
    static let skinInks: [UInt32] = [0xE8B890, 0xD8A078, 0xC08A60, 0xF0C8A8]
    static let shirtInks: [UInt32] = [0xF0EEE6, 0xC84838, 0x3A5A8A, 0xE8B040, 0x4A8A5A, 0xD88AA0, 0x2A2A2E, 0x7AA8D0, 0xE87840]
    static let pantsInks: [UInt32] = [0x3A4A6A, 0x2A2A2E, 0x8A7A5A, 0xC8B890, 0x5A3A2A, 0xE8E0D0]
    static let umbrellaInks: [UInt32] = [0xD84A3A, 0x3A5A8A, 0xE8B040, 0x2A2A2E, 0x4A8A5A, 0xD88AA0]

    /// How many are out walking at this hour.
    func crowd() -> Int {
        let h = hour
        var n = 1.0
        if h >= 5.3, h < 7 { n = 3 } else if h >= 7, h < 12.4 { n = 10 } else if h >= 12.4, h < 15.6 { n = 4 }
        else if h >= 15.6, h < 21.6 { n = 13 } else if h >= 21.6, h < 23.3 { n = 6 }
        n *= clamp(Double(layout.W) / 576, 0.5, 1.3)
        if raining > 0.3 { n *= 0.35 }
        return max(1, Int(n.rounded()))
    }

    /// How full the café's tables are.
    func cafeShare() -> Float {
        let h = hour
        if raining > 0.2 { return 0 }
        if h >= 6.5, h < 7.6 { return 0.35 }
        if h >= 7.6, h < 12.2 { return 0.6 }
        if h >= 12.2, h < 15.8 { return 0.4 }
        if h >= 15.8, h < 21.6 { return 0.9 }
        if h >= 21.6, h < 23.4 { return 0.6 }
        return 0
    }

    func bandRow(_ band: Int) -> Int {
        let L = layout
        if band == 0 { return L.groundY + rng.int(4, max(4, L.groundH * 13 / 100)) }
        if band == 2 {
            let lo = L.groundY + max(16, L.groundH * 19 / 100), hi = max(lo, min(L.fountainY - 6, L.groundY + L.groundH * 31 / 100))
            return rng.int(lo, hi)
        }
        let lo = L.fountainY + L.fountainRY + max(4, L.fountainRY) + 3, hi = L.laneY - 7
        return hi > lo ? rng.int(lo, hi) : min(L.H - 2, lo)
    }

    func spawnWalker(atEdge: Bool = true) {
        guard walkers.count < 16 else { return }
        var w = RomeWalker()
        w.seed = UInt32(truncatingIfNeeded: rng.next())
        let roll = rng.unit()
        w.kind = roll < 0.07 ? 1 : (roll < 0.12 ? 2 : (roll < 0.30 ? 3 : 0))
        if hour >= 5.2, hour < 7.2, rng.chance(0.45) { w.kind = 4 }
        let b = rng.unit()
        w.band = b < 0.4 ? 0 : (b < 0.7 ? 2 : 1)
        w.y = bandRow(w.band)
        w.dir = rng.chance(0.5) ? 1 : -1
        let u = max(0.6, layout.u)
        switch w.kind {
        case 1: w.speed = 9 * u
        case 2: w.speed = rng.range(26, 34) * u
        case 3: w.speed = rng.range(6, 9) * u
        case 4: w.speed = 4.5 * u
        default: w.speed = rng.range(8, 13) * u
        }
        w.gelato = w.kind == 0 && hour >= 11 && hour < 22.5 && rng.chance(0.34)
        w.x = atEdge ? (w.dir > 0 ? -10 : Double(layout.W) + 10) : rng.range(8, Double(layout.W) - 8)
        walkers.append(w)
    }

    func updatePeople(_ dt: Double) {
        nextWalker -= dt
        if nextWalker <= 0 {
            nextWalker = rng.range(1.2, 4.5)
            if walkers.count < crowd() { spawnWalker() }
        }
        let W = Double(layout.W)
        var i = 0
        while i < walkers.count {
            var w = walkers[i]
            if raining > 0.3 { w.pause = 0 }
            if w.pause > 0 {
                w.pause -= dt
            } else {
                w.x += w.dir * w.speed * (raining > 0.3 && w.kind != 2 ? 2.6 : 1) * dt
                if w.kind != 2, raining < 0.3, rng.chance(dt * (w.kind == 3 ? 0.08 : (w.gelato ? 0.05 : 0.02))) { w.pause = rng.range(1.5, 5) }
            }
            walkers[i] = w
            if w.x < -14 || w.x > W + 14 { walkers.remove(at: i) } else { i += 1 }
        }
        updateWaiter(dt)
        // Someone at a window, now and then.
        if let a = windowAct, time - a.t0 > 9 { windowAct = nil }
        nextWindowAct -= dt
        if nextWindowAct <= 0 {
            nextWindowAct = rng.range(18, 44)
            if windowAct == nil, hour > 7.5, hour < 20.5, raining < 0.1, !layout.windows.isEmpty {
                let i = rng.int(0, layout.windows.count - 1)
                let w = layout.windows[i]
                if shutters[i] == 2, w.y + w.h < layout.front[w.building].firstY - 2 { windowAct = (i, rng.int(0, 1), time) }
            }
        }
        if let f = lookers.first, f.until < time { lookers.removeFirst() }
    }

    func waiterHome() -> Vec2 {
        let L = layout
        guard L.cafe >= 0 else { return Vec2(0, Double(L.groundY + 5)) }
        let b = L.front[L.cafe]
        return Vec2(Double(b.x + 3 + (b.w - 7) * 5 / 6), Double(L.groundY + 4))
    }

    /// A spot along the café's front, by its door or its tables.
    func waiterIdleX() -> Double {
        let L = layout
        guard L.cafe >= 0 else { return 0 }
        let b = L.front[L.cafe]
        return rng.range(Double(b.x + 5), Double(max(b.x + 6, b.x + b.w - 6)))
    }

    func updateWaiter(_ dt: Double) {
        let L = layout
        guard L.cafe >= 0, !L.tables.isEmpty else { return }
        let onDuty = hour >= 6.3 && hour < 23.3 && raining < 0.3
        let home = waiterHome()
        var w = waiter
        func walk(to p: Vec2) -> Bool {
            let d = p - Vec2(w.x, w.y)
            let step = 15 * max(0.6, L.u) * dt
            if d.length <= step { w.x = p.x; w.y = p.y; return true }
            let n = d.normalized
            w.x += n.x * step; w.y += n.y * step
            if abs(n.x) > 0.2 { w.dir = n.x > 0 ? 1 : -1 }
            return false
        }
        switch w.state {
        case 0:
            _ = walk(to: Vec2(w.idleX, home.y))
            w.timer -= dt
            if let call = waiterCall, onDuty || call >= 0 {
                w.table = clamp(call, 0, L.tables.count - 1); w.state = 1; waiterCall = nil
            } else if w.timer <= 0, onDuty, cafeShare() > 0, rng.chance(0.6) {
                w.table = rng.int(0, L.tables.count - 1); w.state = 1
            } else if w.timer <= 0 {
                w.timer = rng.range(3, 8)
                w.idleX = waiterIdleX()
            }
        case 1:
            let t = L.tables[w.table]
            if walk(to: Vec2(Double(t.x + 6), Double(t.y + 3))) { w.state = 2; w.timer = 1.8 }
        case 2:
            w.timer -= dt
            if w.timer <= 0 { w.state = 3 }
        default:
            if let call = waiterCall {
                w.table = clamp(call, 0, L.tables.count - 1); w.state = 1; waiterCall = nil
            } else if walk(to: Vec2(w.idleX, home.y)) { w.state = 0; w.timer = rng.range(4, 10) }
        }
        waiter = w
    }

    // MARK: Drawing

    /// Whether this spot of the piazza is in shade, and how much lamp light reaches it.
    @inline(__always) func actorLight(_ x: Int, _ y: Int) -> (shade: Bool, warm: Float) {
        (y > groundShadeLine(x), lampWarmth(atX: x, y: y))
    }

    @inline(__always) func tone(_ hex: UInt32, _ l: (shade: Bool, warm: Float)) -> RGB {
        let c = RGB(hex: hex)
        if l.warm > 0.02 { return (l.shade ? light.shaded(c) : light.lit(c)).mixed(light.lit(c, warm: 1), l.warm) }
        return l.shade ? light.shaded(c) : light.lit(c)
    }

    func setPersonPalette(seed: UInt32, _ l: (shade: Bool, warm: Float), shirt: UInt32? = nil, pants: UInt32? = nil, hair: UInt32? = nil) {
        let hairInk = hair ?? RomeScene.hairInks[Int(seed % 6)]
        let skin = RomeScene.skinInks[Int(seed >> 4 % 4)]
        let shirtInk = shirt ?? RomeScene.shirtInks[Int(seed >> 8 % 9)]
        let pantsInk = pants ?? RomeScene.pantsInks[Int(seed >> 12 % 6)]
        pal[0] = tone(hairInk, l)
        pal[1] = tone(skin, l)
        pal[2] = tone(shirtInk, l)
        pal[3] = tone(RGB(hex: shirtInk).mixed(.black, 0.28).hex, l)
        pal[4] = tone(pantsInk, l)
        pal[5] = tone(RGB(hex: pantsInk).mixed(.black, 0.28).hex, l)
        pal[6] = tone(0x2A2220, l)
    }

    @inline(__always) func stamp(_ s: RomeSprite, _ c: ColorCanvas, x: Int, y: Int, flip: Bool) {
        pal.withUnsafeBufferPointer { s.draw(into: c, x: x, y: y, palette: $0, flip: flip) }
    }

    /// The shadow a standing thing throws on the cobbles: long and slanting when the sun is low.
    func groundShadow(_ c: ColorCanvas, x: Int, y: Int, width: Int) {
        let ink = light.shaded(RGB(hex: 0x3A3430))
        guard sunSide != 0, y <= groundShadeLine(x) else {
            for dx in 0..<width { c.blend(x + dx, y + 1, ink, 0.3) }
            return
        }
        let low = abs(cos(.pi * clamp(sunTrack, 0, 1)))
        let len = 2 + Int(low * 13)
        for k in 0..<len {
            let px = x + width / 2 - sunSide * k
            c.blend(px, y + 1 - k / 5, ink, 0.5); c.blend(px + 1, y + 1 - k / 5, ink, 0.5)
        }
    }

    func umbrella(_ c: ColorCanvas, x: Int, y: Int, seed: UInt32) {
        let ink = light.lit(RGB(hex: RomeScene.umbrellaInks[Int(seed >> 16) % RomeScene.umbrellaInks.count]), warm: 0.3)
        let dark = ink.mixed(.black, 0.3)
        c.fillRect(x: x + 1, y: y - 4, w: 5, h: 1, ink); c.fillRect(x: x - 1, y: y - 3, w: 9, h: 1, ink)
        c.fillRect(x: x - 2, y: y - 2, w: 11, h: 1, dark)
        c.fillRect(x: x + 3, y: y - 1, w: 1, h: 5, light.shaded(RGB(hex: 0x2A2A2A)))
    }

    func drawWalker(_ c: ColorCanvas, _ w: RomeWalker) {
        let x = Int(w.x.rounded(.down)), y = w.y
        let l = actorLight(x, y)
        let flip = w.dir < 0
        let step = Int(w.x / 2.4) & 3
        switch w.kind {
        case 1:
            pal[0] = tone(0x1E1C22, l); pal[1] = tone(0xF0EEE6, l); pal[2] = tone(0xE8B890, l); pal[3] = tone(0x1A1616, l)
            groundShadow(c, x: x - 3, y: y, width: 7)
            stamp(w.pause > 0 || step & 1 == 0 ? RomeArt.nunA : RomeArt.nunB, c, x: x - 3, y: y - 13, flip: flip)
        case 2:
            pal[0] = tone(0x1A1818, l); pal[1] = tone(0xE8B890, l); pal[2] = tone(0x1E1C22, l)
            pal[3] = tone(0x3A3A40, l); pal[4] = tone(0x6A6A70, l); pal[5] = tone(0x2A2220, l)
            groundShadow(c, x: x - 7, y: y, width: 15)
            stamp(Int(w.x / 3) & 1 == 0 ? RomeArt.priestA : RomeArt.priestB, c, x: x - 7, y: y - 13, flip: flip)
        default:
            if w.kind == 4 {
                setPersonPalette(seed: w.seed, l, shirt: 0xF08A30, pants: 0x3A5A4A)
            } else if w.kind == 3 {
                setPersonPalette(seed: w.seed, l, hair: w.seed & 1 == 0 ? 0xE0D0A0 : nil)
            } else {
                setPersonPalette(seed: w.seed, l)
            }
            groundShadow(c, x: x - 3, y: y, width: 7)
            let s = w.pause > 0 ? RomeArt.standing : (step == 0 ? RomeArt.strideA : (step == 2 ? RomeArt.strideB : RomeArt.passing))
            stamp(s, c, x: x - 3, y: y - 13, flip: flip)
            let hand = x + (flip ? -3 : 3)
            if w.gelato {
                // A cone, lifted for a lick while standing.
                let gy = y - (w.pause > 0 && Int(time * 2) & 1 == 0 ? 10 : 8)
                c.plot(hand, gy, tone(0xD8A860, l)); c.plot(hand, gy - 1, tone(w.seed & 2 == 0 ? 0xF4A8B8 : 0xF8F0D8, l))
                c.plot(hand, gy - 2, tone(w.seed & 4 == 0 ? 0xB8E0A8 : 0x8A5A3A, l))
            } else if w.kind == 3 {
                // A map, studied while standing; a camera otherwise.
                if w.pause > 0 { c.fillRect(x: x - 2, y: y - 9, w: 5, h: 3, tone(0xF0EEE0, l)); c.plot(x, y - 8, tone(0xD84A3A, l)) }
                else { c.plot(hand - (flip ? -1 : 1), y - 8, tone(0x2A2A2E, l)) }
                c.fillRect(x: x + (flip ? 2 : -3), y: y - 10, w: 2, h: 4, tone(0x4A8A5A, l))
            } else if w.kind == 4 {
                // The broom, sweeping.
                let sw = Int(time * 3) & 1
                c.line(from: Vec2(Double(hand), Double(y - 7)), to: Vec2(Double(hand + (flip ? -3 : 3) + (flip ? -sw : sw)), Double(y)), tone(0x8A6A3A, l))
                c.fillRect(x: hand + (flip ? -5 : 3) + (flip ? -sw : sw), y: y, w: 3, h: 1, tone(0xC8A050, l))
            }
        }
        if raining > 0.25, w.kind != 2 { umbrella(c, x: x - 3, y: y - 13, seed: w.seed) }
    }

    /// Whoever is at the café's tables (a pure function of the time: they come and go by the hour).
    func drawSeated(_ c: ColorCanvas) {
        let L = layout
        let share = cafeShare()
        if share > 0 {
            for (k, t) in L.tables.enumerated() {
                let slot = UInt32(truncatingIfNeeded: Int((time + dayOffset) / 80 + Double(k) * 0.37))
                let talker = Int(time / 3.5 + Double(k)) & 1
                for seat in 0..<2 {
                    let h = RomeHash.u32(UInt32(k * 2 + seat) &+ L.seed, slot)
                    guard Float(h & 0xFFFF) / 65536 < share else { continue }
                    let x = seat == 0 ? t.x - 1 : t.x + 7
                    let l = actorLight(x + 3, t.y)
                    setPersonPalette(seed: h, l)
                    let hands = talker == seat && Int(time * 2.6 + Double(h & 7)) % 3 != 0
                    stamp(hands ? RomeArt.seatedB : RomeArt.seatedA, c, x: x, y: t.y - 10, flip: seat == 1)
                    // A cup on the table.
                    c.plot(t.x + 5 + seat * 2, t.y - 7, tone(0xF8F4EC, l))
                }
            }
        }
        // The dog under the first table.
        if let t = L.tables.first, hour > 7.5, hour < 22.5, raining < 0.2 {
            let l = actorLight(t.x, t.y)
            pal[0] = tone(0xB89060, l); pal[1] = tone(0x2A2220, l); pal[2] = tone(0xB89060, l)
            stamp(Int(time * 3) % 5 < 2 ? RomeArt.dogLieB : RomeArt.dogLieA, c, x: t.x - 15, y: t.y - 2, flip: false)
        }
    }

    func drawWaiter(_ c: ColorCanvas) {
        let L = layout
        guard L.cafe >= 0, !L.tables.isEmpty, waiter.state != 0 || (hour >= 6.3 && hour < 23.3) else { return }
        let x = Int(waiter.x), y = Int(waiter.y)
        let l = actorLight(x, y)
        setPersonPalette(seed: 0x51, l, shirt: 0xF4F2EC, pants: 0x1E1C22, hair: 0x2A1C14)
        let moving = abs(waiter.x - waiter.idleX) > 0.5 && waiter.state != 2
        let step = Int(waiter.x / 2.2 + waiter.y / 2.2) & 3
        let s = moving ? (step == 0 ? RomeArt.strideA : (step == 2 ? RomeArt.strideB : RomeArt.passing)) : RomeArt.standing
        groundShadow(c, x: x - 3, y: y, width: 7)
        stamp(s, c, x: x - 3, y: y - 13, flip: waiter.dir < 0)
        // The apron and the tray (carried out full, back empty).
        c.fillRect(x: x - 1, y: y - 6, w: 3, h: 3, tone(0x2A2A30, l))
        if waiter.state == 1 || waiter.state == 2 {
            let tx = x + (waiter.dir < 0 ? -6 : 2)
            c.fillRect(x: tx, y: y - 11, w: 5, h: 1, tone(0xB8B8C0, l))
            c.plot(tx + 1, y - 12, tone(0xF8F4EC, l)); c.plot(tx + 3, y - 12, tone(0xE8A040, l))
        }
    }

    /// The fixtures of the day: the old man and his paper, the busker, the children and their ball.
    func drawRegulars(_ c: ColorCanvas, front: Bool) {
        let L = layout
        let dry = raining < 0.15
        if !front {
            // The children at the church wall.
            if dry, (hour >= 9.5 && hour < 12.3) || (hour >= 16 && hour < 20) {
                let cb = L.front[L.church]
                let kx = cb.x + cb.w * 4 / 5 + 6, ky = L.groundY + max(8, L.groundH / 9)
                let phase = (time * 0.9).truncatingRemainder(dividingBy: 2)
                let tri = phase < 1 ? phase : 2 - phase
                let turn = Int(time * 0.45) & 1
                let l = actorLight(kx, ky)
                for k in 0..<2 {
                    setPersonPalette(seed: 0x9E3 &+ UInt32(k) &* 7717, l, shirt: k == 0 ? 0xD84A3A : 0x3A7AC8)
                    let kicking = turn == k && tri < 0.25
                    stamp(kicking ? RomeArt.kidB : RomeArt.kidA, c, x: kx + k * 11 - 2, y: ky - 8 + (k == 1 ? 2 : 0), flip: true)
                }
                // The ball: out to the wall and back, with a little hop.
                let from = Vec2(Double(kx + turn * 11 - 3), Double(ky))
                let to = Vec2(Double(kx - 12), Double(L.groundY - 5))
                let p = Vec2.lerp(from, to, tri)
                let hop = sin(tri * .pi) * 5
                c.fillRect(x: Int(p.x), y: Int(p.y - hop) - 1, w: 2, h: 2, tone(0xF4F0E8, l))
                c.plot(Int(p.x), Int(p.y - hop), tone(0x3A3A40, l))
            }
            return
        }
        // The old man reading his paper on the bench.
        if dry, (hour >= 8 && hour < 12.6) || (hour >= 16 && hour < 19.9) {
            let x = L.benchX + 4, y = L.benchY - 3
            let l = actorLight(x, y)
            setPersonPalette(seed: 0xA11, l, shirt: 0x8A8A7A, pants: 0x5A4A3A, hair: 0xD8D4CC)
            stamp(RomeArt.seatedA, c, x: x, y: y - 10, flip: false)
            c.fillRect(x: x + 1, y: y - 11, w: 4, h: 1, tone(0x6A5A48, l))
            let turning = (time.truncatingRemainder(dividingBy: 9)) < 0.5
            c.fillRect(x: x + 5, y: y - 9, w: turning ? 2 : 4, h: 5, tone(0xF0ECE0, l))
            if !turning { c.fillRect(x: x + 6, y: y - 8, w: 2, h: 1, tone(0x8A8880, l)); c.fillRect(x: x + 6, y: y - 6, w: 2, h: 1, tone(0x8A8880, l)) }
        }
        // The busker and his accordion.
        if dry, hour >= 16.8, hour < 22.6 {
            let x = clamp(L.fountainX + L.fountainRX + Int(8 * L.u), 6, L.W - 8), y = L.fountainY + L.fountainRY + 3
            let l = actorLight(x, y)
            setPersonPalette(seed: 0xB05, l, shirt: 0x3A3A44, pants: 0x2A2A2E, hair: 0x4A3020)
            groundShadow(c, x: x - 3, y: y, width: 7)
            stamp(RomeArt.standing, c, x: x - 3, y: y - 13, flip: false)
            c.fillRect(x: x - 3, y: y - 14, w: 7, h: 1, tone(0x5A4A3A, l))
            let squeeze = Int((sin(time * 3.1) + 1) * 1.6)
            c.fillRect(x: x - 2 - squeeze / 2, y: y - 9, w: 4 + squeeze, h: 4, tone(0xC8302A, l))
            for k in stride(from: 0, to: 4 + squeeze, by: 2) { c.fillRect(x: x - 2 - squeeze / 2 + k, y: y - 9, w: 1, h: 4, tone(0xF0EEE6, l)) }
            c.fillRect(x: x + 6, y: y, w: 4, h: 1, tone(0x4A3A2A, l)); c.plot(x + 7, y, tone(0xF0D060, l))
            // Notes drift up from it.
            for k in 0..<2 {
                let ph = (time * 0.5 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
                let nx = x + 4 + Int(sin(ph * 6 + Double(k)) * 3), ny = y - 14 - Int(ph * 12)
                c.blend(nx, ny, tone(0xFFF4D0, l), Float(1 - ph)); c.blend(nx, ny - 1, tone(0xFFF4D0, l), Float(1 - ph)); c.blend(nx + 1, ny - 2, tone(0xFFF4D0, l), Float(1 - ph))
            }
        }
    }

    /// Someone at a window: shaking a cloth out, lowering a basket, or just looking out after a click.
    func drawWindowPeople(_ c: ColorCanvas) {
        let L = layout
        func head(_ i: Int, _ seed: UInt32) {
            let w = L.windows[i]
            let l: (shade: Bool, warm: Float) = (false, light.lamps > 0.5 ? 0.7 : 0)
            let hx = w.x + max(0, (w.w - 3) / 2)
            c.fillRect(x: hx, y: w.y + w.h - 5, w: 3, h: 2, tone(RomeScene.hairInks[Int(seed % 6)], l))
            c.fillRect(x: hx, y: w.y + w.h - 3, w: 3, h: 2, tone(RomeScene.skinInks[Int(seed >> 4 % 4)], l))
            c.fillRect(x: hx - 1, y: w.y + w.h - 1, w: 5, h: 1, tone(RomeScene.shirtInks[Int(seed >> 8 % 9)], l))
        }
        for f in lookers where f.window < L.windows.count && shutters[f.window] == 2 { head(f.window, L.windows[f.window].seed) }
        guard let a = windowAct, a.window < L.windows.count, shutters[a.window] == 2 else { return }
        let w = L.windows[a.window]
        let age = time - a.t0
        head(a.window, w.seed >> 3)
        let l: (shade: Bool, warm: Float) = (false, 0)
        if a.kind == 0 {
            // A cloth shaken out over the sill.
            guard age < 5 else { return }
            let flap = Int(time * 7) & 1
            c.fillRect(x: w.x - 1 + flap, y: w.y + w.h + 2, w: w.w + 2 - flap, h: 3 + flap, tone(0xF4F0E4, l))
            c.fillRect(x: w.x - 1 + flap, y: w.y + w.h + 4 + flap, w: w.w + 2 - flap, h: 1, tone(0x7AA8D0, l))
        } else {
            // A basket on a rope: down to the street and up again.
            let reach = Double(L.groundY - 6 - (w.y + w.h))
            let k = age < 3 ? age / 3 : (age < 5.5 ? 1 : max(0, 1 - (age - 5.5) / 3))
            let len = Int(reach * k)
            let x = w.x + w.w / 2
            c.fillRect(x: x, y: w.y + w.h + 1, w: 1, h: len, tone(0x6A5A48, l))
            c.fillRect(x: x - 1, y: w.y + w.h + 1 + len, w: 3, h: 2, tone(0xB8905A, l))
            if age > 4.5 { c.plot(x, w.y + w.h + len, tone(0xD84A3A, l)) }
        }
    }
}
