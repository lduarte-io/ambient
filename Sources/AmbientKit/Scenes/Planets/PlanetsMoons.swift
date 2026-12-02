import Foundation

// The giant's moons: an icy lilac-white one on a wide orbit that passes behind the top of the giant and in
// front of its lower face, and a small ember-orange one close in that crosses the face every minute. Each
// is a little lit sphere (the same sun as the giant, so they wax and wane as they go round), turning to
// keep one face to the giant, with its own craters or dark spots; each casts a round shadow on the bands
// as it crosses, and goes dark and coppery when it passes through the giant's own shadow.

final class PlanetsMoon {
    enum Kind { case ice, ember }

    let kind: Kind
    /// Orbit radius and the moon's radius, in canvas pixels.
    let orbit: Double
    let radius: Double
    /// Seconds a turn.
    let period: Double
    /// How far above its orbit plane we look (radians).
    let opening: Double
    /// Where it is round its orbit (radians; it goes round prograde, the angle falling).
    var angle: Double
    /// The surface: 32 × 16 (longitude × latitude), 1 where a crater or spot is.
    let surface: [UInt8]

    init(kind: Kind, orbit: Double, radius: Double, period: Double, opening: Double, angle: Double, seed: UInt64) {
        self.kind = kind
        self.orbit = orbit
        self.radius = max(1.2, radius)
        self.period = period
        self.opening = opening
        self.angle = angle
        var s = [UInt8](repeating: 0, count: 32 * 16)
        var dice = PlanetsDice(seed: seed)
        let spots = kind == .ice ? 9 : 6
        for _ in 0..<spots {
            let cx = dice.range(0, 32), cy = dice.range(2, 14), r = dice.range(1.1, kind == .ice ? 2.6 : 3.2)
            for y in 0..<16 {
                for x in 0..<32 {
                    var dx = Double(x) + 0.5 - cx
                    if dx > 16 { dx -= 32 } else if dx < -16 { dx += 32 }
                    let dy = Double(y) + 0.5 - cy
                    if dx * dx + dy * dy < r * r { s[y * 32 + x] = 1 }
                }
            }
        }
        surface = s
    }

    func update(dt: Double) {
        angle -= 2 * Double.pi * dt / period
        if angle < 0 { angle += 2 * Double.pi }
    }

    /// Where it is, in the roll frame, in canvas pixels (z toward the viewer).
    var position: PlanetsVec3 {
        PlanetsVec3(orbit * cos(angle), -orbit * sin(angle) * sin(opening), orbit * sin(angle) * cos(opening))
    }

    /// In front of the giant's centre (drawn over it) or behind.
    var isNear: Bool { sin(angle) > 0 }

    /// Its ramp: night, dark, mid, lit, highlight.
    static let iceRamp: [UInt8] = [PlanetsInk.night1, PlanetsInk.iceDark, PlanetsInk.iceMid, PlanetsInk.iceLit, PlanetsInk.white]
    static let emberRamp: [UInt8] = [PlanetsInk.night0, PlanetsInk.emberDark, PlanetsInk.emberMid, PlanetsInk.emberLit, PlanetsInk.gold]

    /// Paint the moon: lit by `light` (roll frame), eclipsed where the giant's shadow falls.
    func draw(into c: PlanetsCanvas, giant: PlanetsGiant) {
        let P = position
        let centre = giant.toScreen(P.x, P.y)
        let L = giant.light
        let R = giant.radius
        let ramp = kind == .ice ? Self.iceRamp : Self.emberRamp
        let rho = radius
        let x0 = ifloor(centre.x - rho - 1), x1 = ifloor(centre.x + rho + 1)
        let y0 = ifloor(centre.y - rho - 1), y1 = ifloor(centre.y + rho + 1)
        guard x1 >= 0, y1 >= 0, x0 < c.width, y0 < c.height else { return }
        // Tidally locked: the same face to the giant, so it turns as it goes round.
        let spin = -angle / (2 * Double.pi) * 32
        let r2 = rho * rho
        for y in max(0, y0)...min(c.height - 1, y1) {
            for x in max(0, x0)...min(c.width - 1, x1) {
                let dx = Double(x) + 0.5 - centre.x, dy = Double(y) + 0.5 - centre.y
                guard dx * dx + dy * dy <= r2 else { continue }
                // Into the roll frame.
                let X = (dx * giant.cosRoll - dy * giant.sinRoll) / rho
                let Y = -(dx * giant.sinRoll + dy * giant.cosRoll) / rho
                let Z = max(0, 1 - X * X - Y * Y).squareRoot()
                var lam = X * L.x + Y * L.y + Z * L.z
                lam *= 0.75 + 0.25 * Z
                // In the giant's shadow?
                let qx = (P.x + X * rho) / R, qy = (P.y + Y * rho) / R, qz = (P.z + Z * rho) / R
                let ql = qx * L.x + qy * L.y + qz * L.z
                let eclipsed = ql < 0 && qx * qx + qy * qy + qz * qz - ql * ql < 1
                var lv = Int(PlanetsGiant.level(lam, dither: PlanetsDither.at(x, y)))
                // The surface: craters a step darker.
                let lon = atan2(X, Z) / Double.pi * 16 + 16 + spin
                let lat = (asin(clamp(Y, -1, 1)) / Double.pi + 0.5) * 16
                let sx = ((Int(lon.rounded(.down)) % 32) + 32) % 32
                let sy = clamp(Int(lat.rounded(.down)), 0, 15)
                if surface[sy * 32 + sx] != 0, lv > 1 { lv -= 1 }
                if eclipsed {
                    c.plot(x, y, lv >= 2 ? (kind == .ice ? PlanetsInk.duskViolet : PlanetsInk.duskPlum) : ramp[0])
                } else {
                    c.plot(x, y, ramp[lv])
                }
            }
        }
    }

    /// Where its shadow falls on the giant's face this frame, if it does (screen centre and radius).
    func shadow(on giant: PlanetsGiant) -> (Vec2, Double)? {
        let R = giant.radius
        let p = position
        let M = PlanetsVec3(p.x / R, p.y / R, p.z / R)
        let L = giant.light
        let ml = M.dot(L)
        guard ml > 0 else { return nil }
        let disc = ml * ml - M.dot(M) + 1
        guard disc > 0 else { return nil }
        let t = ml - disc.squareRoot()
        guard t > 0 else { return nil }
        let S = M - L * t
        guard S.z > 0 else { return nil }
        return (giant.toScreen(S.x * R, S.y * R), radius * 0.92)
    }
}
