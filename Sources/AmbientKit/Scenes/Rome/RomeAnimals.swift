import Foundation

// The animals: the pigeons that strut the piazza, shuffle off from the pointer and explode into the air
// when the bells ring; the cat asleep on the warm wall and the one that walks the ruins (both watch the
// pointer); a cat crossing the empty piazza at night; the swifts that wheel in the evening gold — or, in
// the cooler months, a murmuration of starlings over the roofs.

struct RomePigeon {
    var x = 0.0, y = 0.0
    var tx = 0.0, ty = 0.0
    var vx = 0.0, vy = 0.0
    /// 0 on the ground, 1 bursting up, 2 circling, 3 coming down.
    var state = 0
    var air = 0.0
    var flight = 10.0
    var wait = 0.0
    var seed: UInt32 = 0
    var faceLeft = false
    /// Seconds left of a short flutter away from the pointer.
    var hop = 0.0
}

struct RomeCat {
    var x = 0.0
    var dir = 1.0
    /// 0 walking, 1 sitting, 2 watching the pointer.
    var state = 1
    var timer = 6.0
}

extension RomeScene {
    static let pigeonGreys: [UInt32] = [0x8A9098, 0x70767E, 0xA0A4A8, 0x5E646C, 0xC8C4BC]
    static let catFur: [UInt32] = [0xD88A40, 0x3A3A40, 0xB8B0A0]
    static let catStripe: [UInt32] = [0xA86428, 0x2A2A2E, 0x8A8478]

    func pigeonGround() -> (x0: Double, x1: Double, y0: Double, y1: Double) {
        let L = layout
        let y0 = Double(L.fountainY + L.fountainRY + max(4, L.fountainRY) + 3)
        let y1 = max(y0 + 2, Double(L.laneY - 5))
        return (max(4, Double(L.fountainX) - Double(L.fountainRX) * 2.2), min(Double(L.W) - 4, Double(L.fountainX) + Double(L.fountainRX) * 1.9), y0, y1)
    }

    func makePigeons() {
        let n = clamp(Int(13 * layout.u), 6, 16)
        let g = pigeonGround()
        for _ in 0..<n {
            var p = RomePigeon()
            p.x = rng.range(g.x0, g.x1); p.y = rng.range(g.y0, g.y1)
            p.tx = p.x; p.ty = p.y
            p.seed = UInt32(truncatingIfNeeded: rng.next())
            p.wait = rng.range(0, 4)
            pigeons.append(p)
        }
    }

    /// Every pigeon on the ground goes up at once.
    func flushPigeons(from origin: Vec2? = nil) {
        for i in pigeons.indices where pigeons[i].state == 0 {
            var p = pigeons[i]
            p.state = 1
            p.air = 0
            p.flight = 7 + Double(RomeHash.unit(p.seed, UInt32(truncatingIfNeeded: Int(time)))) * 6
            let away = origin.map { (Vec2(p.x, p.y) - $0).normalized.x } ?? 0
            p.vx = (Double(RomeHash.unit(p.seed, 3)) - 0.5) * 70 + away * 30
            p.vy = -(48 + Double(RomeHash.unit(p.seed, 4)) * 40)
            pigeons[i] = p
        }
    }

    func updatePigeons(_ dt: Double) {
        let L = layout
        let g = pigeonGround()
        var startle = false
        for i in pigeons.indices {
            var p = pigeons[i]
            switch p.state {
            case 0:
                // Shuffle away from the pointer; go to a crumb; otherwise potter.
                if p.hop > 0 { p.hop -= dt }
                if let ptr = pointer {
                    let d = Vec2(p.x, p.y) - ptr
                    if d.length < 26 {
                        let n = d.length > 0.01 ? d.normalized : Vec2(p.faceLeft ? 1 : -1, 0)
                        // Right under it, this one pigeon flutters a few wing-beats off; the rest walk.
                        let reach = d.length < 8 ? 24.0 : 16.0
                        if d.length < 8, p.hop <= 0 { p.hop = 0.55 }
                        p.tx = clamp(p.x + n.x * reach, g.x0, g.x1); p.ty = clamp(p.y + n.y * 6, g.y0, g.y1)
                        p.wait = 0
                    }
                }
                if let crumb = crumbs.last, p.wait <= 0.5, RomeHash.unit(p.seed, UInt32(crumbs.count)) < 0.8 {
                    p.tx = clamp(crumb.x + Double(Int(p.seed % 13)) - 6, g.x0, g.x1)
                    p.ty = clamp(crumb.y + Double(Int(p.seed >> 5 % 7)) - 3, g.y0, g.y1)
                }
                let d = Vec2(p.tx - p.x, p.ty - p.y)
                if d.length > 0.8 {
                    let n = d.normalized, sp = p.hop > 0 ? 42.0 : (pointer != nil && d.length > 6 ? 15.0 : 6.0)
                    p.x += n.x * sp * dt; p.y += n.y * sp * 0.6 * dt
                    if abs(n.x) > 0.3 { p.faceLeft = n.x < 0 }
                } else {
                    p.wait -= dt
                    if p.wait <= 0 {
                        p.wait = rng.range(1.5, 7)
                        p.tx = clamp(p.x + rng.range(-16, 16), g.x0, g.x1); p.ty = clamp(p.y + rng.range(-4, 4), g.y0, g.y1)
                    }
                }
                if raining > 0.5 { startle = true }
            case 1:
                p.air += dt
                p.x += p.vx * dt; p.y += p.vy * dt
                p.vy += 30 * dt
                p.faceLeft = p.vx < 0
                if p.air > 1.1 { p.state = 2 }
            case 2:
                p.air += dt
                // Wheeling over the roofs.
                let a = time * 1.5 + Double(p.seed & 255) / 40
                let ox = Double(L.fountainX) + cos(a) * Double(L.W) * 0.22
                let oy = Double(L.skyBase) * 0.75 + sin(a * 1.3) * Double(L.skyBase) * 0.32 + Double(p.seed >> 8 & 15)
                let k = approach(dt, 0.7)
                p.faceLeft = ox < p.x
                p.x += (ox - p.x) * k; p.y += (oy - p.y) * k
                if p.air > p.flight, raining < 0.5 {
                    p.state = 3
                    p.tx = rng.range(g.x0, g.x1); p.ty = rng.range(g.y0, g.y1)
                }
            default:
                let d = Vec2(p.tx - p.x, p.ty - p.y)
                let step = 70 * dt
                p.faceLeft = d.x < 0
                if d.length <= step { p.x = p.tx; p.y = p.ty; p.state = 0; p.wait = rng.range(0.5, 3) }
                else { let n = d.normalized; p.x += n.x * step; p.y += n.y * step }
            }
            pigeons[i] = p
        }
        if startle { flushPigeons(from: pointer) }
        if let c = crumbs.first, time - c.t > 14 { crumbs.removeFirst() }
    }

    func drawPigeons(_ c: ColorCanvas, flying: Bool) {
        for p in pigeons where (p.state != 0) == flying {
            let x = Int(p.x), y = Int(p.y)
            let l = p.state == 0 ? actorLight(x, y) : (shade: false, warm: Float(0))
            pal[0] = tone(RomeScene.pigeonGreys[Int(p.seed % 5)], l)
            pal[1] = tone(p.seed & 8 == 0 ? 0x5A8A7A : 0x8A6A9A, l)
            pal[2] = tone(0x2A2420, l)
            pal[3] = tone(0xC86050, l)
            if p.state == 0, p.hop > 0 {
                let flap = Int(time * 12 + Double(p.seed & 3)) & 1 == 0
                stamp(flap ? RomeArt.pigeonUp : RomeArt.pigeonDown, c, x: x - 2, y: y - 3 - Int(sin(p.hop / 0.55 * .pi) * 3), flip: p.faceLeft)
            } else if p.state == 0 {
                let moving = abs(p.tx - p.x) + abs(p.ty - p.y) > 1
                let bob = moving ? Int(p.x * 1.2 + p.y) & 1 == 0 : Int(time * 0.8 + Double(p.seed & 7)) % 6 == 0
                stamp(bob ? RomeArt.pigeonB : RomeArt.pigeonA, c, x: x - 2, y: y - 3, flip: p.faceLeft)
            } else {
                let flap = Int(time * 9 + Double(p.seed & 3)) & 1 == 0
                stamp(flap ? RomeArt.pigeonUp : RomeArt.pigeonDown, c, x: x - 2, y: y - 1, flip: p.faceLeft)
            }
        }
        if !flying {
            for cr in crumbs { c.plot(Int(cr.x), Int(cr.y), light.lit(RGB(hex: 0xE8D8A8))); c.plot(Int(cr.x) + 1, Int(cr.y), light.lit(RGB(hex: 0xC8B080))) }
        }
    }

    // MARK: Cats

    func updateCats(_ dt: Double) {
        let L = layout
        guard L.ruinsX < L.W - 20 else { return }
        var c = ruinCat
        let lo = Double(L.ruinsX + 6), hi = Double(L.W - 15)
        let y = Double(L.columnY)
        if let p = pointer, abs(p.x - c.x) < 46, abs(p.y - y) < 40 {
            c.state = 2; c.timer = 2.5
            c.dir = p.x >= c.x ? 1 : -1
        } else {
            c.timer -= dt
            switch c.state {
            case 0:
                c.x += c.dir * 7 * dt
                if c.x < lo { c.x = lo; c.dir = 1 } else if c.x > hi { c.x = hi; c.dir = -1 }
                if c.timer <= 0 { c.state = 1; c.timer = rng.range(5, 16) }
            default:
                if c.timer <= 0 { c.state = 0; c.timer = rng.range(3, 9); if rng.chance(0.4) { c.dir = -c.dir } }
            }
        }
        c.x = clamp(c.x, min(lo, hi), max(lo, hi))
        ruinCat = c
        // At night a cat crosses the empty piazza.
        if var n = nightCat {
            n.x += n.dir * 12 * dt
            nightCat = n.x < -16 || n.x > Double(L.W) + 16 ? nil : n
        } else {
            nextNightCat -= dt
            if nextNightCat <= 0 {
                nextNightCat = rng.range(40, 90)
                if hour >= 22.8 || hour < 5 {
                    let dir = rng.chance(0.5) ? 1.0 : -1.0
                    nightCat = (dir > 0 ? -14 : Double(L.W) + 14, dir, bandRow(1))
                }
            }
        }
    }

    func setCatPalette(_ kind: Int, _ l: (shade: Bool, warm: Float)) {
        pal[0] = tone(RomeScene.catFur[kind % 3], l); pal[1] = tone(RomeScene.catStripe[kind % 3], l); pal[2] = tone(0xF0ECE0, l)
        pal[3] = light.lamps > 0.5 ? RGB(hex: 0xC8E060) : tone(0x2A3A20, l)
        pal[4] = tone(0xD88A80, l)
    }

    func drawCats(_ c: ColorCanvas) {
        let L = layout
        guard L.ruinsX < L.W - 20 else { return }
        // The sleeper on the wall: up and watching when the pointer is near, or once the stone cools.
        let wx = L.ruinsX + (L.W - L.ruinsX) * 3 / 5, wy = L.wallTopY - 2
        let l: (shade: Bool, warm: Float) = (false, 0)
        setCatPalette(1, l)
        var near = false
        if let p = pointer, abs(p.x - Double(wx)) < 60, abs(p.y - Double(wy)) < 50 { near = true }
        if near {
            stamp(RomeArt.catFront, c, x: wx, y: wy - 9, flip: false)
        } else if hour >= 19.8 || hour < 6.5 || raining > 0.3 {
            stamp(RomeArt.catSit, c, x: wx, y: wy - 10, flip: Int(time / 11) & 1 == 0)
        } else {
            stamp(RomeArt.catSleep, c, x: wx, y: wy - 5, flip: false)
            // It breathes; an ear twitches.
            if Int(time * 0.7) & 1 == 0 { c.plot(wx + 5, wy - 6, pal[0]) }
        }
        // The one that walks the ruins.
        let cat = ruinCat
        let x = Int(cat.x), y = L.columnY + 2
        let lr = actorLight(x, y)
        setCatPalette(0, lr)
        switch cat.state {
        case 0: stamp(Int(cat.x / 2) & 1 == 0 ? RomeArt.catWalkA : RomeArt.catWalkB, c, x: x, y: y - 8, flip: cat.dir < 0)
        case 2: stamp(RomeArt.catFront, c, x: x + 3, y: y - 9, flip: false)
        default:
            stamp(RomeArt.catSit, c, x: x + 2, y: y - 10, flip: cat.dir < 0)
            if Int(time * 1.3) % 7 == 0 { c.plot(x + (cat.dir < 0 ? 10 : 2), y - 3, pal[1]) }
        }
        if let n = nightCat {
            let nl = actorLight(Int(n.x), n.y)
            setCatPalette(2, nl)
            stamp(Int(n.x / 2) & 1 == 0 ? RomeArt.catWalkA : RomeArt.catWalkB, c, x: Int(n.x), y: n.y - 8, flip: n.dir < 0)
        }
    }

    // MARK: Swifts and starlings

    /// 0 … 1: how many of the evening's (or the dawn's) birds are up.
    func birdShare() -> Double {
        let h = hour
        if raining > 0.3 { return 0 }
        if h >= 16.8, h < 20.6 { return min(smoothstep(16.8, 18, h), 1 - smoothstep(19.9, 20.6, h)) }
        if h >= 5.6, h < 7.6 { return 0.5 * min(smoothstep(5.6, 6.1, h), 1 - smoothstep(7, 7.6, h)) }
        return 0.08
    }

    func drawBirds(_ c: ColorCanvas) {
        let L = layout
        let share = birdShare()
        let ink = light.shaded(RGB(hex: 0x1E1A22)).mixed(light.sky(2), 0.2)
        if starlingSeason, hour >= 17.6, hour < 20.4, raining < 0.3 {
            // A murmuration: one cloud of birds that folds and stretches over the roofs.
            let k = min(smoothstep(17.6, 18.2, hour), 1 - smoothstep(19.9, 20.4, hour))
            let n = Int(Double(clamp(L.W / 3, 90, 220)) * k)
            let t = time * 0.42
            let cx = Double(L.W) * (0.5 + 0.3 * sin(t * 0.7)) , cy = Double(L.skyBase) * (0.42 + 0.22 * sin(t * 1.1 + 1))
            let stretch = 1 + 0.6 * sin(t * 1.7), twist = t * 0.9
            let rx = Double(L.W) * 0.13 * stretch, ry = Double(L.skyBase) * 0.2 / stretch
            for i in 0..<n {
                let h = RomeHash.u32(UInt32(i), 9091)
                let a = Double(h & 1023) / 1023 * 2 * .pi, r = (Double(h >> 10 & 1023) / 1023).squareRoot()
                let wob = sin(t * 2.3 + Double(h >> 20 & 63)) * 0.18
                var px = cos(a + twist * (0.4 + r)) * (r + wob) * rx
                var py = sin(a * 2 + twist) * (r + wob) * ry
                let sh = sin(t * 1.3) * 0.5
                (px, py) = (px + py * sh, py + px * sh * 0.25)
                let x = Int(cx + px), y = Int(cy + py)
                c.plot(x, y, ink)
                if h & 3 == 0 { c.plot(x + 1, y, ink) }
            }
            return
        }
        let n = Int(Double(clamp(L.W / 16, 14, 40)) * share)
        guard n > 0 else { return }
        for i in 0..<n {
            let h = RomeHash.u32(UInt32(i), 4447)
            let u1 = Double(h & 255) / 255, u2 = Double(h >> 8 & 255) / 255, u3 = Double(h >> 16 & 255) / 255
            let speed = 1.1 + u1 * 1.3
            let a = time * speed * (h & 1 == 0 ? 1 : -1) + u2 * 40
            let cx = Double(L.W) * (0.12 + 0.76 * u2) + sin(time * 0.11 + u3 * 9) * Double(L.W) * 0.1
            let cy = Double(L.skyBase) * (0.25 + 0.7 * u3) + sin(time * 0.17 + u1 * 7) * 8
            let rx = Double(L.W) * (0.05 + 0.1 * u1), ry = Double(L.skyBase) * (0.08 + 0.16 * u2)
            let x = Int(cx + cos(a) * rx), y = Int(cy + sin(a * 1.0) * ry + sin(a * 2.3) * 3)
            // A swift: a sickle of wings.
            let wing = Int(time * 6 + u1 * 5) & 1
            c.plot(x, y, ink)
            c.plot(x - 1, y - 1 + wing, ink); c.plot(x + 1, y - 1 + wing, ink)
            if wing == 0 { c.plot(x - 2, y, ink); c.plot(x + 2, y, ink) }
        }
    }

    // MARK: The pointer's stand-in

    /// A white butterfly keeps the pointer company (a moth by lamplight).
    func drawPointer(_ c: ColorCanvas) {
        guard let p = butterfly else { return }
        let x = Int(p.x), y = Int(p.y)
        let wing = light.lamps > 0.5 ? RGB(hex: 0xE8D8B0) : RGB(hex: 0xFFFDF0)
        let open = Int(time * 9) & 1 == 0
        c.plot(x, y, RGB(hex: 0x3A3028))
        if open {
            c.plot(x - 1, y - 1, wing); c.plot(x + 1, y - 1, wing); c.plot(x - 2, y - 1, wing); c.plot(x + 2, y - 1, wing)
            c.plot(x - 1, y, wing); c.plot(x + 1, y, wing)
        } else {
            c.plot(x - 1, y - 1, wing); c.plot(x + 1, y - 1, wing); c.plot(x, y - 2, wing)
        }
    }

    func updateButterfly(_ dt: Double) {
        if let p = pointer {
            var b = butterfly ?? p
            let wobble = Vec2(Noise.wander(time * 1.6, seed: 41) * 5, Noise.wander(time * 1.9, seed: 43) * 4 - 4)
            b += (p + wobble - b) * approach(dt, 0.2)
            butterfly = b
            butterflyLeaving = 0
        } else if var b = butterfly {
            butterflyLeaving += dt
            b += Vec2(Noise.wander(time * 2, seed: 47) * 18, -20) * dt
            butterfly = butterflyLeaving > 3 || b.y < -4 ? nil : b
        }
    }
}
