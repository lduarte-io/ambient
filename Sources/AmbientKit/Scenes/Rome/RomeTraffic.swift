import Foundation

// What squeezes through the piazza on wheels: Vespas (some two-up), a small old Fiat, the three-wheeled
// delivery truck. They cross on the cobbles at the foot of the frame, slow for whoever is in the way,
// and at night carry a headlamp.

struct RomeVehicle {
    /// 0 a Vespa, 1 a Vespa two-up, 2 the Fiat, 3 the three-wheeler.
    var kind = 0
    var x = 0.0
    var dir = 1.0
    var speed = 40.0
    var lane = 0
    var body: UInt32 = 0
    var seed: UInt32 = 0
}

extension RomeScene {
    static let vespaInks: [UInt32] = [0x8FC8B8, 0xE8E0C8, 0xD84A3A, 0x6A9AD0, 0xF0C040, 0xE890A0]
    static let carInks: [UInt32] = [0xE8E0C8, 0xD84A3A, 0x7AB8D8, 0xF0C850, 0x8AB078, 0xB8C0C8]
    static let apeInks: [UInt32] = [0x7AA8C8, 0xE8E0C8, 0x6A9A6A]
    static let helmetInks: [UInt32] = [0xD84A3A, 0xF0EEE6, 0x3A5A8A, 0x2A2A2E]
    static let riderShirts: [UInt32] = [0xE8E0D0, 0x3A5A8A, 0xC84838, 0x2A2A2E, 0xE8B040]
    static let riderPants: [UInt32] = [0x3A4A6A, 0x2A2A2E, 0x6A5A48]

    func sprite(for v: RomeVehicle) -> RomeSprite {
        switch v.kind {
        case 0: return RomeArt.vespa
        case 1: return RomeArt.vespaTwo
        case 2: return RomeArt.fiat
        default: return RomeArt.ape
        }
    }

    /// How busy the street is at this hour (0 … 1).
    func traffic() -> Double {
        let h = hour
        if h < 5.5 { return 0.12 }
        if h < 7 { return 0.4 }
        if h < 13 { return 1 }
        if h < 16 { return 0.45 }
        if h < 21 { return 1 }
        return h < 23.5 ? 0.5 : 0.15
    }

    func spawnVehicle() {
        guard vehicles.count < 5 else { return }
        var v = RomeVehicle()
        let roll = rng.unit()
        v.kind = roll < 0.42 ? 0 : (roll < 0.62 ? 1 : (roll < 0.84 ? 2 : 3))
        // Deliveries come in the morning.
        if hour >= 6, hour < 9.5, rng.chance(0.4) { v.kind = 3 }
        v.dir = rng.chance(0.5) ? 1 : -1
        v.lane = v.dir > 0 ? 0 : 1
        v.speed = (v.kind < 2 ? rng.range(46, 64) : rng.range(26, 38)) * max(0.6, layout.u)
        v.seed = UInt32(truncatingIfNeeded: rng.next())
        let inks = v.kind < 2 ? RomeScene.vespaInks : RomeScene.carInks
        v.body = v.kind == 3 ? RomeScene.apeInks[rng.int(0, 2)] : inks[rng.int(0, inks.count - 1)]
        let w = Double(sprite(for: v).w)
        v.x = v.dir > 0 ? -w - 2 : Double(layout.W) + 2
        // Nobody enters on top of another in the same lane.
        if vehicles.contains(where: { $0.lane == v.lane && abs($0.x - v.x) < 44 }) { return }
        vehicles.append(v)
    }

    func updateVehicles(_ dt: Double) {
        nextVehicle -= dt * traffic()
        if nextVehicle <= 0 {
            nextVehicle = rng.range(3.5, 11)
            spawnVehicle()
        }
        let W = Double(layout.W)
        var i = 0
        while i < vehicles.count {
            var v = vehicles[i]
            var speed = v.speed
            // Slow behind whoever is ahead in the lane.
            for o in vehicles where o.lane == v.lane && o.seed != v.seed {
                let gap = (o.x - v.x) * v.dir
                if gap > 0, gap < 40 { speed = min(speed, o.speed * 0.9) }
            }
            if rainWet > 0.4 { speed *= 0.8 }
            v.x += v.dir * speed * dt
            vehicles[i] = v
            if v.x < -40 || v.x > W + 40 { vehicles.remove(at: i) } else { i += 1 }
        }
    }

    func laneY(_ lane: Int) -> Int {
        min(layout.H - 2, layout.laneY + (lane == 0 ? 0 : max(5, layout.groundH / 9)))
    }

    func drawVehicle(_ c: ColorCanvas, _ v: RomeVehicle) {
        let s = sprite(for: v)
        let x = Int(v.x.rounded(.down)), base = laneY(v.lane)
        // A Vespa trembles as it goes.
        let buzz = v.kind < 2 && Int(time * 14 + Double(v.seed & 7)) & 1 == 0 ? 1 : 0
        let y = base - s.h + 1 - buzz
        let warm = lampWarmth(atX: x + s.w / 2, y: base)
        let inShade = base > groundShadeLine(x + s.w / 2)
        @inline(__always) func ink(_ hex: UInt32) -> RGB { inShade ? light.shaded(RGB(hex: hex)).mixed(light.lit(RGB(hex: hex), warm: warm), warm) : light.lit(RGB(hex: hex), warm: warm) }
        let body = RGB(hex: v.body)
        let lampsOn = light.lamps > 0.4
        pal[0] = ink(v.body)
        pal[1] = ink(body.mixed(.black, 0.3).hex)
        pal[2] = ink(0x9AC0D0)
        pal[3] = ink(0x1E1C1C)
        pal[4] = ink(0x9A9A98)
        pal[5] = lampsOn ? RGB(hex: 0xFFF0B0) : ink(0xF0E8C0)
        pal[6] = lampsOn ? RGB(hex: 0xFF4030) : ink(0xB02A20)
        pal[7] = ink(0x3A2A24)
        pal[8] = ink(0xF0EEE6)
        pal[9] = ink(RomeScene.helmetInks[Int(v.seed >> 3 & 3)])
        pal[10] = ink(0xE0AC88)
        pal[11] = ink(RomeScene.riderShirts[Int(v.seed >> 6) % RomeScene.riderShirts.count])
        pal[12] = ink(RomeScene.riderPants[Int(v.seed >> 9) % 3])
        pal.withUnsafeBufferPointer { p in
            s.draw(into: c, x: x, y: y, palette: p, flip: v.dir < 0)
        }
        // A shadow under it, and at night the headlamp's reach.
        let sh = light.shaded(RGB(hex: 0x2A2622))
        for dx in 2..<(s.w - 2) where (dx + x) & 1 == 0 || light.lamps < 0.5 { c.blend(x + dx, base + 1, sh, 0.45) }
        if lampsOn {
            let hx = v.dir > 0 ? x + s.w : x - 1
            for k in 0..<14 {
                let px = hx + Int(v.dir) * k
                for j in -(k / 4)...(k / 4) { c.add(px, base - 4 + j + k / 5, RomeInk.lamp, 0.20 * (1 - Float(k) / 14)) }
            }
        }
    }

    func drawVehicles(_ c: ColorCanvas) {
        for v in vehicles { drawVehicle(c, v) }
    }
}

extension RGB {
    var hex: UInt32 { UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b) }
}
