import Foundation

// What moves on the land each frame — the water, the grass and flowers, the leaves letting go, the
// animals — and the hand: the pointer's stand-in and what a click does by place.

extension HighCountry {
    /// The creek in spate: the melt in spring, and any rain.
    var creekHigh: Double {
        let yp = yearPhase
        return clamp(smoothstep(0.05, 0.12, yp) * (1 - smoothstep(0.24, 0.34, yp)) * 0.9 + weather.rain * 0.45, 0, 1)
    }

    var wintry: Bool { weather.snowCover > 0.4 }
    var foxSeason: Bool { wintry && (season == 3 || yearPhase < 0.07) }
    var elkSeason: Bool { yearPhase > 0.5 && yearPhase < 0.765 }
    var marmotOut: Bool { yearPhase > 0.17 && yearPhase < 0.56 && light < 0.9 && weather.rain < 0.2 && !wintry }
    var hawkOut: Bool { yearPhase > 0.08 && yearPhase < 0.72 && light < 0.8 && weather.overcast < 0.6 }
    var robinsOut: Bool { yearPhase > 0.05 && yearPhase < 0.55 && light < 0.9 && !wintry && weather.rain < 0.4 }
    var owlOut: Bool { (yearPhase > 0.62 || yearPhase < 0.1) && light > 1.2 }
    var litterAmount: Double {
        let yp = yearPhase
        return yp > 0.5 ? smoothstep(0.56, 0.68, yp) : (1 - smoothstep(0.0, 0.1, yp)) * 0.5
    }

    func updateLiving(dt: Double) {
        let yp = yearPhase, L = light, u = geo.unit
        let s = season
        for p in weather.splashes { water.ring(at: p, size: 3 * u, life: 0.7) }
        for fl in weather.floaters { water.float(fl.p, ink: fl.ink) }
        weather.floaters.removeAll(keepingCapacity: true)
        water.update(dt: dt, time: time, ice: weather.ice, troutOut: s == 1 && L > 0.4 && L < 1.5, high: creekHigh, dusk: L > 0.6 && L < 1.7)

        // The leaves letting go: a few all through the turn, a rush in each gust.
        shake = max(0, shake - dt * 1.5)
        for g in 0..<5 {
            let out = leafOut(g)
            guard out > 0.04 else { continue }
            var rate = 0.0
            if yp > 0.52 { rate = (out < 0.999 ? 5 : 0.6) + weather.gust * (yp > 0.55 ? 16 : 2) }
            else if yp > 0.3 { rate = weather.gust * 0.3 }
            if g == 4, shake > 0.4 { rate += 70 * out }
            if g < 4 { rate *= 0.55 }
            dropLeaves(rate * dt, group: g)
        }
        if weather.temperature < 7 || L > 0.8, rng.chance(dt * 2.6) { life.puff(at: land.chimneyTop, smoke: true) }
        life.updatePuffs(dt: dt, wind: weather.wind)
        life.updateBirds(dt: dt, time: time)
        if rng.chance(dt / 170) { life.startle(from: geo.treeBase + Vec2(0, -geo.treeHeight * 0.4)) }
        life.updateFox(dt: dt, time: time, wintry: foxSeason, snowing: weather.snowfall, weather: weather, light: L)
        life.updateElk(dt: dt, time: time, season: elkSeason, cold: weather.temperature < 7, sunUp: L < 0.9)
        life.updateSmall(dt: dt, time: time, summer: s == 1, winter: wintry, night: night, posts: land.fencePosts, spring: s == 0)
        life.updateHand(dt: dt)
        life.updateRobins(dt: dt, out: robinsOut)
        // Snow slides off a spruce bough.
        if wintry, !land.spruceTiers.isEmpty, rng.chance(dt / 6) {
            let t = land.spruceTiers[rng.int(0, land.spruceTiers.count - 1)]
            for _ in 0..<14 {
                weather.emit(HCParticle(kind: .spray, p: Vec2(t.x + rng.range(-t.half, t.half), t.y), v: Vec2(rng.range(-6, 6), rng.range(4, 26)) * u,
                                        landY: geo.treeBase.y - 10 * u, ink: rng.chance(0.5) ? HInk.snow : HInk.snowShade, phase: 0, life: 1.6))
            }
        }
    }

    private func dropLeaves(_ amount: Double, group: Int) {
        var n = amount
        let spots = land.crownSpots
        guard !spots.isEmpty else { return }
        while n > 0 {
            if n < 1, !rng.chance(n) { break }
            n -= 1
            for _ in 0..<8 {
                let s = spots[rng.int(0, spots.count - 1)]
                guard Int(s.group) == group else { continue }
                let ink: UInt8 = group == 4 ? (rng.chance(0.5) ? HInk.leafFall : HInk.goldLeaf0) : (rng.chance(0.6) ? HInk.goldLeaf1 : HInk.goldLeaf0)
                let p = Vec2(Double(s.x), Double(s.y))
                weather.emit(HCParticle(kind: .leaf, p: p, v: Vec2(0, rng.range(9, 17) * geo.unit), landY: max(p.y + 12, geo.meadowLine + rng.range(0.25, 1) * (Double(geo.height) - geo.meadowLine)),
                                        ink: yearPhase < 0.5 ? HInk.leaf1 : ink, phase: rng.range(0, 6.28), life: 14))
                break
            }
        }
    }

    func drawLiving(_ f: HCFrame) {
        let yp = yearPhase
        water.draw(f, land: land, time: time, ice: weather.ice, high: creekHigh, snow: weather.snowCover, gust: weather.gust, cold: weather.temperature < 0)
        meadow.drawLitter(f, amount: litterAmount)
        life.drawTracks(f)
        meadow.drawGrass(f, time: time, year: yp, gust: weather.gust, wind: weather.wind, night: night)
        quake(f)
        life.drawPuffs(f)
        life.drawElk(f, time: time)
        if robinsOut || life.robins.contains(where: { $0.air > 0 }) { life.drawRobins(f, time: time) }
        life.drawSmall(f, time: time, summer: season == 1, spring: season == 0, sunUp: light < 0.9, night: night, wintry: wintry,
                       marmotOut: marmotOut, hawkOut: hawkOut, owlOut: owlOut)
        life.drawBirds(f, time: time, winter: season == 3 || wintry, night: night)
        meadow.drawMist(f, land: land, amount: weather.mist, rising: weather.steam, time: time)
        cabinWindow(f)
        life.drawFox(f, time: time)
        meadow.drawBlades(f, time: time, year: yp, gust: weather.gust, wind: weather.wind, snow: weather.snowCover)
        life.drawHand(f, time: time, night: night, wintry: wintry)
    }

    /// The cabin's window is lit from dusk into the evening, dark in the small hours, and lit again for an
    /// early riser before dawn (the palette lights it; this puts it out).
    private func cabinWindow(_ f: HCFrame) {
        let nightT = (dayPhase + 0.5).truncatingRemainder(dividingBy: 1)   // 0.5 at midnight
        guard light > 1.2, nightT > 0.56, nightT < 0.76 else { return }
        let u = geo.unit
        let ws = max(2, Int(2.4 * u))
        let p = land.windowSpot
        for y in 0..<(ws + 2) { for x in 0..<(ws + 3) {
            let i = (Int(p.y) - 2 + y) * geo.width + Int(p.x) - 2 + x
            if i >= 0, i < geo.width * geo.height, f.ink[i] == HInk.window { f.ink[i] = HInk.cabinRoof }
        } }
    }

    /// The aspens quake: leaves flick between their light and dark sides, more in wind; the cottonwood
    /// glitters the same way when it is shaken.
    private func quake(_ f: HCFrame) {
        let W = geo.width
        let tick = Int(time * 8)
        let lively = Int(2 + (1 - min(1, weather.gust + shake)) * 5)
        for (k, s) in land.crownSpots.enumerated() where (k &* 7 &+ tick) % lively == 0 {
            let i = Int(s.y) * W + Int(s.x)
            let ink = f.ink[i]
            if ink >= HInk.aspen0, ink < HInk.aspen0 + 8 { f.ink[i] = (ink - HInk.aspen0) & 1 == 0 ? ink + 1 : ink - 1 }
            else if ink == HInk.leaf1 { f.ink[i] = HInk.leaf2 }
            else if ink == HInk.leaf2 { f.ink[i] = HInk.leaf1 }
        }
    }

    // MARK: The hand

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, Double(size.width - 1)), clamp(y, 0, Double(size.height - 1)))
        if life.hand == nil, life.handAlpha <= 0 { life.handShown = p }
        life.hand = p
        let m = 22 * geo.unit
        if p.x > land.crownMin.x - m, p.x < land.crownMax.x + m, p.y > land.crownMin.y - m, p.y < geo.treeBase.y { life.startle(from: p) }
    }

    public func pointerLeft() {
        life.hand = nil
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, Double(size.width - 1)), clamp(y, 0, Double(size.height - 1)))
        let u = geo.unit
        var wet = false
        for d in [0, -2, 2] {
            let yy = clamp(Int(p.y) + d, 0, geo.height - 1)
            let k = land.kind[yy * geo.width + Int(p.x)]
            if k == HLayer.pond || k == HLayer.creek { wet = true }
        }
        if wet {
            if water.frozen(p, ice: weather.ice) { water.crack(at: p) }
            else {
                // A stone: two rings and a little crown of spray.
                water.ring(at: p, size: 9 * u, life: 1.8)
                water.ring(at: p, size: 5 * u, life: 1.1)
                for _ in 0..<8 {
                    weather.emit(HCParticle(kind: .spray, p: p, v: Vec2(rng.range(-26, 26), -rng.range(30, 62)) * u, landY: p.y + 1, ink: HInk.riffle, phase: 0, life: 0.8))
                }
            }
            return
        }
        if p.x > land.crownMin.x, p.x < land.crownMax.x, p.y > land.crownMin.y, p.y < geo.treeBase.y {
            // A shake of the cottonwood: leaves in their season, snow off the boughs in winter.
            shake = 1
            life.startle(from: p)
            if leafOut(4) < 0.3 {
                let snowy = weather.snowCover > 0.3
                for _ in 0..<(snowy ? 40 : 8) {
                    let q = Vec2(rng.range(land.crownMin.x, land.crownMax.x), rng.range(land.crownMin.y, geo.treeBase.y - geo.treeHeight * 0.35))
                    weather.emit(HCParticle(kind: .spray, p: q, v: Vec2(rng.range(-5, 5), rng.range(2, 22)) * u, landY: geo.treeBase.y + rng.range(0, 6) * u,
                                            ink: snowy ? (rng.chance(0.6) ? HInk.snow : HInk.snowShade) : HInk.barkLight, phase: 0, life: 2.2))
                }
            }
            return
        }
        if p.y > geo.meadowLine {
            if p.distance(to: geo.rock) < 60 * u { life.marmotHidden = max(life.marmotHidden, rng.range(8, 13)) }
            life.flush(at: p)
        }
    }
}
