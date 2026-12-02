import Foundation

// Winter's snow, once it has come down. It SETTLES — along the whole roofline (the roofs, the billboard's
// top, the water towers, the roof door, the chimneys), on the window sills, the awnings, the shop boards,
// the lamps, the shelter, the boughs — and builds with each fall; on the pavement it is trodden into a
// path; on the road it lies until the plough comes through and throws it into banks along the kerbs,
// leaving slush that the traffic wears away. The wind and the sun take a little between falls, so its
// depth is never still; and when the year turns it melts — the eaves drip, the icicles let go, the banks
// sink last. Settled snow is painted in a shaded white that is never "bright" (rail 8); only where a
// patch of sun is crossing does it blaze, and the patches keep moving.

struct CitySnow {
    /// Settled on roofs, ledges, awnings and the pavement (0 … 1).
    var depth = 0.0
    /// Lying on each lane of the road, the slush a plough leaves, the bank along each kerb (0 far, 1 near).
    var road = [0.0, 0.0]
    var slush = [0.0, 0.0]
    var bank = [0.0, 0.0]
    /// A plough in the lane now, and where its blade is; seconds before another may be called.
    var ploughing = [false, false]
    var ploughFront = [0.0, 0.0]
    var ploughRest = [20.0, 45.0]
    /// How long the icicles are (0 … 1) and how fast the thaw is running (0 … 1).
    var icicles = 0.0
    var melting = 0.0
    /// Meltwater falling from the eaves (idle while `y` is negative).
    var drips = [(x: Double, y: Double, vy: Double, floor: Double)](repeating: (0, -1, 0, 0), count: 26)
    /// The cat's prints along its snowy ledge: where, and the snow depth they were pressed into.
    var prints = [(x: Int16, depth: Float)](repeating: (0, -1), count: 40)
    var printCursor = 0
    var lastPrint = -1000.0

    mutating func update(_ dt: Double, snowfall: Double, rain: Double, frost: Double, sun: Bool, gust: Double,
                         traffic: Double) {
        let thaw = max(0, 1 - frost)
        // What goes: the thaw and the rain take it fast; the sun and the wind a little, all winter.
        let quick = thaw * 0.024 + rain * 0.014
        let slow = (sun ? 0.0036 : 0.0008) + gust * 0.0022
        depth = clamp(depth + snowfall * 0.021 * dt - (quick + slow) * dt, 0, 1)
        melting = depth > 0.03 ? clamp(quick / 0.018, 0, 1) : 0
        for l in 0..<2 {
            road[l] = clamp(road[l] + snowfall * 0.03 * dt - (quick * 2.5 + 0.0035 * traffic + slow) * dt, 0, 1)
            slush[l] = max(0, slush[l] - dt / (70 - 35 * thaw))
            bank[l] = max(0, bank[l] - (thaw * 0.016 + 0.0005) * dt)
            ploughRest[l] = max(0, ploughRest[l] - dt)
        }
        let grows = depth > 0.15 && frost > 0.4
        icicles = clamp(icicles + (grows ? dt / 45 : -dt / 12), 0, 1)
    }

    /// The cat walked here.
    mutating func press(at x: Double) {
        guard depth > 0.2, abs(x - lastPrint) >= 3 else { return }
        lastPrint = x
        prints[printCursor] = (Int16(x.rounded()), Float(depth))
        printCursor = (printCursor + 1) % prints.count
    }
}

extension CityScene {
    /// The snow's colours now: in a patch of sun (bright, and the patches move), in shade (a blue white
    /// held just under "bright"), and in its own shadow. They are read through the open light — the eye,
    /// like a camera, sets itself by the snow and the rest of the street goes a stop darker.
    var snowSun: RGB { openLight.lit(RGB(hex: 0xF6F9FF)) }
    var snowBody: RGB { openLight.lit(RGB(118, 127, 156)) }
    var snowDark: RGB { openLight.lit(RGB(82, 92, 124)) }
    /// The hollows between drifts and the rims of patches: a shade between the body and its shadow.
    var snowShade: RGB { openLight.lit(RGB(100, 109, 140)) }

    /// Which columns a patch of sun lies on this frame (slow slanting bands crossing the street; none
    /// under cloud or after dark): 0 shade … 4 full sun, the steps between dithered.
    func markSun() {
        // Only the snow wears the sun's patches, so there is nothing to work out without it.
        let on = light.lamps < 0.35 && weather.gloom < 0.3 && snow.depth > 0.02
        guard on else {
            if sunAny { for x in 0..<sunCol.count { sunCol[x] = 0 }; sunAny = false }
            return
        }
        sunAny = true
        // A third of the street or so in sun at a time, the patches crossing at a walking pace.
        let drift = time / 22
        for x in 0..<sunCol.count {
            let n = Noise.smooth(Double(x) / 96 - drift, seed: 71)
            sunCol[x] = UInt8(clamp((n - 0.64) / 0.07 * 4, 0, 4))
        }
    }

    /// The snow's colour at a pixel: the sun's bands slant steeply across the street (the shadows of
    /// the buildings behind the viewer), a pixel's row choosing its column of them.
    @inline(__always) func snowAt(_ x: Int, _ y: Int) -> RGB {
        guard sunAny else { return snowBody }
        let s = sunCol[clamp(x, 0, W - 1) + clamp((H - y) * 3 / 2, 0, H * 3 / 2)]
        if s == 0 { return snowBody }
        if s == 4 { return snowSun }
        let bayer: UInt8 = (y & 1 == 0) ? (x & 1 == 0 ? 0 : 2) : (x & 1 == 0 ? 3 : 1)
        return s > bayer ? snowSun : snowBody
    }

    func updateSnow(_ dt: Double) {
        let yp = year.phase
        let frost = CityYear.frost(yp)
        let sunny = light.lamps < 0.35 && weather.gloom < 0.3
        snow.update(dt, snowfall: weather.snow, rain: weather.rain, frost: frost, sun: sunny, gust: weather.gust,
                    traffic: CityStreet.traffic(clock.hours))
        // The plough: called when a lane lies deep, it clears as it goes.
        for lane in 0..<2 {
            if let v = street.vehicles.first(where: { $0.kind == .plough && $0.lane == lane }) {
                snow.ploughing[lane] = true
                snow.ploughFront[lane] = v.front
            } else if snow.ploughing[lane] {
                snow.ploughing[lane] = false
                snow.road[lane] = 0
                snow.slush[lane] = 1
                snow.bank[lane] = min(1, snow.bank[lane] + 0.5)
                snow.ploughRest[lane] = 50
            } else if snow.road[lane] > 0.5, snow.ploughRest[lane] <= 0, frost > 0.3 {
                street.wantPlough[lane] = true
            }
        }
        // The cat's prints.
        if roof.cat.pose == .walk { snow.press(at: roof.cat.x) }
        // Meltwater off the eaves and the awnings.
        if snow.melting > 0.05 || (snow.icicles > 0.3 && light.lamps < 0.3 && weather.gloom < 0.3) {
            let rate = 1.5 + 14 * snow.melting
            if rng.chance(dt * rate), let i = snow.drips.firstIndex(where: { $0.y < 0 }) {
                let x = rng.int(2, W - 3)
                let fromAwning = rng.chance(0.4)
                let top = fromAwning ? Double(layout.groundY - 16) : Double(layout.snowTop[x]) + 4
                snow.drips[i] = (Double(x), top, rng.range(20, 40), Double(layout.groundY) + rng.range(1, 6))
            }
        }
        for i in snow.drips.indices where snow.drips[i].y >= 0 {
            snow.drips[i].vy += 260 * dt
            snow.drips[i].y += snow.drips[i].vy * dt
            if snow.drips[i].y >= snow.drips[i].floor { snow.drips[i].y = -1 }
        }
    }

    // MARK: Drawing

    /// The roofline's caps, the sills, the awnings and boards, the icicles, the cat's prints.
    func drawRoofSnow(_ c: ColorCanvas) {
        let d = snow.depth
        let L = layout
        if d > 0.02 {
            let dark = snowDark
            for x in 0..<W {
                let rows = min(5, Int(d * (2.2 + 3.6 * Double(L.snowLump[x])) + 0.55))
                guard rows > 0 else { continue }
                let top = Int(L.snowTop[x])
                for k in 1...rows { c.plot(x, top - k, k == 1 && rows > 2 ? dark : snowAt(x, top - k)) }
            }
            // The cat's prints, pressed along its ledge, filling as more comes down.
            let ledgeTop = L.ledgeY + 1
            for p in snow.prints where p.depth >= 0 && Float(d) < p.depth + 0.22 && Float(d) > p.depth - 0.3 {
                let x = Int(p.x)
                c.plot(x, ledgeTop - 1, dark); c.plot(x + 1, ledgeTop - 2, dark)
            }
        }
        if d > 0.18 {
            // Sills.
            for w in L.windows where !w.office {
                let y = Int(w.y) + Int(w.h) - 1, x0 = Int(w.x) - 1, n = Int(w.w) + 2
                guard x0 >= 0, x0 + n < W else { continue }
                for k in 0..<n where d > 0.5 || (k + Int(w.seed & 3)) % 3 != 0 { c.plot(x0 + k, y, snowAt(x0 + k, y)) }
            }
            // Awnings, the shop boards, the shelter, the lamps.
            let G = L.groundY
            for b in L.buildings where b.role != .tower {
                for x in L.columns(b.x + 2, b.x + b.w - 2) {
                    let lump = Double(L.snowLump[x])
                    c.plot(x, G - 22, snowAt(x, G - 22))
                    if d * (0.6 + lump) > 0.75 { c.plot(x, G - 23, snowAt(x, G - 23)) }
                    if d > 0.4, (x + b.x) % 5 != 0 { c.plot(x, G - 31, snowAt(x, G - 31)) }
                }
            }
            for x in L.columns(L.busStopX, L.busStopX + 28) { c.plot(x, G - 17, snowAt(x, G - 17)) }
            for l in L.lamps { for x in L.columns(l - 4, l + 6) { c.plot(x, L.lampHeadY - 1, snowAt(x, L.lampHeadY - 1)) } }
            for x in L.columns(L.mailboxX, L.mailboxX + 7) { c.plot(x, G + 1, snowAt(x, G + 1)) }
            for x in L.columns(L.hydrantX, L.hydrantX + 4) { c.plot(x, G + 5, snowAt(x, G + 5)) }
        }
        // Icicles under the cornices and along the awnings' hems.
        if snow.icicles > 0.05 {
            let ice = CityLight.capped(light.lit(RGB(hex: 0xA8C8E8))), tip = light.lit(RGB(hex: 0xE8F4FF))
            let G = L.groundY
            let glint = UInt32(truncatingIfNeeded: Int(time * 1.6))
            for b in L.buildings {
                let underCornice = b.top + (b.cornice ? 5 : 1)
                for x in L.columns(b.x + 1, b.x + b.w - 1) {
                    let h = CityHash.u32(UInt32(truncatingIfNeeded: x &* 2654), 91)
                    guard h % 5 == 0 else { continue }
                    let len = Int((1.5 + Double(h >> 8 % 4)) * snow.icicles + 0.5)
                    guard len > 0 else { continue }
                    for k in 0..<len { c.plot(x, underCornice + k, ice) }
                    if CityHash.unit(h, glint) < 0.12, light.lamps < 0.5 { c.plot(x, underCornice + len - 1, tip) }
                    if b.role != .tower, h % 3 == 0 {
                        let l2 = max(1, len - 1)
                        for k in 0..<l2 { c.plot(x, G - 16 + k, ice) }
                    }
                }
            }
        }
    }

    /// The pavement's cover and its trodden path, the banks along the kerbs, the road under snow, the
    /// plough's cleared lane and its slush.
    func drawStreetSnow(_ c: ColorCanvas) {
        let L = layout
        let d = snow.depth
        let G = L.groundY
        let dark = snowDark
        // The street's snow is most of the frame's pixels in winter: written straight into the canvas,
        // its colours packed once.
        let px = c.pixels.baseAddress!
        let bodyP = snowBody.packed, sunP = snowSun.packed, darkP = dark.packed, shadeP = snowShade.packed
        let sunny = sunAny
        @inline(__always) func snowP(_ x: Int, _ y: Int, _ rs: Int) -> UInt32 {
            guard sunny else { return bodyP }
            let s = sunCol[x + rs]
            if s == 0 { return bodyP }
            if s == 4 { return sunP }
            let bayer: UInt8 = (y & 1 == 0) ? (x & 1 == 0 ? 0 : 2) : (x & 1 == 0 ? 3 : 1)
            return s > bayer ? sunP : bodyP
        }
        @inline(__always) func rowSun(_ y: Int) -> Int { clamp((H - y) * 3 / 2, 0, H * 3 / 2) }
        if d > 0.03 {
            // Solid once it lies at all: the grain only frays its first and last weeks, and the walkers'
            // path down the middle is packed grey with the paving showing through.
            let cover = Int(d * 800) - 40
            let packed = Int(d * 900) - 60
            let lumps = min(packed, 62), path = min(packed, 196)
            // Each range below is kept from turning inside out on a picture shorter than the street (the
            // web page's small shows, VX-1099); on any height the Mac shows it is the same range as ever.
            for y in (G + 1)..<max(G + 1, min(H, L.curbY)) {
                let trodden = y >= G + 8 && y <= G + 15
                let row = (y - G - 1) * W, rs = rowSun(y), out = y * W
                for x in 0..<W {
                    if trodden {
                        // The path the walkers have packed: grey, streaked along the street, a few
                        // fresh lumps on it.
                        let n = Int(L.streakGrain[row + x])
                        if n < lumps { px[out + x] = snowP(x, y, rs) } else if n < path { px[out + x] = darkP }
                    } else {
                        // Drifts: the rims of the patches and the hollows between drifts a shade down.
                        let n = Int(L.paveGrain[row + (x >> 1)])
                        guard n < cover else { continue }
                        let rim = n > cover - 34 || L.streakGrain[row + ((x + 97) % W)] > 214
                        px[out + x] = rim && (x ^ y) & 1 == 0 ? shadeP : snowP(x, y, rs)
                    }
                }
            }
            // The near sidewalk's strip.
            for y in (L.frontCurbY + 1)..<max(L.frontCurbY + 1, H) {
                let row = ((y * 7) % 16) * W, rs = rowSun(y), out = y * W
                for x in 0..<W where Int(L.paveGrain[row + x]) < cover { px[out + x] = snowP(x, y, rs) }
            }
        }
        // The road, lane by lane.
        let slushCol = CityLight.capped(light.lit(RGB(hex: 0x7A8494)))
        for lane in 0..<2 {
            let y0 = lane == 0 ? L.roadTop : L.centreLineY + 1
            let y1 = lane == 0 ? L.centreLineY : L.frontCurbY
            let lying = snow.road[lane], slush = snow.slush[lane]
            let front = Int(snow.ploughFront[lane])
            let ploughing = snow.ploughing[lane]
            guard lying > 0.03 || slush > 0.03 || ploughing else { continue }
            let cover = Int(lying * 600) - 40, slushCover = Int(slush * 90)
            let wheelA = (lane == 0 ? L.farLaneY : L.nearLaneY) - 1, wheelB = wheelA - 7
            let slushP = slushCol.packed
            for y in y0..<max(y0, min(H, y1)) {
                // The traffic wears two ruts through it; it lies longest along the kerb and the crown.
                let toRut = min(abs(y - wheelA), abs(y - wheelB))
                let rut = toRut == 0
                let keep = rut ? 0.22 : toRut == 1 ? 0.6 : toRut >= 4 ? 1.5 : 1.0
                let rowCover = Int(Double(cover) * keep)
                let row = ((y - y0) % 16) * W, rs = rowSun(y), out = y * W
                for x in 0..<W {
                    let cleared = ploughing && (lane == 0 ? x > front : x < front)
                    let n = Int(L.streakGrain[row + x])
                    if cleared {
                        if n < 70 { px[out + x] = slushP }
                    } else if n < rowCover {
                        px[out + x] = rut ? darkP : snowP(x, y, rs)
                    } else if n < slushCover {
                        px[out + x] = slushP
                    }
                }
            }
        }
        // The banks the plough threw up: lumpy, grey with grit at the foot, sinking in the thaw.
        for side in 0..<2 {
            let base = side == 0 ? L.curbY + 1 : L.frontCurbY
            let ploughing = snow.ploughing[side]
            let front = Int(snow.ploughFront[side])
            let grit = CityLight.capped(light.lit(RGB(hex: 0x6E7480)))
            guard snow.bank[side] > 0.02 || ploughing else { continue }
            for x in 0..<W {
                var amount = snow.bank[side]
                if ploughing, side == 0 ? x > front : x < front { amount = min(1, amount + 0.5) }
                let h = Int(amount * (1.6 + 4.2 * Double(L.snowLump[(x * 3 + side * 211) % W])) + 0.3)
                guard h > 0 else { continue }
                for k in 0..<h {
                    let y = base - k
                    c.plot(x, y, k == 0 && (x & 3 == 0 || amount < 0.4) ? grit : k == 0 ? dark : snowAt(x, y))
                }
            }
        }
        // Meltwater dripping.
        let drop = light.lit(RGB(hex: 0xBCD4F0))
        for dr in snow.drips where dr.y >= 0 {
            c.plot(Int(dr.x), Int(dr.y), drop)
            c.plot(Int(dr.x), Int(dr.y) - 1, drop)
        }
    }
}
