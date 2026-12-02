import Foundation

// What is in the air over the bed, a glyph each: a seed drifting off a seed head on the wind (it sows
// itself where it lands), a seed set down by a click (it drops straight, and always finds a place), a
// petal from a picked bloom, a leaf let go in autumn (it tumbles, changing glyph, and lies on the soil a
// while). The list is bounded: when it is full, something already lying on the ground makes room — and a
// planted seed still in the air is never the thing that goes; at the very worst the oldest of them lands
// at once.

struct WildflowersMote {
    enum Kind: UInt8 { case seed, sown, petal, leaf }
    var x: Float = 0, y: Float = 0, vx: Float = 0, vy: Float = 0
    var glyph: UInt8 = 46
    var ink = WildflowersInk.seedTan
    var kind = Kind.seed
    var resting = false
    /// Resting: seconds left before it is gone.
    var life: Float = 0
    var phase: Float = 0
    var species: UInt8 = 0
    var vigor: Float = 1
}

extension Wildflowers {
    static let tumble: [UInt8] = Array("{}<>v".utf8)

    func spawnMote(kind: Mote.Kind, x: Double, y: Double, glyph: UInt8, ink: Ink, species: Int, vigor: Double,
                   kick: Double = 0) {
        var i = moteCount
        if moteCount >= Wildflowers.maxMotes {
            i = roomForMote()
        } else {
            moteCount += 1
        }
        var m = Mote()
        m.x = Float(x)
        m.y = Float(y)
        m.glyph = glyph
        m.ink = ink
        m.kind = kind
        m.species = UInt8(clamp(species, 0, 255))
        m.vigor = Float(vigor)
        m.phase = Float(rng.range(0, 6.28))
        switch kind {
        case .seed:
            m.vx = Float(rng.range(-6, 6))
            m.vy = Float(rng.range(-9, -2))
        case .sown:
            m.vy = 12
        case .petal:
            m.vx = Float(rng.range(-1, 1) * kick)
            m.vy = Float(rng.range(-1, 0.2) * kick)
        case .leaf:
            m.vx = Float(rng.range(-5, 5))
        }
        motes[i] = m
    }

    /// The list is full: the thing nearest gone on the ground goes; failing that, something falling that
    /// is not a planted seed; failing that, the oldest planted seed lands this instant.
    func roomForMote() -> Int {
        var best = -1
        var least = Float.infinity
        for k in 0..<moteCount where motes[k].resting && motes[k].life < least {
            least = motes[k].life
            best = k
        }
        if best >= 0 { return best }
        for k in 0..<moteCount where motes[k].kind != .sown { return k }
        let oldest = motes[0]
        motes[0].resting = true
        motes[0].life = 0
        land(oldest)
        return 0
    }

    /// The soil's surface under `x` (the top of the snow, when it lies), in pixels.
    @inline(__always)
    func surfaceY(_ x: Double) -> Double {
        let c = clamp(Int((x - Double(ox)) / Double(Wildflowers.cw)), 0, cols - 1)
        return groundY - driftRows(c) * Double(Wildflowers.ch)
    }

    /// A seed reaches the soil.
    func land(_ m: Mote) {
        switch m.kind {
        case .sown: sow(Int(m.species), x: Double(m.x) + 2, vigor: Double(m.vigor), when: .now, planted: true)
        case .seed: sowNatural(Int(m.species), x: Double(m.x) + 2, vigor: Double(m.vigor))
        default: break
        }
    }

    func stepMotes(_ dt: Double) {
        let f = Float(dt)
        var i = 0
        while i < moteCount {
            var m = motes[i]
            if m.resting {
                m.life -= f
                if m.life <= 0 {
                    moteCount -= 1
                    motes[i] = motes[moteCount]
                    continue
                }
                motes[i] = m
                i += 1
                continue
            }
            let w = Float(wind(Double(m.x)))
            m.phase += f * 2.6
            switch m.kind {
            case .seed:
                // Light as down: it rides the wind and sinks slowly.
                m.vy += (12 + sin(m.phase * 0.8) * 5 - m.vy) * min(1, f * 1.4)
                m.vx += (w * 2.2 + sin(m.phase) * 8 - m.vx) * min(1, f * 1.1)
            case .sown:
                m.vy = min(m.vy + 300 * f, 190)
                m.vx += (w * 0.4 - m.vx) * min(1, f * 2)
            case .petal:
                m.vy += (15 + sin(m.phase * 1.3) * 5 - m.vy) * min(1, f * 2.4)
                m.vx += (w * 1.6 + sin(m.phase) * 10 - m.vx) * min(1, f * 1.4)
            case .leaf:
                m.vy += (19 + sin(m.phase * 1.1) * 6 - m.vy) * min(1, f * 2.2)
                m.vx += (w * 2.0 + sin(m.phase) * 13 - m.vx) * min(1, f * 1.2)
                if Int(m.phase * 0.8) != Int((m.phase - f * 2.6) * 0.8) {
                    m.glyph = Wildflowers.tumble[Int(wildflowersHash(Int(m.phase * 50), i) % 5)]
                }
            }
            m.x += m.vx * f
            m.y += m.vy * f
            if m.x < -12 || m.x > Float(W) + 12 {
                // Blown clear of the bed. A planted seed is carried back to its edge instead.
                if m.kind == .sown {
                    m.x = clamp(m.x, 0, Float(max(1, W - 6)))
                } else {
                    moteCount -= 1
                    motes[i] = motes[moteCount]
                    continue
                }
            }
            let floor = Float(surfaceY(Double(m.x) + 2))
            if m.y + 7 >= floor {
                motes[i] = m
                land(m)
                m.resting = true
                m.y = floor - 7 + Float(rng.range(-1, 1.5))
                m.vx = 0
                m.vy = 0
                switch m.kind {
                case .sown: m.life = 3; m.glyph = 46
                case .seed: m.life = Float(rng.range(4, 10)); m.glyph = 46
                case .petal: m.life = Float(rng.range(10, 24))
                case .leaf: m.life = Float(rng.range(40, 95))
                }
            }
            motes[i] = m
            i += 1
        }
    }
}
