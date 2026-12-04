import Foundation

// How the starlings fly. `steer` is the neighbour pass (about once a frame): for every bird aloft it
// sums the pulls on it into one acceleration. `integrate` moves everything by that, every step, and runs
// the birds that are not flocking: the ones coming in to the wire, sitting on it, or about to leave it.

extension Murmuration {
    func steer(_ sdt: Double) {
        let f = flock
        let n = f.count
        let px = f.px, py = f.py, pz = f.pz, vx = f.vx, vy = f.vy, vz = f.vz
        let sx = f.sx, sy = f.sy, st = f.state
        f.buildGrid()

        // Fronts of the travelling frights.
        for k in pulses.indices {
            pulses[k].previous = pulses[k].front
            pulses[k].front += pulses[k].speed * sdt
        }
        pulses.removeAll { $0.previous > $0.reach }
        let pulseCount = pulses.count

        let t = time
        let shape = bodyShape()
        let v0 = cruise, aMax = maxAccel
        let rSep = separation, rSep2 = rSep * rSep
        let kSep = 120 * unit
        // Each bird's pull to its place in the body, and to the body's own motion there.
        let kPlace = 1.5, kMatch = 2.2
        let settling = mood != .aloft
        let xMin = 0.03 * w, xMax = 0.97 * w, yMin = 0.06 * h
        let yMax = settling ? wires.top - 5 * unit : wires.top - 14 * unit
        let kWall = 2.6
        let zLimit = depth
        let hawkAbout = hawk.isAbout
        let hx = hawk.position.x, hy = hawk.position.y
        let fear = fearRadius, fear2 = fear * fear
        let bubble = 0.8 * fearRadius
        let vcx = 0.5 * w, vcy = 0.5 * h, foc = focal
        let gw = f.gw, gh = f.gh, cellStart = f.cellStart
        let gridX = f.gridX, gridY = f.gridY, gridZ = f.gridZ, near = f.near
        let bankBlend = approach(sdt, 0.16)

        var sumX = 0.0, sumY = 0.0, aloft = 0
        for i in 0..<n where st[i] == Flock.aloft {
            let x = px[i], y = py[i], z = pz[i], ux = vx[i], uy = vy[i], uz = vz[i]
            let bx = sx[i], by = sy[i]
            sumX += bx; sumY += by; aloft += 1
            var ax = 0.0, ay = 0.0, az = 0.0

            // Frights: a pulse reaching this bird, the hawk near it.
            var k = 0
            while k < pulseCount {
                let p = pulses[k]
                k += 1
                let dx = bx - p.origin.x, dy = by - p.origin.y
                let d = (dx * dx + dy * dy).squareRoot()
                guard d <= p.front, d > p.previous || p.previous == 0, d < p.reach else { continue }
                let near = 1 - d / p.reach
                switch p.kind {
                case .burst:
                    if d > 1e-3 { f.fleeX[i] = dx / d; f.fleeY[i] = dy / d } else { f.fleeX[i] = 0; f.fleeY[i] = -1 }
                    f.panic[i] = max(f.panic[i], 0.25 + 0.5 * near)
                case .turn:
                    f.fleeX[i] = p.direction.x; f.fleeY[i] = p.direction.y
                    f.panic[i] = max(f.panic[i], 0.25 + 0.3 * near)
                }
            }
            // The fright, summed apart from the rest: what the bird is getting away from.
            var gx = 0.0, gy = 0.0, gz = 0.0
            if hawkAbout {
                let dx = bx - hx, dy = by - hy
                let d2 = dx * dx + dy * dy
                if d2 < fear2 {
                    let d = max(1e-3, d2.squareRoot())
                    let near = 1 - d / fear
                    let push = 3.4 * aMax * near
                    gx += dx / d * push
                    gy += dy / d * push
                    gz += ((i & 1) == 0 ? 1 : -1) * 0.25 * aMax * near
                    let scare = 0.2 + 0.5 * near
                    if scare > f.panic[i] {
                        f.panic[i] = scare
                        f.fleeX[i] = dx / d; f.fleeY[i] = dy / d
                    }
                }
            }
            let fright = min(1, f.panic[i] * 2.2)
            if fright > 0 {
                // Bolting, but never out of the picture: near an edge the part of the bolt toward it fades.
                var fx = f.fleeX[i], fy = f.fleeY[i]
                if fx < 0 { fx *= smoothstep(xMin, xMin + 0.12 * w, bx) } else { fx *= smoothstep(xMax, xMax - 0.12 * w, bx) }
                if fy < 0 { fy *= smoothstep(yMin, yMin + 0.12 * h, by) } else { fy *= smoothstep(yMax, yMax - 0.1 * h, by) }
                gx += fx * 2.3 * aMax * fright
                gy += fy * 2.3 * aMax * fright
            }
            // A bird cannot back away: a fright from ahead turns it aside instead, as hard as it would
            // have braked, and only a fright from behind hurries it on.
            let speed = max(1e-6, (ux * ux + uy * uy + uz * uz).squareRoot())
            let ix = ux / speed, iy = uy / speed, iz = uz / speed
            let gAlong = gx * ix + gy * iy + gz * iz
            if gAlong < 0 {
                var sx0 = gx - gAlong * ix, sy0 = gy - gAlong * iy, sz0 = gz - gAlong * iz
                var sl = (sx0 * sx0 + sy0 * sy0 + sz0 * sz0).squareRoot()
                if sl < 1e-6 * aMax {
                    // Dead ahead: aside on the picture, whichever way this bird favours.
                    let side: Double = (i & 2) == 0 ? 1 : -1
                    sx0 = -iy * side; sy0 = ix * side; sz0 = 0
                    sl = max(1e-6, (sx0 * sx0 + sy0 * sy0).squareRoot())
                }
                let k = -gAlong / sl
                gx = sx0 + sx0 * k; gy = sy0 + sy0 * k; gz = sz0 + sz0 * k
            }
            ax += gx; ay += gy; az += gz

            // The body: fly toward this bird's place in it, at the body's pace there. A frightened bird
            // forgets its place for a moment, and finds it again.
            var place = target(for: i, shape: shape)
            if hawkAbout {
                // The hawk's bubble: the body gives way around the hawk as water round a stone — every place
                // near it moves out so that a hole opens and the birds that were in it crowd its edge, then
                // close again behind it. (Area for area: a place at distance d moves to √(d² + b²), b the
                // bubble's radius, a little ragged bird to bird.) Judged on the picture, where the hawk is,
                // at the depth the bird is flying at, which is where it will be seen.
                let k = foc / max(foc * 0.3, foc + z)
                let qx = vcx + (place.x - vcx) * k, qy = vcy + (place.y - vcy) * k
                let dx = qx - hx, dy = qy - hy
                let d2 = dx * dx + dy * dy
                let b = bubble * (1 + 0.22 * f.thick[i])
                let reach = 3.2 * b
                if d2 < reach * reach {
                    let d = d2.squareRoot()
                    var ex = dx, ey = dy
                    if d < 1e-3 { let a = Double(i) * 2.399; ex = cos(a); ey = sin(a) } else { ex /= d; ey /= d }
                    let out = ((d2 + b * b).squareRoot() - d) * smoothstep(reach, 2.4 * b, d)
                    let nx = clamp(qx + ex * out, xMin, xMax), ny = clamp(qy + ey * out, yMin, yMax)
                    place.x = vcx + (nx - vcx) / k
                    place.y = vcy + (ny - vcy) / k
                }
            }
            let calm = 1 - 0.85 * fright
            ax += ((place.x - x) * kPlace + (place.vx - ux) * kMatch) * calm
            ay += ((place.y - y) * kPlace + (place.vy - uy) * kMatch) * calm
            az += ((place.z - z) * kPlace + (place.vz - uz) * kMatch) * calm

            // Elbow room, from the grid: three runs of cells, one per row. The birds near enough are
            // gathered first, in the order the walk meets them (every bird of the runs is written to the
            // scratch and kept only if near, so no branch guesses at it; their positions are read in
            // the grid's own order), then their pushes are summed in that same order.
            let c = Int(f.cellOf[i])
            if c >= 0 {
                let cx = c % gw, cy = c / gw
                let x0 = max(0, cx - 1), x1 = min(gw - 1, cx + 1)
                var kept = 0
                var yy = max(0, cy - 1)
                let yEnd = min(gh - 1, cy + 1)
                while yy <= yEnd {
                    var q = Int(cellStart[yy * gw + x0])
                    let e = Int(cellStart[yy * gw + x1 + 1])
                    while q < e {
                        let dx = x - gridX[q], dy = y - gridY[q], dz = z - gridZ[q]
                        let d2 = dx * dx + dy * dy + dz * dz
                        near[kept] = Int32(truncatingIfNeeded: q)
                        kept &+= (d2 < rSep2 ? 1 : 0) & (d2 > 1e-9 ? 1 : 0)
                        q += 1
                    }
                    yy += 1
                }
                var sxp = 0.0, syp = 0.0, szp = 0.0
                for k in 0..<kept {
                    let q = Int(near[k])
                    let dx = x - gridX[q], dy = y - gridY[q], dz = z - gridZ[q]
                    let d = (dx * dx + dy * dy + dz * dz).squareRoot()
                    let s = (1 - d / rSep) / d
                    sxp += dx * s; syp += dy * s; szp += dz * s
                }
                ax += sxp * kSep; ay += syp * kSep; az += szp * kSep
            }

            // The edges of the picture, the lines below, the depth of the box.
            if bx < xMin { ax += (xMin - bx) * kWall } else if bx > xMax { ax -= (bx - xMax) * kWall }
            if by < yMin { ay += (yMin - by) * kWall * 3 } else if by > yMax { ay -= (by - yMax) * kWall * 1.6 }
            if z > zLimit { az -= (z - zLimit) * kWall * 1.5 } else if z < -zLimit { az += (-zLimit - z) * kWall * 1.5 }

            // Each bird's own restlessness.
            let ph = Double(i) * 3.71
            ax += (birdNoise(t * 0.8 + ph, seed: seedWander, 4 * i + 2) - 0.5) * 30 * unit
            ay += (birdNoise(t * 0.8 + ph + 400, seed: seedWander, 4 * i + 3) - 0.5) * 30 * unit

            // Split into along-track (pace) and across-track (turning), and cap each.
            let along = ax * ix + ay * iy + az * iz
            var lx = ax - along * ix, ly = ay - along * iy, lz = az - along * iz
            let lateral = (lx * lx + ly * ly + lz * lz).squareRoot()
            let cap = aMax * (1 + 1.6 * fright)
            if lateral > cap {
                let s = cap / lateral
                lx *= s; ly *= s; lz *= s
            }
            let want = v0 * f.temper[i] * (1 + (gAlong > 0 ? 0.75 * fright : 0))
            let pace = clamp(along * 0.5 + (want - speed) * 1.8, -aMax, aMax)
            f.ax[i] = lx + pace * ix
            f.ay[i] = ly + pace * iy
            f.az[i] = lz + pace * iz
            f.bank[i] += (min(1.4, lateral / aMax) - f.bank[i]) * bankBlend
        }
        aloftCount = aloft
        if aloft > 0 { centre = Vec2(sumX / Double(aloft), sumY / Double(aloft)) }
    }

    func integrate(_ dt: Double) {
        let f = flock
        let n = f.count
        let px = f.px, py = f.py, pz = f.pz, vx = f.vx, vy = f.vy, vz = f.vz
        let st = f.state
        let v0 = cruise
        let vcx = 0.5 * w, vcy = 0.5 * h
        let settling = mood != .aloft
        let hawkAbout = hawk.isAbout
        let hx = hawk.position.x, hy = hawk.position.y
        let flush = 36 * unit, flush2 = flush * flush
        let landBlend = approach(dt, 0.2)

        for i in 0..<n {
            switch st[i] {
            case Flock.aloft:
                var ux = vx[i] + f.ax[i] * dt, uy = vy[i] + f.ay[i] * dt, uz = vz[i] + f.az[i] * dt
                let s = (ux * ux + uy * uy + uz * uz).squareRoot()
                let lo = 0.5 * v0, hi = 2.3 * v0
                if s < 1e-6 { ux = lo; uy = 0; uz = 0 }
                else if s < lo { let k = lo / s; ux *= k; uy *= k; uz *= k }
                else if s > hi { let k = hi / s; ux *= k; uy *= k; uz *= k }
                vx[i] = ux; vy[i] = uy; vz[i] = uz
                px[i] += ux * dt; py[i] += uy * dt; pz[i] += uz * dt
                if f.panic[i] > 0 { f.panic[i] = max(0, f.panic[i] - dt) }
                else if settling {
                    f.timer[i] -= dt
                    if f.timer[i] <= 0 { st[i] = Flock.landing }
                }
                if !(px[i].isFinite && py[i].isFinite && pz[i].isFinite) {
                    px[i] = guide.x; py[i] = guide.y; pz[i] = guide.z
                    vx[i] = v0; vy[i] = 0; vz[i] = 0
                }

            case Flock.landing:
                let (tx, ty) = perchPoint(i)
                let dx = tx - px[i], dy = ty - py[i], dz = -pz[i]
                let dist = (dx * dx + dy * dy + dz * dz).squareRoot()
                if dist < 1.7 {
                    st[i] = Flock.perched
                    sat(i)
                    px[i] = tx; py[i] = ty; pz[i] = 0
                    vx[i] = 0; vy[i] = 0; vz[i] = 0
                    f.bank[i] = 0
                } else {
                    // Come in from above, slowing.
                    let lift = min(dist * 0.45, 10 * unit)
                    let ex = dx, ey = dy - lift, ez = dz
                    let el = max(1e-6, (ex * ex + ey * ey + ez * ez).squareRoot())
                    let speed = min(v0 * 1.2, 9 * unit + dist * 2.4)
                    vx[i] += (ex / el * speed - vx[i]) * landBlend
                    vy[i] += (ey / el * speed - vy[i]) * landBlend
                    vz[i] += (ez / el * speed - vz[i]) * landBlend
                    px[i] += vx[i] * dt; py[i] += vy[i] * dt; pz[i] += vz[i] * dt
                    f.bank[i] = 0.3
                }

            case Flock.perched, Flock.waiting:
                let (tx, ty) = perchPoint(i)
                px[i] = tx; py[i] = ty; pz[i] = 0
                if st[i] == Flock.waiting {
                    f.timer[i] -= dt
                    if f.timer[i] <= 0 { launch(i, awayFrom: settleOrigin) }
                } else if hawkAbout {
                    let dx = tx - hx, dy = py[i] - hy
                    if dx * dx + dy * dy < flush2 { launch(i, awayFrom: hx) }
                }

            default:
                break
            }
            f.phase[i] += f.rate[i] * dt
            let s = focal / max(focal * 0.3, focal + pz[i])
            f.sx[i] = vcx + (px[i] - vcx) * s
            f.sy[i] = vcy + (py[i] - vcy) * s
        }
    }
}
