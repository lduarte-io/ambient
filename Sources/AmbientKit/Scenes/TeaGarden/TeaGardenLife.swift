import Foundation

// The living and the lit: the lamps, the paper lantern and the wind chime under the eave, and the hand's
// stand-in. (The creatures of each season join here, piece by piece — see the STATUS block.)

final class TGLife {
    let geo: TGGeo
    let garden: TGGarden
    var rng: SplitMix64
    /// The chime's swing (radians) and its speed; the paper lantern's.
    var chime = 0.0, chimeV = 0.0
    var lanternSwing = 0.0, lanternV = 0.0
    var hand: Vec2?
    var handShown = Vec2.zero
    var handSeen = 0.0

    /// Each shoji pane pixel's light: 0 by the lamp, 1 its glow, 2 the far warm amber (ordered-dithered).
    let paneBand: [UInt8]

    init(geo: TGGeo, garden: TGGarden, seed: UInt64) {
        self.geo = geo
        self.garden = garden
        rng = SplitMix64(seed: seed)
        let lamp = Vec2(Double(geo.teaPostX) + 0.3 * TGLife.houseWidth(geo), geo.y(0.47, .teahouse))
        paneBand = garden.panes.map { i in
            let x = Int(i) % geo.W, y = Int(i) / geo.W
            let dx = (Double(x) - lamp.x) / (34 * geo.u), dy = (Double(y) - lamp.y) / (30 * geo.u)
            let d = (dx * dx + dy * dy).squareRoot() + Double(tgBayer(x, y)) * 0.22
            return d < 0.55 ? 0 : (d < 1.05 ? 1 : 2)
        }
    }

    /// The tea house from its corner post to the design's right edge (the frame's on a wide frame): what the
    /// lamp inside and the guest at tea are placed along.
    static func houseWidth(_ g: TGGeo) -> Double { g.tall ? g.roofRight - Double(g.teaPostX) : Double(g.W - g.teaPostX) }

    func ringChime(_ kick: Double) { chimeV += kick }

    func update(dt: Double, time: Double, wind: Double, gust: Double) {
        // Two pendulums pushed by the wind.
        let push = wind * 0.9 + gust * 2.6
        chimeV += (-chime * 14 + push * 3.5 - chimeV * 1.1) * dt
        chime = clamp(chime + chimeV * dt, -1.1, 1.1)
        lanternV += (-lanternSwing * 9 + push * 1.2 - lanternV * 0.9) * dt
        lanternSwing = clamp(lanternSwing + lanternV * dt, -0.5, 0.5)
        if let h = hand {
            handShown = handShown + (h - handShown) * approach(dt, 0.12)
            handSeen = min(1, handSeen + dt * 4)
            let d = h.distance(to: geo.chime + Vec2(0, 10 * geo.u))
            if d < 26 * geo.u { chimeV += (h.x < geo.chime.x ? 1 : -1) * 5 * dt }
        } else { handSeen = max(0, handSeen - dt * 2) }
    }

    /// The stone lantern's flame and the tea house's window, lit from dusk into the night.
    func drawLamps(_ f: TGFrame, time: Double, lit: Double, ice: Double) {
        guard lit > 0.05 else { return }
        let W = geo.W, u = geo.u
        let flick = sin(time * 9) * 0.5 + sin(time * 23.7) * 0.5
        for i in garden.lanternWindow { f.ink[Int(i)] = flick > 0.75 ? TG.lampGlow : TG.paperLit }
        // A dithered halo round the flame.
        if lit > 0.5 {
            let c = geo.lantern + Vec2(0, -29 * u)
            let r = Int(10 * u)
            // Rings that breathe outward, so no pixel holds the glow for long (rail 8).
            let beat = Int(time * 2.2)
            for dy in -r...r {
                for dx in -r...r where (dx + dy) & 1 == 0 && dx * dx + dy * dy <= r * r && (abs(dx) + abs(dy) + 4 - beat & 3) % 4 == 2 {
                    let x = Int(c.x) + dx, y = Int(c.y) + dy
                    if x >= 0, y >= 0, x < W, y < geo.H, f.ink[y * W + x] != TG.outline, garden.kind[y * W + x] != TGKind.built {
                        // Warm and dim beyond the flame's own glow (rail 8: snow by day, halo by night).
                        f.ink[y * W + x] = dx * dx + dy * dy < Int(16 * u * u) ? TG.lampGlow : TG.paperWarm
                    }
                }
            }
            // Its light on the water below the islet.
            let x0 = Int(geo.lantern.x), y0 = Int(geo.isletC.y + geo.isletR.y) + 2
            for k in 0..<Int(16 * u) {
                let y = y0 + k
                let x = x0 + Int((sin(Double(y) * 0.9 + time * 2.2) * 1.5 * (1 - ice)).rounded())
                guard (k + Int(time * 3)) % 3 != 0, y < geo.H, x >= 0, x < W, garden.kind[y * W + x] == TGKind.pond else { continue }
                // It lies on open water only; ice takes no reflection.
                let v = f.ink[y * W + x]
                if v != TG.ice0, v != TG.ice1, v != TG.snow0 { f.ink[y * W + x] = TG.lampGlow }
            }
        }
        // The shoji glows from a lamp inside, brightest near it, warm amber at the far panes.
        garden.panes.withUnsafeBufferPointer { panes in
            paneBand.withUnsafeBufferPointer { band in
                for k in 0..<panes.count { f.ink[Int(panes[k])] = band[k] == 0 ? TG.paperLit : (band[k] == 1 ? TG.lampGlow : TG.paperWarm) }
            }
        }
        // Some nights a guest kneels at tea inside: a shadow on the paper, now and then raising the bowl.
        if guest > 0.5 {
            let sc = 2 * max(0.45, u)
            let s = drinking ? Self.guestDrink : Self.guestRest
            let ax = Int(Double(geo.teaPostX) + 0.64 * TGLife.houseWidth(geo)), ay = Int(geo.y(0.505, .teahouse)) - 1
            let dw = Int(Double(s.w) * sc), dh = Int(Double(s.h) * sc)
            for dy in 0..<dh {
                let y = ay - dh + 1 + dy
                guard y >= 0, y < geo.H else { continue }
                let sy = min(s.h - 1, Int(Double(dy) / sc))
                for dx in 0..<dw {
                    let x = ax - dw / 2 + dx
                    guard x >= 0, x < W, s.px[sy * s.w + min(s.w - 1, Int(Double(dx) / sc))] != TGSprite.clear else { continue }
                    let i = y * W + x, v = f.ink[i]
                    if v == TG.paperLit || v == TG.lampGlow || v == TG.paperWarm { f.ink[i] = TG.paperShadow }
                }
            }
        }
    }

    /// Whether a guest is at tea behind the shoji tonight, and raising the bowl now.
    var guest = 0.0
    var drinking = false

    static let guestRest = TGSprite([
        "......zzz.....", ".....zzzzz....", "....zzzzzzz...", "....zzzzzzz...", "....zzzzzzz...",
        ".....zzzzz....", "......zzz.....", ".....zzzzzz...", "...zzzzzzzzz..", "..zzzzzzzzzzz.",
        "..zzzzzzzzzzz.", "..zzzzzzzzzzz.", "..zzzzzzzzzzz.", "zzzzzzzzzzzzz.", "zzzzzzzzzzzzz.",
        "..zzzzzzzzzzzz", "..zzzzzzzzzzzz", ".zzzzzzzzzzzzz", "zzzzzzzzzzzzzz", "zzzzzzzzzzzzzz",
    ])
    static let guestDrink = TGSprite([
        "......zzz.....", ".....zzzzz....", "....zzzzzzz...", "..zzzzzzzzz...", ".zzzzzzzzzz...",
        "..zz.zzzzz....", "...z..zzz.....", "...zzzzzzzz...", "...zzzzzzzzz..", "..zzzzzzzzzzz.",
        "..zzzzzzzzzzz.", "..zzzzzzzzzzz.", "..zzzzzzzzzzz.", "..zzzzzzzzzzz.", "..zzzzzzzzzzz.",
        "..zzzzzzzzzzzz", "..zzzzzzzzzzzz", ".zzzzzzzzzzzzz", "zzzzzzzzzzzzzz", "zzzzzzzzzzzzzz",
    ])

    /// The paper lantern at the eave's corner and the wind chime with its paper strip.
    func drawHangings(_ f: TGFrame, time: Double, lit: Double, snow: Double) {
        let u = geo.u
        // The chochin: a red-ribbed paper globe.
        let top = geo.paperLantern
        let c = top + Vec2(sin(lanternSwing) * 9 * u, 4 * u + cos(lanternSwing) * 7 * u)
        f.line(top, c + Vec2(0, -5 * u), TG.outline)
        let rx = max(2.5, 4.2 * u), ry = max(3, 5.4 * u)
        for y in ifloor(c.y - ry - 1)...ifloor(c.y + ry + 1) {
            for x in ifloor(c.x - rx - 1)...ifloor(c.x + rx + 1) {
                let dx = (Double(x) + 0.5 - c.x) / rx, dy = (Double(y) + 0.5 - c.y) / ry
                let d = dx * dx + dy * dy
                if d > 1.35 { continue }
                if d > 1 { f.plot(x, y, TG.outline); continue }
                let rib = (y - ifloor(c.y - ry)) % 3 == 0
                if lit > 0.4 { f.plot(x, y, rib ? TG.verm0 : (d < 0.3 ? TG.lampGlow : TG.paperWarm)) }
                else { f.plot(x, y, rib ? TG.verm0 : (dx < -0.2 ? TG.verm2 : TG.verm1)) }
            }
        }
        f.fillRect(Int(c.x) - 1, ifloor(c.y - ry) - 1, 3, 1, TG.outline)
        f.fillRect(Int(c.x) - 1, ifloor(c.y + ry) + 1, 3, 1, TG.outline)
        // The furin: a small bell, its clapper's paper strip swinging wide.
        let h = geo.chime
        let bell = h + Vec2(sin(chime * 0.35) * 5 * u, 6 * u)
        f.line(h, bell, TG.outline)
        f.disc(bell.x, bell.y + 1.5 * u, max(1.6, 2.4 * u), TG.outline)
        f.disc(bell.x, bell.y + 1.2 * u, max(1, 1.6 * u), TG.water2)
        let strip = bell + Vec2(sin(chime) * 9 * u, 3 * u + cos(chime) * 9 * u)
        f.line(bell + Vec2(0, 3 * u), strip, TG.outline)
        let sw = max(1, Int(1.5 * u)), sh = max(3, Int(6 * u))
        f.fillRect(Int(strip.x) - sw / 2, Int(strip.y), sw + 1, sh, TG.streamRed)
        f.fillRect(Int(strip.x) - sw / 2, Int(strip.y) + sh / 2, sw + 1, 1, TG.goldLight)
    }

    /// The hand: a white butterfly by day, a firefly's glow by night, a large snowflake in the cold.
    func drawHand(_ f: TGFrame, time: Double, night: Double, cold: Double) {
        guard handSeen > 0.3 else { return }
        let x = Int(handShown.x), y = Int(handShown.y + sin(time * 5) * 1.5 * geo.u)
        if cold > 0.5 {
            for d in -2...2 { f.plot(x + d, y, TG.snow1); f.plot(x, y + d, TG.snow1) }
            f.plot(x - 1, y - 1, TG.snow0); f.plot(x + 1, y - 1, TG.snow0); f.plot(x - 1, y + 1, TG.snow0); f.plot(x + 1, y + 1, TG.snow0)
        } else if night > 0.5 {
            f.plot(x, y, TG.glowCore)
            let r = Int(time * 4) & 1 == 0 ? 2 : 1
            for d in 1...r { f.plot(x + d, y, TG.glow); f.plot(x - d, y, TG.glow); f.plot(x, y + d, TG.glow); f.plot(x, y - d, TG.glow) }
        } else {
            // A white butterfly: its wings open and close.
            let open = sin(time * 14) > 0
            f.plot(x, y, TG.outline); f.plot(x, y + 1, TG.outline)
            for side in stride(from: -1, through: 1, by: 2) {
                if open {
                    f.plot(x + side, y - 1, TG.birdWhite); f.plot(x + 2 * side, y - 1, TG.birdWhite); f.plot(x + 2 * side, y, TG.birdWhite)
                    f.plot(x + side, y, TG.birdWhite); f.plot(x + side, y + 1, TG.birdWhite); f.plot(x + 3 * side, y - 1, TG.outline)
                } else {
                    f.plot(x + side, y - 1, TG.birdWhite); f.plot(x + side, y, TG.birdWhite); f.plot(x + side, y - 2, TG.birdWhite)
                }
            }
        }
    }
}
