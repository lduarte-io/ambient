import Foundation

// What moves in the sky, drawn each frame over the cached town and only where the sky shows: the stars,
// the moon passing the great dome, the sun on its arc to set behind the domes, clouds.

extension RomeScene {
    @inline(__always) func isSky(_ x: Int, _ y: Int) -> Bool {
        x >= 0 && y >= 0 && x < layout.W && y < layout.H && skyMask[y * layout.W + x] != 0
    }

    func sunPosition() -> Vec2 {
        let L = layout
        let t = clamp(sunTrack, -0.05, 1.05)
        let x = Double(L.W) * 0.05 + (Double(L.domeX) - Double(L.domeR) * 0.3 - Double(L.W) * 0.05) * t
        let y = Double(L.skyBase) * (0.98 - (starlingSeason ? 0.62 : 0.86) * sin(.pi * clamp(t, 0, 1)))
        return Vec2(x, y)
    }

    func drawSky(_ c: ColorCanvas) {
        let L = layout
        // Stars, wheeling very slowly.
        if light.stars > 0.03 {
            let n = max(30, L.W * L.skyBase / 500)
            let span = L.W + 40
            for i in 0..<n {
                let h = RomeHash.u32(UInt32(i), L.seed)
                var x = Int(h % UInt32(span)) - Int(time * 0.05)
                x = ((x % span) + span) % span - 20
                let y = Int((h >> 12) % UInt32(max(1, L.skyBase + 10)))
                guard isSky(x, y) else { continue }
                let rate = 0.6 + Float(h >> 24 & 15) * 0.12
                let tw = 0.6 + 0.4 * sin(Float(time) * rate + Float(h & 63))
                let k = (0.35 + Float(h >> 8 & 7) / 10) * tw * light.stars
                if k > 0.05 { c.add(x, y, h & 1 == 0 ? RGB(255, 228, 196) : RGB(206, 222, 255), k) }
            }
        }
        drawMoon(c)
        drawSun(c)
    }

    func drawSun(_ c: ColorCanvas) {
        guard sunTrack > -0.03, sunTrack < 1.03, gloom < 0.7 else { return }
        let p = sunPosition()
        let r = max(3.0, 5.5 * layout.u)
        let cx = Int(p.x), cy = Int(p.y)
        let low = Float(abs(cos(.pi * clamp(sunTrack, 0, 1))))
        let veil = Float(1 - gloom / 0.7)
        // A dithered glow, wider as it sinks.
        let gr = Int(r * (2.2 + Double(low) * 2.6))
        for dy in -gr...gr {
            for dx in -gr...gr {
                let px = cx + dx, py = cy + dy
                guard isSky(px, py) else { continue }
                let d = (Double(dx * dx + dy * dy)).squareRoot()
                if d <= r {
                    c.plot(px, py, light.sun.mixed(.white, 0.35 * (1 - low)))
                } else if d < Double(gr) {
                    let k = Float(1 - (d - r) / (Double(gr) - r))
                    let bay = (RomeScene.bayer[(py & 3) * 4 + (px & 3)] + 0.5) / 16
                    if k * k * 1.1 > bay { c.add(px, py, light.sun, 0.16 * veil * (0.5 + low * 0.5)) }
                }
            }
        }
    }

    /// 0 as it rises (soon after dusk) … 1 as it sets towards morning.
    var moonTrack: Double {
        let h = hour < 12 ? hour + 24 : hour
        return (h - 20.6) / (29.2 - 20.6)
    }

    func drawMoon(_ c: ColorCanvas) {
        let m = moonTrack
        guard m > 0, m < 1, light.stars > 0.1 else { return }
        let L = layout
        let x = Double(L.W) * 0.18 + (Double(L.domeX) + Double(L.domeR) * 1.2 - Double(L.W) * 0.18) * m
        let y = Double(L.skyBase) * (0.86 - 0.66 * sin(.pi * m))
        let r = max(3.0, 4.6 * L.u)
        let cx = Int(x), cy = Int(y), ri = Int(r) + 1
        let bright = RGB(hex: 0xF4EFD8), crater = RGB(hex: 0xCFC8AC)
        let veil = Float(max(0, 1 - gloom * 1.2))
        for dy in -ri...ri {
            for dx in -ri...ri {
                let px = cx + dx, py = cy + dy
                let d2 = Double(dx * dx + dy * dy)
                guard d2 <= r * r, isSky(px, py) else { continue }
                let pit = RomeHash.cell(dx, dy, 77) % 7 == 0 && d2 < r * r * 0.6
                c.blend(px, py, pit ? crater : bright, veil)
            }
        }
        for dy in -ri * 2...ri * 2 {
            for dx in -ri * 2...ri * 2 where (dx + dy) & 1 == 0 {
                let d = (Double(dx * dx + dy * dy)).squareRoot()
                if d > r + 0.8, d < r + 4, isSky(cx + dx, cy + dy) {
                    c.add(cx + dx, cy + dy, RGB(150, 160, 205), Float(0.14 * (r + 4 - d) / 3.2) * veil)
                }
            }
        }
    }
}
