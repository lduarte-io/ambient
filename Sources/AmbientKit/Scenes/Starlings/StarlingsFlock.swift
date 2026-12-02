import Foundation

// How the flock is painted in colour. The birds are the 1-bit scene's (`sim.flock`), each still one to
// four pixels by the same rules as Plumage.swift there — a far bird a pixel, a middle one a head and a
// body, a near one with wings that beat, a banking bird showing its wings whatever its distance — but in
// ink laid over the sky: dark against a bright sky, pale against a dark one, each pixel only part-way to
// the ink so that where the flock folds over itself the tone deepens. The nearest birds' wings carry the
// starling's sheen, green on one bird and purple on the next. Every bird over the water is mirrored in it.
//
// COPIED from Scenes/Murmuration (that folder is not edited): the hawk's outline, from `Hawk.draw`, which
// paints a 1-bit `Canvas` only — here the same shape in a peregrine's colours.

extension Starlings {
    func paintFlock(into out: UnsafeMutablePointer<UInt32>) {
        let f = sim.flock
        let W = self.W, H = self.H
        let mat = land.mat
        let M = StarlingsLand.M.self
        let dark = palette[.bird].packed, pale = palette[.birdPale].packed
        let sheenA = RGB(hex: 0x1F6A50).mixed(palette[.bird], 0.3).packed
        let sheenB = RGB(hex: 0x5A3284).mixed(palette[.bird], 0.3).packed
        let near = -0.3 * sim.depth, far = 0.34 * sim.depth
        let waterY = land.waterY
        let tick = Int(time * 6)
        @inline(__always) func dot(_ x: Int, _ y: Int, _ ink: UInt32, _ a: UInt32) {
            guard x >= 0, x < W, y >= 0, y < H else { return }
            let i = y * W + x
            let p = out[i]
            out[i] = starlingLuma(p) > 44 ? starlingMix(p, ink, a) : starlingMix(p, pale, a * 5 / 8)
        }
        for i in 0..<f.count {
            let k = Int(party[i])
            guard partyShown[k] else { continue }
            let x = ifloor(f.sx[i] + partyDX[k]), y = ifloor(f.sy[i] + partyDY[k])
            switch f.state[i] {
            case Flock.perched, Flock.waiting:
                // Down in the reeds: the ones near the top of the bed show as specks among the heads.
                guard Int(f.wire[i]) < Wires.count, x >= 0, x < W else { continue }
                let yy = y + Int(starlingHash(i, 11) % 5) - 1
                guard yy >= 0, yy < H else { continue }
                let m = mat[yy * W + x]
                guard m >= M.reedDark, m <= M.reedLight else { continue }
                dot(x, yy, dark, 200)
                dot(x + Int(f.facing[i]) * 2 - 1, yy - 1, dark, 150)
            default:
                let landing = f.state[i] == Flock.landing
                // A bird going down into the reeds is hidden by them.
                if landing, x >= 0, x < W, y > land.bedTop[x] + 1 { continue }
                let z = f.pz[i]
                let bank = f.bank[i]
                let a: UInt32 = z < near ? 235 : (z < far ? 205 : 150)
                dot(x, y, dark, a)
                if y >= 0, y < waterY {
                    let yr = land.reflect(Double(y))
                    if yr < H {
                        let xr = x + rowDX[yr]
                        if xr >= 0, xr < W, mat[yr * W + xr] == M.water, starlingHash(xr >> 1, yr &+ tick) & 3 != 0 {
                            let q = yr * W + xr
                            let p = out[q]
                            out[q] = starlingLuma(p) > 40 ? starlingMix(p, dark, 130) : starlingMix(p, pale, 56)
                        }
                    }
                }
                let ux = f.vx[i], uy = f.vy[i], uz = f.vz[i]
                let flat2 = ux * ux + uy * uy
                let beat = sin(f.phase[i]) > 0.15
                if flat2 < 0.55 * uz * uz {
                    // Head-on: a dash, wingtips up on the beat.
                    if z < far || bank > 0.6 {
                        let dy = beat ? -1 : 0
                        dot(x - 1, y + dy, dark, a)
                        dot(x + 1, y + dy, dark, a)
                    }
                    continue
                }
                let inv = 1 / flat2.squareRoot()
                let hx = ux * inv, hy = uy * inv
                let bx = x - Int(hx.rounded()), by = y - Int(hy.rounded())
                if z < far || bank > 0.55 || landing { dot(bx, by, dark, a) }
                let wings = z < near ? (beat || bank > 0.5) : (z < far ? bank > 0.6 : bank > 0.85)
                if wings || (landing && beat) {
                    let wx = Int((-hy).rounded()), wy = Int(hx.rounded())
                    let ink = z < near ? (i & 1 == 0 ? sheenA : sheenB) : dark
                    dot(bx + wx, by + wy, ink, a * 7 / 8)
                    dot(bx - wx, by - wy, ink, a * 7 / 8)
                }
            }
        }
    }

    /// The hawk at the pointer: a peregrine seen from below — slate wings with dark tips, a cream breast
    /// barred dark, a dark hood, a yellow cere — inside a dark outline. The shape and its wingbeat are
    /// `Hawk.draw`'s.
    func paintHawk(into canvas: ColorCanvas) {
        let hk = sim.hawk
        guard hk.isAbout else { return }
        let s = max(1.2, unit * 1.15)
        let f = Vec2.angle(hk.heading), r = f.perpendicular
        let beat = 0.5 + 0.5 * cos(hk.flap)
        let span = 9.5 * (0.62 + 0.38 * beat)
        let sweep = 0.9 * (1 - beat)
        let dim = (1 - palette.light) * 0.72
        let night = RGB(hex: 0x0A1020)
        let outline = RGB(hex: 0x0C0C14).mixed(night, dim)
        let slate = RGB(hex: 0x66748E).mixed(night, dim), slateDark = RGB(hex: 0x424C64).mixed(night, dim)
        let tip = RGB(hex: 0x1E2230).mixed(night, dim)
        let cream = RGB(hex: 0xF2E6CA).mixed(night, dim), bar = RGB(hex: 0x5E4E4A).mixed(night, dim)
        let hood = RGB(hex: 0x1C2030).mixed(night, dim), cere = RGB(hex: 0xF0C840).mixed(night, dim)
        for pass in 0..<5 {
            let rim = pass < 4
            let shift = rim ? Vec2(pass == 0 ? -1 : pass == 1 ? 1 : 0, pass == 2 ? -1 : pass == 3 ? 1 : 0) : .zero
            let base = hk.position + shift
            @inline(__always) func at(_ along: Double, _ across: Double) -> Vec2 {
                base + f * (along * s) + r * (across * s)
            }
            // The tail, fanned, with its dark band.
            var a = -1.7
            while a <= 1.71 {
                canvas.line(from: at(-2.6, a * 0.25), to: at(-5.6, a), rim ? outline : slateDark)
                a += 0.55
            }
            if !rim { canvas.line(from: at(-5.1, -1.4), to: at(-5.1, 1.4), tip) }
            // The wings: lines from leading edge to trailing edge, root to tip.
            var side = -1.0
            while side <= 1 {
                let steps = max(4, Int(span * s * 1.2))
                for k in 0...steps {
                    let u = Double(k) / Double(steps)
                    let across = side * (0.5 + (span - 0.5) * u)
                    let lead = u < 0.5 ? 1.5 - 0.2 * u : 1.4 - (2.0 + sweep) * (u - 0.5) * 2
                    let trail = u < 0.55 ? -1.6 - 0.4 * u : -1.82 + (1.82 - 0.4 - sweep) * (u - 0.55) / 0.45
                    let ink = rim ? outline : (u > 0.8 ? tip : (k % 3 == 0 ? slateDark : slate))
                    canvas.line(from: at(lead, across), to: at(min(lead, trail), across), ink)
                }
                side += 2
            }
            if rim {
                canvas.line(from: at(-3.0, -0.45), to: at(3.0, -0.45), outline)
                canvas.line(from: at(-3.0, 0.45), to: at(3.0, 0.45), outline)
                canvas.line(from: at(3.0, 0), to: at(4.0, 0), outline)
            } else {
                // The breast, barred: a stroke across the body at every pixel along it, cream and bar by turns.
                var along = -3.0
                var n = 0
                while along <= 2.3 {
                    canvas.line(from: at(along, -0.5), to: at(along, 0.5), n % 2 == 0 ? cream : bar)
                    along += 1 / s
                    n += 1
                }
                canvas.line(from: at(2.4, -0.45), to: at(4.0, 0), hood)
                canvas.line(from: at(2.4, 0.45), to: at(4.0, 0), hood)
                canvas.line(from: at(2.4, 0), to: at(3.7, 0), hood)
                let beak = at(4.1, 0)
                canvas.plot(ifloor(beak.x), ifloor(beak.y), cere)
            }
        }
    }
}
