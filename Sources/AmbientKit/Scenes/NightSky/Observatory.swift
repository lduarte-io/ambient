import Foundation

// The observatory on the ridge: a drum and a dome with a slit. The dome turns — it slews to a new part
// of the sky every minute or two, then tracks it slowly — and its shutter opens and closes: shut while
// cloud covers the sky, and now and then for a rest. A window lights and goes dark; now and then a guide
// laser goes up from the open slit.
//
// The pointer is an OVERLAY on the night's own dome: the dome turns to look where the pointer goes and
// turns back when it leaves, while the dome the night would have had keeps its own schedule underneath,
// so playing with the pointer never changes the night itself.

extension NightSky {
    struct Observatory {
        /// Where the night's dome points: 0 faces us, +π/2 the right limb, ±π away from us.
        var azimuth: Double
        var target: Double
        var dwellLeft: Double
        var windowLit: Bool
        var windowLeft: Double
        /// Seconds of laser left, and how long it has been on.
        var laserLeft = 0.0
        var laserAge = 0.0
        var nextLaser: Double
        /// The shutter: 0 shut … 1 open, and whether it is opening.
        var slit = 1.0
        var opening = true
        /// Seconds of rest left with the shutter shut (0 when not resting), and until the next rest.
        var restLeft = 0.0
        var nextRest: Double

        /// The door: 0 shut … 1 open, seconds it stays open, and until it next opens.
        var door = 0.0
        var doorLeft = 0.0
        var nextDoor: Double

        /// The pointer's pull: how far it has the dome (0…1, eased when shown) and where it points.
        var look = 0.0
        var lookAzimuth = 0.0
        /// A laser a click on the dome sent up, apart from the night's own.
        var wishLaserLeft = 0.0
        var wishLaserAge = 0.0

        let radius: Double
        let drumHeight: Int

        init(unit: Double, rng: inout SplitMix64) {
            radius = (15 * unit).rounded()
            drumHeight = Int((10 * unit).rounded())
            azimuth = rng.range(-1.1, 1.1)
            target = azimuth
            dwellLeft = rng.range(20, 60)
            windowLit = rng.chance(0.6)
            windowLeft = rng.range(40, 160)
            nextLaser = rng.range(240, 700)
            nextRest = rng.range(500, 1300)
            nextDoor = rng.range(60, 300)
        }

        /// The lamplight from the open door, for the land: where it falls from (canvas pixels) and how
        /// strong it is; nil while the door is shut.
        func lamp(foot: (x: Int, y: Int)) -> (x: Int, y: Int, strength: Float)? {
            guard door > 0.02 else { return nil }
            let half = Int(radius) - 2
            return (foot.x + half / 3 + 1, foot.y + 1, Float(door))
        }

        /// Where the dome points on screen: the night's dome, pulled round toward the pointer.
        var shownAzimuth: Double {
            let w = smoothstep(0, 1, look)
            return w > 0 ? azimuth + w * angleDelta(from: azimuth, to: lookAzimuth) : azimuth
        }

        /// `lookAt` is where the pointer would have the slit face (nil: no pointer). `overcast` 0…1 is how
        /// much cloud is over the sky now.
        mutating func update(dt: Double, rng: inout SplitMix64, lookAt: Double?, tracking: Double, overcast: Double) {
            // The night's dome.
            dwellLeft -= dt
            if dwellLeft <= 0 {
                dwellLeft = rng.range(45, 130)
                // Mostly somewhere we can see the slit; now and then it looks away over the hill.
                target = rng.chance(0.8) ? rng.range(-1.3, 1.3) : rng.range(1.9, 4.4)
            } else if slit > 0.5 {
                target -= tracking * dt
            }
            let gap = angleDelta(from: azimuth, to: target)
            azimuth += clamp(gap * approach(dt, 0.9), -0.55 * dt, 0.55 * dt)
            azimuth = NightSky.wrapAngle(azimuth)

            // The shutter: shut under heavy cloud and for a rest now and then; open otherwise.
            if restLeft > 0 {
                restLeft -= dt
            } else {
                nextRest -= dt
                if nextRest <= 0 {
                    nextRest = rng.range(700, 1600)
                    restLeft = rng.range(35, 90)
                }
            }
            opening = restLeft <= 0 && overcast < (opening ? 0.72 : 0.5)
            slit = clamp(slit + (opening ? dt : -dt) / 7, 0, 1)

            windowLeft -= dt
            if windowLeft <= 0 {
                windowLit.toggle()
                windowLeft = windowLit ? rng.range(50, 190) : rng.range(30, 120)
            }
            // While someone is in, now and then the door stands open a while and the lamp shows.
            if doorLeft > 0 {
                doorLeft -= dt
            } else if windowLit {
                nextDoor -= dt
                if nextDoor <= 0 {
                    nextDoor = rng.range(180, 480)
                    doorLeft = rng.range(14, 40)
                }
            }
            door = clamp(door + (doorLeft > 0 ? dt : -dt) / 1.6, 0, 1)
            if laserLeft > 0 {
                laserLeft -= dt
                laserAge += dt
                if slit < 0.6 { laserLeft = min(laserLeft, 1.2) }
            } else {
                nextLaser -= dt
                if nextLaser <= 0 {
                    nextLaser = rng.range(420, 900)
                    if slit > 0.9 {
                        laserAge = 0
                        laserLeft = rng.range(18, 34)
                    }
                }
            }

            // The pointer's overlay.
            if let lookAt {
                if look <= 0 { lookAzimuth = azimuth }
                let g = angleDelta(from: lookAzimuth, to: lookAt)
                lookAzimuth = NightSky.wrapAngle(lookAzimuth + clamp(g * approach(dt, 0.5), -0.9 * dt, 0.9 * dt))
                look = min(1, look + dt / 1.2)
            } else {
                look = max(0, look - dt / 2.5)
            }
            if wishLaserLeft > 0 {
                wishLaserLeft -= dt
                wishLaserAge += dt
            }
        }

        /// A click on the dome: the shutter-side laser goes up for a while (only while the slit is open).
        mutating func wishLaser(for seconds: Double) {
            guard slit > 0.3 else { return }
            if wishLaserLeft <= 0 { wishLaserAge = 0 }
            wishLaserLeft = max(wishLaserLeft, seconds)
        }

        /// Is the slit on the side of the dome we can see?
        var slitShows: Bool { cos(shownAzimuth) > -0.12 }

        /// How much laser shows now, 0…1.
        var laserShown: Float {
            var f = 0.0
            if laserLeft > 0 { f = min(1, laserAge / 0.6) * min(1, laserLeft / 1.2) }
            if wishLaserLeft > 0 { f = max(f, min(1, wishLaserAge / 0.4) * min(1, wishLaserLeft / 1.2)) }
            return Float(f * smoothstep(0.3, 0.9, slit))
        }

        /// Draws the building standing on `foot` (canvas pixels: the middle of its base, on the ground).
        func draw(into canvas: Canvas, foot: (x: Int, y: Int), land: Land, shift: (x: Int, y: Int), moon: Moon, unit: Double) {
            let r = radius
            let cx = Double(foot.x) + 0.5
            let domeBase = foot.y - drumHeight
            let cy = Double(domeBase)
            let m = Float(moon.light)
            // Light toward the moon, pulled well round to our side so the face we see takes some of it.
            var l = (Float(0), Float(-0.5), Float(0.86))
            if m > 0 {
                let d = Vec2(moon.position.x - cx, moon.position.y - cy)
                let len = max(1, d.length)
                let v = (Float(d.x / len), Float(d.y / len), Float(0.62))
                let n = 1 / (v.0 * v.0 + v.1 * v.1 + v.2 * v.2).squareRoot()
                l = (v.0 * n, v.1 * n, v.2 * n)
            }
            let az = shownAzimuth
            let sinA = sin(az), cosA = cos(az)
            let ri = Int(r)

            // The laser first, so the dome hides its foot.
            let laser = laserShown
            if laser > 0, slitShows || cos(az) > -0.6 {
                let from = Vec2(cx + sinA * r * 0.6, cy - r * 0.78)
                let dir = Vec2(sinA * 0.62, -1).normalized
                let steps = Int(Double(canvas.height) * 1.2)
                for k in 0..<steps {
                    let p = from + dir * Double(k)
                    if p.y < 0 { break }
                    canvas.plot(p, laser * (0.75 - 0.5 * Float(k) / Float(steps)), .lighten)
                }
            }

            // The dome: a crisp outline (solid where the moon catches it, dotted in shadow), a little
            // shading inside, and the slit — a dark gap between two bright rails, running up a meridian
            // from the drum over the top, so it slides across the face as the dome turns. Shut, it is a
            // seam.
            let r2 = r * r
            let bright = m > 0.08
            let open = slit
            let rail = max(1, 2.0 * unit * abs(cosA)) * open
            let lamp: Float = windowLit ? 0.11 : 0
            for py in (domeBase - ri - 1)..<domeBase {
                let dy = Double(py) + 0.5 - cy
                for px in (foot.x - ri - 1)...(foot.x + ri + 1) {
                    let dx = Double(px) + 0.5 - cx
                    let d2 = dx * dx + dy * dy
                    guard d2 <= r2 else { continue }
                    let edge = (dx - 1) * (dx - 1) + dy * dy > r2 || (dx + 1) * (dx + 1) + dy * dy > r2
                        || dx * dx + (dy - 1) * (dy - 1) > r2
                    let nz = ((r2 - d2) / r2).squareRoot()
                    let facing = max(0, Float(dx / r) * l.0 + Float(dy / r) * l.1 + Float(nz) * l.2)
                    var light = 0.025 + m * (0.04 + 0.5 * facing * facing)
                    if edge {
                        let toward = Float(dx / r) * l.0 + Float(dy / r) * l.1
                        // Moonlight picks the limb out where it faces the moon; in shadow the outline is sparse.
                        light = bright && toward > -0.15 ? 0.35 + 0.45 * min(1, m * 2) : 0.28
                    } else if py == domeBase - 1 {
                        light = max(light, 0.22)
                    }
                    if slitShows || dy < -r * 0.8 {
                        let off = abs(dx - sinA * (r2 - dy * dy).squareRoot())
                        if open < 0.12 {
                            if off < 0.5 { light = edge ? light : 0 }
                        } else if off < rail {
                            // Inside the open slit: dark, or the lamp's faint light on the telescope.
                            light = lamp
                        } else if off < rail + 1 {
                            light = 1
                        }
                    }
                    set(canvas, px, py, light, land, shift)
                }
            }
            // The drum: a shadow line under the dome, lit sides, a door and a window.
            let half = ri - 2
            let windowX = foot.x - half / 2 - 1, doorX = foot.x + half / 3
            for py in domeBase...foot.y {
                for px in (foot.x - half)...(foot.x + half) {
                    let nx = Float(Double(px - foot.x) / Double(half + 1))
                    let nz = (1 - nx * nx).squareRoot()
                    let facing = max(0, nx * l.0 + nz * l.2)
                    var light = 0.025 + m * (0.04 + 0.4 * facing * facing)
                    if py == domeBase { light = 0 }
                    if abs(px - foot.x) == half { light = bright && nx * l.0 > -0.1 ? 0.35 + 0.45 * min(1, m * 2) : 0.26 }
                    if px >= doorX, px <= doorX + 2, py >= foot.y - 4 {
                        // The doorway: dark, or the lamp behind it as the door swings open.
                        let open = Int((door * 3).rounded())
                        light = py == foot.y - 4 ? 0.3 : (px - doorX < open ? 1 : 0)
                    }
                    if windowLit, px >= windowX, px <= windowX + 1, py >= domeBase + 2, py <= domeBase + 3 { light = 1 }
                    set(canvas, px, py, light, land, shift)
                }
            }
        }

        @inline(__always)
        private func set(_ canvas: Canvas, _ x: Int, _ y: Int, _ light: Float, _ land: Land, _ shift: (x: Int, y: Int)) {
            canvas.plot(x, y, light > land.threshold(x - shift.x, y - shift.y) ? 1 : 0)
        }
    }

    /// An angle brought back into (-π, π].
    static func wrapAngle(_ a: Double) -> Double {
        var v = a.truncatingRemainder(dividingBy: 2 * .pi)
        if v > .pi { v -= 2 * .pi } else if v <= -.pi { v += 2 * .pi }
        return v
    }
}
