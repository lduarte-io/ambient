import Foundation

// What a starling looks like at this size: one to four pixels. Near birds are a head, a body and two wing
// pixels that beat; middle-distance birds a head and a body; far ones a single pixel. A bird that is
// turning hard shows its wings whatever its distance, so a swerve running through the flock is a flash
// of brightness travelling across it — the thing a real murmuration does. A bird flying straight at the
// viewer (or away) is a short dash whose ends flick up. On the wire it is a small hunched shape; in the
// copse it is out of sight, and the land hides any bird going down behind it.
//
// Everything drawn over the glow — the wires, the birds, the hawk — first gets a one-pixel dark rim cut
// into the glow, so it reads as cleanly there as against the dark sky (and the glow's dither never runs
// into it).

extension Murmuration {
    public func draw(into canvas: Canvas) {
        if skyAt != time {
            sky.update(time: time)
            skyAt = time
        }
        sky.draw(into: canvas)
        // The rims first, then the light, so no rim ever cuts into another thing's light.
        wires.draw(into: canvas, rim: true)
        let f = flock
        let glowTop = Double(sky.bandTop - 2)
        for i in 0..<f.count where f.sy[i] >= glowTop { drawBird(i, into: canvas, rim: true) }
        if hawk.isAbout, hawk.position.y >= glowTop - 12 * unit { hawk.draw(into: canvas, unit: unit, rim: true) }
        wires.draw(into: canvas, rim: false)
        for i in 0..<f.count { drawBird(i, into: canvas, rim: false) }
        hawk.draw(into: canvas, unit: unit, rim: false)
    }

    /// One bird: its light (`rim` false), or the dark rim around where its light will go.
    @inline(__always)
    func drawBird(_ i: Int, into canvas: Canvas, rim: Bool) {
        let f = flock
        let land = sky.landTop
        let wMax = size.width - 1, hMax = size.height - 1
        // A bird pixel, unless the land is in front of it (birds pour down into the copse behind it).
        @inline(__always) func dot(_ x: Int, _ y: Int) {
            guard x >= 0, x <= wMax, y >= 0, y <= hMax, y < land[x] else { return }
            if rim {
                canvas.plot(x - 1, y, 0); canvas.plot(x + 1, y, 0)
                canvas.plot(x, y - 1, 0); canvas.plot(x, y + 1, 0)
            } else {
                canvas.plot(x, y, 1)
            }
        }
        let x = ifloor(f.sx[i]), y = ifloor(f.sy[i])
        switch f.state[i] {
        case Flock.perched, Flock.waiting:
            // Sitting: two wide, two tall, a head to one side; `sy` is the middle of the body.
            guard Int(f.wire[i]) < Wires.count else { return }
            let x0 = x - 1, top = y - 1
            dot(x0, top); dot(x0 + 1, top)
            dot(x0, top + 1); dot(x0 + 1, top + 1)
            dot(x0 + Int(f.facing[i]), top - 1)
        default:
            let near = -0.3 * depth, far = 0.34 * depth
            let ux = f.vx[i], uy = f.vy[i], uz = f.vz[i]
            let flat2 = ux * ux + uy * uy
            let z = f.pz[i]
            let bank = f.bank[i]
            let beat = sin(f.phase[i]) > 0.15
            let landing = f.state[i] == Flock.landing
            dot(x, y)
            if flat2 < 0.55 * uz * uz {
                // Head-on: a dash, wingtips up on the beat.
                if z < far || bank > 0.6 {
                    let dy = beat ? -1 : 0
                    dot(x - 1, y + dy)
                    dot(x + 1, y + dy)
                }
                return
            }
            let inv = 1 / flat2.squareRoot()
            let hx = ux * inv, hy = uy * inv
            let bx = x - Int(hx.rounded()), by = y - Int(hy.rounded())
            if z < far || bank > 0.55 || landing { dot(bx, by) }
            let wings = z < near ? (beat || bank > 0.5) : (z < far ? bank > 0.6 : bank > 0.85)
            if wings || (landing && beat) {
                let wx = Int((-hy).rounded()), wy = Int(hx.rounded())
                dot(bx + wx, by + wy)
                dot(bx - wx, by - wy)
            }
        }
    }
}
