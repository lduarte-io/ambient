import Foundation

// SCENE `reef` — a bright tropical coral reef, side-on, in constant motion (VX-1035 row N1).
//
// STATUS (keep this current in every commit; a fresh agent adopts the branch from here)
// DONE to the bar (the successor, Opus): every animal seen at scale 1 and up close, by day and night, at
//   245x160 through 864x559, in both layouts; Tests/AmbientKitTests/ReefTests.swift pins the palette,
//   determinism, every size, burn-in (noon 45%, night 12%), the click storm (aClickStormLeavesItWorking),
//   something in every third, the pointer, a turtle eating a jelly, the reef changing, time = dt.
//   Bench 0.42 ms/frame, 0.009 ms/update at 576x373. The record: notes/vx-1035/reef-handoff.md §0.
// Burn-in rule learnt here: anything that holds still for long stretches (the moray at its hole, grass,
//   garden eels, anemone tips, the clam's shell) uses only inks of luminance under 0.5; bright inks are
//   for things that travel (fish, jellies, turtles, the seahorse moves between fans).
// Design: everything on screen is an ink of ReefInk's palette looked up through ReefLight's table for
//   the present light (day / cloud / dusk / night-with-fluorescence). ReefSet paints the still set once
//   as inks (banded water, two far reefs, sand, the rock wall climbing one side, corals) and names the
//   places life uses. Each frame: copy the tinted backdrop, ReefWater lightens pixels for the surface
//   glints, the shafts and the caustic net, then the life is drawn back to front (ReefLife holds the
//   order), then the near layer and the kelp, then the pointer's wrasse.
//   Files: ReefInk (palette, tables, pen, sprite, stamp) · ReefArt (typed sprites) · ReefBeasts (big
//   sprites built in code) · ReefSet (the set) · ReefWater (light) · ReefSchools (schools, threats,
//   food) · ReefPlants · ReefSwimmers · ReefRovers · ReefDwellers · ReefLife · ReefScene (this).
// Builds: yes, release, no warning.
// Open (taste, not bar): the far school and the dolphins are faint by design; the lobster is small (its
//   feelers carry it); at 245x160 the sprites (which do not scale) crowd the picture.

public final class ReefScene: AmbientScene {
    public static let name = "reef"
    public static let summary = "A coral reef in pixel art: schools that turn together, a shark, turtles, an octopus, light through the water"
    public static let isColor = true
    public static let group = SceneGroup.water
    public static let title = "Reef"

    let size: PixelSize
    let W: Int, H: Int
    /// 1 at the Pro's 373 rows; sizes in the scene are in these units.
    let u: Double
    let bounds: Vec2
    var rng: SplitMix64
    var time = 0.0
    let environment: AmbientEnvironment
    let timeZone: TimeZone

    let set: ReefSet
    let water: ReefWater
    let light = ReefLight()
    /// The set through the present light, repainted when the light moves a notch.
    private var backdrop: [UInt32]
    private var backdropLevel = -1

    // The light.
    var dark = 0.0
    var cloud = 0.0
    var cloudTarget = 0.0
    var nextCloud: Double
    var cycleOffset: Double
    var clockDark = 0.0
    var untilClock = 0.0

    // The life.
    var schools: [ReefSchool] = []
    var threats: [ReefThreat] = []
    var food: [ReefFood] = []
    static let foodCap = 28
    var motes = ReefMotes()
    var fans: [ReefFan] = []
    var clam = ReefClam()
    var rovers: [ReefRover] = []
    var jellies: [ReefJelly] = []
    var turtles: [ReefTurtle] = []
    var shark: ReefShark?
    var manta: ReefFarVisitor?
    var dolphins: [ReefFarVisitor] = []
    var nextShark = 0.0, nextTurtle = 0.0, nextManta = 0.0, nextDolphins = 0.0, nextBigSchool = 0.0, nextJelly = 0.0
    var nextJellyID = 0, jelliesEaten = 0
    var eel = ReefEel()
    var octopus = ReefOctopus()
    var crabs: [ReefCrab] = []
    var gardenEels: [ReefGardenEel] = []
    var nextVent = 0.0, ventBurst = 0.0
    var lobsterOut = 1.0
    var seahorse = ReefSeahorse()
    var skinTable = [UInt32](repeating: 0xFF00_0000, count: ReefInk.count)

    // The pointer, as the reef sees it: a cleaner wrasse.
    var pointerNow: Vec2?
    var pointerSeen: Vec2?
    var pointerSpeed = 0.0
    var wrasse = Vec2.zero
    var wrasseRight = true
    var wrasseShown = 0.0

    public convenience init(size: PixelSize, seed: UInt64) {
        self.init(size: size, seed: seed, environment: .shared, timeZone: AmbientEnvironment.shared.timeZone)
    }

    /// A test hands in its own clock and time zone.
    init(size: PixelSize, seed: UInt64, environment: AmbientEnvironment, timeZone: TimeZone) {
        self.size = size
        W = size.width; H = size.height
        u = Double(size.height) / 373
        bounds = Vec2(Double(size.width), Double(size.height))
        self.environment = environment
        self.timeZone = timeZone
        rng = SplitMix64(seed: seed)
        set = ReefSet(size: size, rng: &rng)
        water = ReefWater(size: size, rng: &rng)
        backdrop = [UInt32](repeating: 0xFF00_0000, count: size.count)
        nextCloud = rng.range(70, 200)
        cycleOffset = rng.range(0, 500)
        food.reserveCapacity(ReefScene.foodCap + 8)
        threats.reserveCapacity(8)
        populateSchools()
        buildPlants()
        populateSwimmers()
        populateRovers()
        populateDwellers()
        readLight(0)
    }

    /// How much there is of everything, against the Pro's picture.
    var area: Double { Double(W * H) / Double(576 * 373) }

    func populateSchools() {
        let w = Double(W), h = Double(H)
        let wall = set.flipped ? 0.2 : 0.8
        func n(_ k: Double) -> Int { max(5, Int((k * area).rounded())) }
        // Chromis over the wall's crest, anthias along its face, yellow tangs in the middle water,
        // sergeant-majors near the surface and blue tangs in the mid-water on the open side, and a school
        // of specks far off — so every third of the picture has a school in it.
        schools.append(ReefSchool(kind: 0, count: n(44), home: (w * wall, h * 0.3, w * 0.15, h * 0.1),
                                  spread: Vec2(58 * u, 20 * u), speed: 20 * u, rng: &rng))
        schools.append(ReefSchool(kind: 1, count: n(34), home: (w * (wall * 0.75 + 0.125), h * 0.5, w * 0.16, h * 0.08),
                                  spread: Vec2(50 * u, 17 * u), speed: 17 * u, rng: &rng))
        schools.append(ReefSchool(kind: 2, count: n(14), home: (w * 0.5, h * 0.42, w * 0.22, h * 0.14),
                                  spread: Vec2(40 * u, 17 * u), speed: 15 * u, rng: &rng))
        schools.append(ReefSchool(kind: 3, count: n(22), home: (w * (1 - wall), h * 0.2, w * 0.18, h * 0.08),
                                  spread: Vec2(48 * u, 15 * u), speed: 18 * u, rng: &rng))
        schools.append(ReefSchool(kind: 6, count: n(12), home: (w * (wall < 0.5 ? 0.74 : 0.26), h * 0.5, w * 0.15, h * 0.1),
                                  spread: Vec2(40 * u, 15 * u), speed: 16 * u, rng: &rng))
        let far = ReefSchool(kind: 5, count: n(50), home: (w * 0.5, h * 0.36, w * 0.4, h * 0.12),
                             spread: Vec2(70 * u, 16 * u), speed: 9 * u, rng: &rng)
        far.far = true
        schools.append(far)
    }

    // MARK: The pointer

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointerNow = Vec2(clamp(x, 0, bounds.x), clamp(y, 0, bounds.y))
    }

    public func pointerLeft() {
        pointerNow = nil
        pointerSeen = nil
    }

    /// A click drops a pinch of food. However many come, the newest always lands: the oldest crumbs
    /// dissolve to make room.
    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let at = Vec2(clamp(x, 2, bounds.x - 2), clamp(y, 2, bounds.y - 2))
        for _ in 0..<4 {
            if food.count >= ReefScene.foodCap {
                motes.add(food[0].p, Vec2(0, -4), life: 0.5, kind: .crumb)
                food.removeFirst()
            }
            food.append(ReefFood(p: at + Vec2(rng.range(-5, 5), rng.range(-4, 4)),
                                 v: Vec2(rng.range(-9, 9), rng.range(-6, 8))))
        }
        for _ in 0..<5 {
            motes.add(at, Vec2(rng.range(-14, 14), rng.range(-14, 6)), life: rng.range(0.4, 0.9), kind: .crumb)
        }
        clicked(at)
    }

    // MARK: Update

    public func update(dt: Double) {
        guard dt > 0, dt.isFinite else { return }
        time += dt
        readLight(dt)
        updatePointer(dt)
        updateLife(dt)
        threats.removeAll(keepingCapacity: true)
        gatherThreats()
        let lure: Vec2? = (pointerNow != nil && pointerSpeed < 45 * u) ? wrasse - Vec2(wrasseRight ? 12 : -12, 0) : nil
        for s in schools {
            s.update(dt: dt, time: time, threats: threats, food: &food, lure: lure, bounds: bounds,
                     floor: floorY(s.lead.x), rng: &rng)
        }
        schools.removeAll { $0.hasLeft(bounds) }
        updateFood(dt)
        motes.update(dt)
    }

    /// The sand line under a point (the fish keep above it).
    func floorY(_ x: Double) -> Double {
        Double(set.sand[clamp(ifloor(x), 0, W - 1)])
    }
    /// The top of whatever stands at a column: rock or sand.
    func topY(_ x: Double) -> Double {
        Double(set.top[clamp(ifloor(x), 0, W - 1)])
    }

    func readLight(_ dt: Double) {
        // The reef's own short evening, every sixteen minutes: twelve of day, dusk, a night, dawn.
        let c = (time + cycleOffset).truncatingRemainder(dividingBy: 960)
        var own = 0.0
        if c > 720 { own = c < 790 ? (c - 720) / 70 : (c < 890 ? 1 : 1 - (c - 890) / 70) }
        // The real clock, lightly: the reef is dark through the real night too.
        untilClock -= dt
        if untilClock <= 0 {
            untilClock = 2
            let now = environment.now
            let local = now.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: now))
            let hour = (local.truncatingRemainder(dividingBy: 86400) + 86400).truncatingRemainder(dividingBy: 86400) / 3600
            if hour >= 21 || hour < 5 {
                clockDark = 0.9
            } else if hour >= 19.5 {
                clockDark = (hour - 19.5) / 1.5 * 0.9
            } else if hour < 6.5 {
                clockDark = (6.5 - hour) / 1.5 * 0.9
            } else {
                clockDark = 0
            }
        }
        dark = max(own, clockDark)
        // A cloud crosses the sun now and then.
        nextCloud -= dt
        if nextCloud <= 0 {
            if cloudTarget > 0 {
                cloudTarget = 0
                nextCloud = rng.range(110, 260)
            } else {
                cloudTarget = rng.range(0.6, 1)
                nextCloud = rng.range(14, 30)
            }
        }
        cloud += (cloudTarget - cloud) * approach(dt, 3.5)
    }

    /// How much direct sun reaches the water, 0 … 1.
    var sun: Double { (1 - dark) * (1 - 0.7 * cloud) }

    func updatePointer(_ dt: Double) {
        if let p = pointerNow {
            if let last = pointerSeen {
                let inst = p.distance(to: last) / dt
                pointerSpeed += (inst - pointerSpeed) * approach(dt, 0.3)
                if inst > 1 { wrasseShown = 2.5 }
                if p.x - last.x > 0.5 { wrasseRight = true } else if p.x - last.x < -0.5 { wrasseRight = false }
            } else {
                wrasse = p
                wrasseShown = 2.5
            }
            pointerSeen = p
            wrasse += (p - wrasse) * approach(dt, 0.12)
        } else {
            pointerSpeed *= 1 - approach(dt, 0.4)
        }
        wrasseShown = max(0, wrasseShown - dt)
    }

    func gatherThreats() {
        // The hand itself frightens (the wrasse, its stand-in, trails behind it at speed).
        if let p = pointerNow, pointerSpeed > 90 * u {
            threats.append(ReefThreat(p: p, radius: 56 * u, force: 900))
        }
        gatherLifeThreats()
    }

    func updateFood(_ dt: Double) {
        var i = 0
        while i < food.count {
            var f = food[i]
            f.age += dt
            f.v.x *= 1 - approach(dt, 0.8)
            f.v.y += (7 - f.v.y) * approach(dt, 0.7)
            f.p.x += (f.v.x + 3 * sin(time * 2 + Double(i))) * dt
            f.p.y += f.v.y * dt
            let floor = floorY(f.p.x) + 3
            if f.p.y > floor { f.p.y = floor; f.left -= dt * 0.08 }
            if f.left <= 0 || f.age > 45 {
                motes.add(f.p, Vec2(0, -3), life: 0.4, kind: .crumb)
                food.remove(at: i)
            } else {
                food[i] = f
                i += 1
            }
        }
    }

    // MARK: Draw

    public func draw(into canvas: ColorCanvas) {
        let level = ReefLight.level(dark: dark, cloud: cloud)
        let n = ReefInk.count
        if level != backdropLevel {
            backdropLevel = level
            light.base.withUnsafeBufferPointer { base in
                set.art.withUnsafeBufferPointer { art in
                    for i in 0..<art.count { backdrop[i] = base[level * n + Int(art[i])] }
                }
            }
        }
        let px = canvas.pixels
        guard px.count == backdrop.count else { return }
        backdrop.withUnsafeBufferPointer { b in
            px.baseAddress!.update(from: b.baseAddress!, count: b.count)
        }
        light.base.withUnsafeBufferPointer { baseAll in
            light.lit.withUnsafeBufferPointer { litAll in
                light.shaft.withUnsafeBufferPointer { shaftAll in
                    light.far.withUnsafeBufferPointer { farAll in
                        set.art.withUnsafeBufferPointer { art in
                            let base = baseAll.baseAddress! + level * n, lit = litAll.baseAddress! + level * n
                            let shaft = shaftAll.baseAddress! + level * n, far = farAll.baseAddress! + level * n
                            let pen = ReefPen(px: px, W: W, H: H, ink: base)
                            let inks = ReefTables(base: base, lit: lit, shaft: shaft, far: far)
                            water.paintShafts(pen, art: art, shaft: shaft, time: time, sun: sun)
                            water.paintSurface(pen, time: time, glint: ReefInk.of("c"))
                            drawFar(pen, inks)
                            water.paintCaustics(pen, art: art, lit: lit, time: time, from: set.solidTop, sun: sun)
                            drawLife(pen, inks)
                            drawFood(pen)
                            motes.draw(pen)
                            drawNear(pen, inks)
                            drawWrasse(pen)
                        }
                    }
                }
            }
        }
    }

    func drawFood(_ p: ReefPen) {
        let m = ReefInk.of("m"), t = ReefInk.of("t")
        for f in food {
            let x = ifloor(f.p.x), y = ifloor(f.p.y)
            p.plot(x, y, m)
            if f.left > 0.5 { p.plot(x + 1, y, t); p.plot(x, y + 1, t) }
        }
    }

    func drawWrasse(_ p: ReefPen) {
        guard wrasseShown > 0 else { return }
        let s = ReefArt.wrasse[Int(time * 6) & 1]
        s.draw(p, x: ifloor(wrasse.x) - s.w / 2, y: ifloor(wrasse.y) - 1, flip: !wrasseRight)
    }
}

/// The four ink tables of the present light.
struct ReefTables {
    let base: UnsafePointer<UInt32>, lit: UnsafePointer<UInt32>
    let shaft: UnsafePointer<UInt32>, far: UnsafePointer<UInt32>
}

/// Small short-lived things: bubbles, sand, ink, crumbs, sparks. A ring: when it is full the oldest
/// gives way, so there is always room for the newest.
struct ReefMotes {
    enum Kind: UInt8 { case bubble, sand, ink, crumb, spark }
    struct Mote {
        var p = Vec2.zero, v = Vec2.zero
        var life = 0.0, span = 1.0
        var kind = Kind.bubble
        var size = 0
    }
    static let cap = 220
    private(set) var all = [Mote](repeating: Mote(), count: cap)
    private var head = 0
    var live: Int { all.reduce(0) { $0 + ($1.life > 0 ? 1 : 0) } }

    mutating func add(_ p: Vec2, _ v: Vec2, life: Double, kind: Kind, size: Int = 0) {
        all[head] = Mote(p: p, v: v, life: life, span: life, kind: kind, size: size)
        head = (head + 1) % ReefMotes.cap
    }

    mutating func update(_ dt: Double) {
        for i in all.indices where all[i].life > 0 {
            var m = all[i]
            m.life -= dt
            switch m.kind {
            case .bubble:
                m.v.y += (-26 - m.v.y) * approach(dt, 0.5)
                m.p.x += sin(m.life * 5 + Double(i)) * 6 * dt
                if m.p.y < 3 { m.life = 0 }
            case .sand:
                m.v.x *= 1 - approach(dt, 0.6)
                m.v.y += 16 * dt
            case .ink:
                m.v = m.v * (1 - approach(dt, 0.5))
            case .crumb:
                m.v = m.v * (1 - approach(dt, 0.4))
            case .spark:
                m.v = m.v * (1 - approach(dt, 1.2))
            }
            m.p += m.v * dt
            all[i] = m
        }
    }

    func draw(_ p: ReefPen) {
        let w = ReefInk.of("w"), W2 = ReefInk.of("W"), c = ReefInk.of("c"), s = ReefInk.of("s"), S = ReefInk.of("S")
        let n = ReefInk.of("n"), K = ReefInk.of("K"), m = ReefInk.of("m"), q = ReefInk.of("q")
        for (i, mote) in all.enumerated() where mote.life > 0 {
            let x = ifloor(mote.p.x), y = ifloor(mote.p.y)
            let t = mote.life / mote.span
            switch mote.kind {
            case .bubble:
                if mote.size >= 2 {
                    p.plot(x, y - 1, W2); p.plot(x - 1, y, W2); p.plot(x + 1, y, c); p.plot(x, y + 1, c); p.plot(x - 1, y - 1, w)
                } else if mote.size == 1 {
                    p.plot(x, y, W2); p.plot(x + 1, y, c); p.plot(x, y - 1, w)
                } else {
                    p.plot(x, y, W2)
                }
            case .sand:
                p.plot(x, y, i & 1 == 0 ? s : S)
                if t > 0.5 { p.plot(x + 1, y, S) }
            case .ink:
                // A cloud that thins as it spreads.
                let r = Int((1 - t) * 5) + 2
                for dy in -r...r {
                    for dx in -r...r where dx * dx + dy * dy <= r * r {
                        if Double(Dither.bayer4[(((y + dy) & 3) << 2) | ((x + dx) & 3)]) < t * 1.2 {
                            p.plot(x + dx, y + dy, (dx + dy) & 1 == 0 ? n : K)
                        }
                    }
                }
            case .crumb:
                p.plot(x, y, mote.size > 0 ? UInt8(truncatingIfNeeded: mote.size) : m)
            case .spark:
                if t > 0.3 || (i + Int(mote.life * 20)) & 1 == 0 { p.plot(x, y, q) }
            }
        }
    }
}
