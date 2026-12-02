import Foundation

// Geese going over: in spring a skein of them flies in from the south, in autumn they go back, a V of
// `v` and `-` that beat out of time with each other, high over the bed. They come every minute or two
// through those weeks, by daylight and at dusk, and never in hard rain. They have the visitors' dice.

struct WildflowersSkein {
    var on = false
    var x = 0.0, y = 0.0
    /// +1 flies to the right, -1 to the left.
    var dir = 1.0
    var count = 7
    var speed = 40.0
    var timer = 12.0
    /// The V's spread and its slight wander, so no two skeins look alike.
    var spread = 9.0
    var seed = 0.0
}

extension Wildflowers {
    /// Spring's and autumn's flights: which way they go (spring to the left, autumn to the right), or 0.
    var flyway: Double {
        if year > 0.03, year < 0.2 { return -1 }
        if year > 0.55, year < 0.76 { return 1 }
        return 0
    }

    func stepGeese(_ dt: Double) {
        var s = visitors.skein
        defer { visitors.skein = s }
        if s.on {
            s.x += s.dir * s.speed * u * dt
            s.y += Noise.wander(clock * 0.15 + s.seed, seed: noiseSeed &+ 95) * 3 * u * dt
            let length = Double(s.count / 2 + 1) * s.spread * u
            if (s.dir > 0 && s.x - length > W + 8) || (s.dir < 0 && s.x + length < -8) {
                s.on = false
                s.timer = visitors.rng.range(40, 110)
            }
            return
        }
        s.timer -= dt
        guard s.timer <= 0 else { return }
        s.timer = visitors.rng.range(8, 20)
        let way = flyway
        guard way != 0, light > 0.2, rain < 0.4 else { return }
        s.on = true
        s.dir = way
        s.count = 5 + 2 * visitors.rng.int(0, 4)
        s.speed = visitors.rng.range(34, 52)
        s.spread = visitors.rng.range(8, 11)
        s.seed = visitors.rng.range(0, 100)
        s.y = groundY * visitors.rng.range(0.12, 0.34)
        s.x = way > 0 ? -12 : W + 12
    }

    func drawGeese(_ pen: WildflowersPen) {
        let s = visitors.skein
        guard s.on else { return }
        let c = ink(.goose)
        let beat = clock * 5
        for k in 0..<s.count {
            // The leader, then the two arms of the V trailing behind it.
            let j = Double((k + 1) / 2)
            let arm = k == 0 ? 0.0 : (k & 1 == 1 ? -1 : 1)
            let x = s.x - s.dir * j * s.spread * u
            let y = s.y + arm * j * 4.5 * u + sin(beat * 0.4 + Double(k)) * 0.8
            let flap = Int(beat + Double(k) * 1.7) & 3
            pen.glyph(flap < 2 ? 118 : 45, Int(x.rounded()) - 2, Int(y.rounded()) - 4, c)
        }
    }
}
