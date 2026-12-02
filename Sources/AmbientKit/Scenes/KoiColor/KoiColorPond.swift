import Foundation

// STATUS (VX-1035, unit S9 — keep this block true in every commit; a fresh agent adopts from here)
// Design: the scene owns the frozen `KoiPond` (Scenes/Koi, untouched) and steps it; everything else is
//   this folder's. PondBank = the still geography (bank, stones, jetty, lantern, flat stones, reed
//   clumps, a distance-to-land field koi and pads are steered by). ColorWater (PondPaint) = the floor
//   with the bank and its shadows baked in + the light web in pools. PondFlora = tethered pad clusters,
//   blooms on a slow open/shut cycle (shut at night), duckweed, reeds. PondCritters = the animals.
//   KoiPaint = the koi (round face, big eyes that blink, cheeks, whiskers, open mouth, fan tail).
//   Light: the hour (AmbientEnvironment.shared.now, or `hourOverride` in tests) mixes day/dusk/night
//   palettes; clouds and showers as before. Everything is inks in one byte canvas (PondInk), LUT at the end.
//   PondCanopy = a red Japanese maple over the top-left corner (the foreground) and its dappled shadow.
// ADOPTED 2026-11-22 by an Opus successor; the unit's record is `notes/vx-1035/koi-color-handoff.md`
//   (the brief verbatim, the predecessor's handoff, and the successor's log at its end).
// STATE: release build green; main merged in (the `group` line). Red on old PROVEN for the storm's
//   per-click check: on main 386 of 400 clicks took living rings off the water. Rings: past 70 the oldest
//   fade (faster the further over), never more than 120 (the faintest ends). The frog takes its pad's
//   place after the pads move, and climbs onto a pad with a hop. The animals are redrawn at their real
//   size (frog, turtle with red ears, a mallard hen with ducklings, baby koi as tiny outlined fish); the
//   polka-dot tree shade is now the maple and one shadow; the lantern's light trembles on the water in
//   streaks; waterweed sways in the deep middle. LOOKED AT: noon, dusk, night, twelve frames a minute
//   apart on two seeds — full, never empty.
//   Two blue damselflies dart between reed tips and pads by day; a snail creeps round a pad.
// PERF (VX-1002): `--bench` at load ~8, main's koi-color and this one in the same minute: old 0.86–0.88
//   ms a frame, now 0.78–0.80 with everything added; update 0.008 ms a call. Counted over 60→900 s on two
//   seeds (cycles, load-proof): old 3.6–3.8 M a frame, now 3.1 M. Byte-identical trims (koi link row
//   spans, exact radii, hoisting, the web's pool first, Bayer packed, empty sprite bytes skipped eight at
//   a time, the LUT unrolled, the stamper's square from the sprite's farthest corner); the tail fin
//   walked forward (its three overlapping capsules worked each pixel out about three times); the web
//   swept over 24 frames, not 16; the body links multiply by reciprocals.
// TESTS: 419 green in release (KoiUnchangedTests included). Burn-in worst pixel 46% noon, 47% noon with
//   the hand, 39% dusk, 53% night. The click-storm pin is `aClickStormLeavesItWorking`.
//
// SCENE — the koi pond in colour pixel art, seen from straight overhead. It is the `koi` pond itself (a
// `KoiPond` it owns and steps: the same koi, the same swimming, pads, leaves and ripples, from the same
// seed), painted in a fixed palette and set in a garden: a mossy bank with rounded stones along the top
// and right, a jetty, a stone lantern, sandy shallows deepening to teal, clusters of lily pads with
// lotus that open by day, reeds and irises leaning over the water.
//
// The hand: a click drops food — pellets, rings, a splash — and the koi rush to it and gulp; a moving
// pointer is the dragonfly (the cursor is hidden); a resting pointer is the dragonfly settled low over
// the water, dipping its tail, and the koi take it for food — they come, mouths open, lunge, and it hops
// aside (rested over a pad, it lands on the pad instead).
//
// Left alone the light changes: clouds pass, now and then a shower rings the whole pond, a gust brings
// cherry petals the koi rise to, the dragonfly visits by itself, and the hour turns the day to a warm
// dusk and a moonlit night. Nothing under `Scenes/Koi/` is changed, so `koi` stays as it was.
//
// Painting is indexed (PondInk.swift): water, web and floor (PondPaint.swift), koi (KoiPaint.swift), the
// dragonfly (Dragonfly.swift), each into one byte canvas of inks, turned into colours at the end.

public final class KoiColorPond: AmbientScene {
    public static let name = "koi-color"
    public static let summary = "A garden koi pond in colour pixel art: lotus, reeds, a dragonfly; click to feed the koi"
    public static let isColor = true
    public static let group = SceneGroup.water

    let pond: KoiPond
    let size: PixelSize
    let bounds: Vec2
    let unit: Double
    var rng: SplitMix64
    let bank: PondBank
    let flora: PondFlora
    /// The maple leaning over the top-left corner (PondCanopy.swift).
    let canopy: PondCanopy
    let water: ColorWater
    let frame: IndexCanvas
    let painter = KoiPainter()
    let stamper = PondStampPainter()
    /// The frog, the turtle, the ducks and the rest (PondCritters.swift).
    var life = PondWildlife()
    var sprites: [KoiSprite]
    var padSprites: [ColorPadSprite]
    /// Which pads carry a white lotus (the rest are pink).
    let whiteLotus: [Bool]
    /// Koi indices, deepest first (re-sorted in place each frame).
    var order: [Int]
    var dragonfly = Dragonfly()
    let flySeed: UInt64
    let skySeed: UInt64

    // The hand.
    var hand: Vec2?
    var sinceMove = 1e6
    var sinceHand = 1e6
    /// The dragonfly's next visit by itself, in seconds.
    var nextVisit: Double

    // The lure: a floating "leaf" the pond's own koi chase (its steering, its nibble), pinned under the
    // dipping dragonfly and never painted.
    static let lureID = -1
    var lureLive = false
    var recruitIn = 0.0
    /// Per koi: the pond time before which it will not be lured again (it just lunged).
    var ignoreUntil: [Double]
    var wasLured: [Bool]
    /// Per koi: seconds left keeping deep after a pebble startled it.
    var startled: [Double]
    /// Per koi: its depth tier (0 true colours, 1 a shade down, 2 under the water's tint), the tier it is
    /// leaving, and how far through the change it is (a short dissolve, 1 = done).
    var tier: [Int]
    var tierFrom: [Int]
    var tierFade: [Double]

    // The koi's faces: seconds to the next blink, seconds left of one, seconds left with the mouth open.
    var blinkIn: [Double]
    var blinkLeft: [Double]
    var gulpLeft: [Double]

    // Food: pellets are pond leaves (so the pond's own koi chase and nibble them) with ids from here.
    static let pelletBase = 2_000_000
    static let pelletCap = 18
    /// Past this many rings the oldest fade out early (they never pop).
    static let ringCap = 70
    /// And never more than this many: past it the faintest ring ends.
    static let ringLimit = 120
    var faintestCut = 0.0
    var pelletIDs = 0
    var feedIn = 0.0
    /// Per koi: the leaf id it was after at the last step.
    var chasing: [Int]
    /// Pellets eaten so far.
    var eaten = 0

    // The hour of the day, 0 ..< 24: the host's clock, read once a simulated second (tests pin it).
    var hourOverride: Double? { didSet { readClock() } }
    private(set) var hour = 12.0
    var clockIn = 0.0

    // The splash.
    struct Drop { var position: Vec2; var velocity: Vec2; var age = 0.0; let life: Double }
    var drops: [Drop] = []
    struct Splash { var center: Vec2; var age = 0.0 }
    var splashes: [Splash] = []

    // Weather.
    var rain = 0.0              // 0 dry … 1 a steady shower
    var showerLeft = 0.0
    var nextShower: Double

    // Now and then a gust brings cherry petals over the pond. They are the pond's own leaves (they fall,
    // float, draw a curious koi, get nibbled and sink), painted as petals; their ids start here.
    static let petalBase = 1_000_000
    var petalIDs = 0
    var nextPetals: Double
    var gustLeft = 0.0
    var gustWind = Vec2.zero
    var gustCarry = 0.0
    var rainCarry = 0.0

    // The palette as it stands, and its packed lookup.
    var palette = PondPalette.day
    let lut: UnsafeMutablePointer<UInt32>
    var lutKey = -1

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        pond = KoiPond(size: size, seed: seed)
        bounds = pond.bounds
        unit = pond.unit
        bank = PondBank(size: size, unit: unit, seed: seed)
        flora = PondFlora(bank: bank, bounds: bounds, unit: unit, seed: seed)
        canopy = PondCanopy(bounds: bounds, unit: unit, seed: seed)
        // The pond's first draw seeds its water: the same seed here gives the same light web.
        var first = SplitMix64(seed: seed)
        water = ColorWater(size: size, unit: unit, seed: first.next(), bank: bank)
        frame = IndexCanvas(width: size.width, height: size.height)
        rng = SplitMix64(seed: seed ^ 0xC0_10_4B_01)
        flySeed = rng.next()
        skySeed = rng.next()
        sprites = pond.koi.map { KoiSprite(length: $0.length) }
        padSprites = pond.pads.map { ColorPadSprite(pad: $0) }
        whiteLotus = pond.pads.map { $0.seed & 3 == 0 }
        order = Array(pond.koi.indices)
        ignoreUntil = Array(repeating: 0, count: pond.koi.count)
        wasLured = Array(repeating: false, count: pond.koi.count)
        startled = Array(repeating: 0, count: pond.koi.count)
        tier = pond.koi.map { Self.tier(depth: $0.depth, from: $0.depth < 0.29 ? 0 : $0.depth < 0.47 ? 1 : 2) }
        tierFrom = tier
        tierFade = Array(repeating: 1, count: pond.koi.count)
        blinkIn = pond.koi.map { _ in 0 }
        blinkLeft = blinkIn
        gulpLeft = blinkIn
        chasing = pond.koi.map { _ in 0 }
        nextVisit = rng.range(25, 70)
        nextShower = rng.range(420, 1100)
        nextPetals = rng.range(150, 420)
        lut = .allocate(capacity: 256)
        lut.initialize(repeating: 0xFF00_0000, count: 256)
        for i in blinkIn.indices { blinkIn[i] = rng.range(1, 6) }
        // The tethered pads' shadows lie still on the floor: painted in once.
        let padOff = KoiPainter.light * (-7 * unit)
        for p in flora.pads {
            p.sprite.update(pad: p.pad, flower: nil, tone: .pink, style: p.style)
            water.bakeShadow(of: p.sprite, at: p.anchor, dx: Int(padOff.x.rounded()), dy: Int(padOff.y.rounded()))
        }
        readClock()
        setUpWildlife()
    }

    deinit { lut.deallocate() }

    // MARK: The hand

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, bounds.x), clamp(y, 0, bounds.y))
        if let h = hand, h.distance(to: p) < 0.75, dragonfly.mode == .dipping { return } // a twitch, not a move
        hand = p
        sinceMove = 0
        sinceHand = 0
        var d = dragonfly
        if d.mode == .away {
            // In over the nearest edge, straight to the pointer.
            d.position = nearestEdge(to: p, out: 10 * unit)
            d.heading = (p - d.position).heading
            d.altitude = 0.8
        }
        if d.mode != .following {
            d.mode = .following
            d.hover = 0
            d.landed = false
            d.targetAltitude = 0.6
        }
        d.target = p
        dragonfly = d
    }

    public func pointerLeft() {
        // Still, or gone: the dragonfly settles where it is and stays a while, then goes on its way.
        if dragonfly.mode == .following { beginDip(at: dragonfly.target) }
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, bounds.x), clamp(y, 0, bounds.y))
        pointerMoved(x: p.x, y: p.y)
        dropFood(at: p)
        // The splash under it flings the dragonfly up and aside; it comes back to the pointer.
        dragonfly.position += Vec2.angle(rng.range(0, 2 * .pi)) * (6 * unit)
        dragonfly.altitude = 1
        dragonfly.hover = 0
    }

    /// A pinch of food on the water: rings, a small splash, and three or four pellets the koi rush to.
    func dropFood(at p: Vec2) {
        let u = unit
        pond.ripples.append(Ripple(center: p, life: 3.8, speed: 11 * u, strength: 0.85, rings: 3))
        pond.ripples.append(Ripple(center: p, life: 2.8, speed: 7.5 * u, strength: 0.6, rings: 2))
        splashes.append(Splash(center: p))
        if splashes.count > 5 { splashes.removeFirst() }
        for _ in 0..<rng.int(3, 5) where drops.count < 40 {
            let dir = Vec2.angle(rng.range(0, 2 * .pi))
            drops.append(Drop(position: p + dir * (1.5 * u), velocity: dir * (rng.range(18, 40) * u),
                              life: rng.range(0.3, 0.55)))
        }
        // Pads near it rock away.
        let reach = 60 * u
        for i in pond.pads.indices {
            let d = pond.pads[i].position - p
            let dist = d.length
            guard dist < reach, dist > 1e-6 else { continue }
            pond.pads[i].velocity += d.normalized * (1.4 * u * (1 - dist / reach))
        }
        startle(at: p, reach: 46 * u)
        // On the bank it is only a tap.
        guard bank.distance(p) > 3 * u else { return }
        for _ in 0..<rng.int(3, 4) {
            pelletIDs += 1
            let dir = Vec2.angle(rng.range(0, 2 * .pi))
            pond.leaves.append(Leaf(id: Self.pelletBase + pelletIDs, position: p + dir * (rng.range(1.5, 7) * u),
                                    velocity: dir * (3 * u), angle: 0, spin: 0, phase: .floating, altitude: 0,
                                    floatLeft: rng.range(22, 34), length: 2 * u, fallTime: 1, swayPhase: 0))
        }
        // Over the cap the oldest go under (they dissolve, quickly; they never pop).
        var count = pond.leaves.reduce(0) { $0 + ($1.id >= Self.pelletBase && $1.phase == .floating ? 1 : 0) }
        for i in pond.leaves.indices where count > Self.pelletCap {
            guard pond.leaves[i].id >= Self.pelletBase, pond.leaves[i].phase == .floating else { continue }
            pond.leaves[i].phase = .sinking
            count -= 1
        }
        feedIn = 0
    }

    // MARK: Update

    public func update(dt: Double) {
        pond.update(dt: dt)
        keepOffTheBank(dt)
        clockIn -= dt
        if clockIn <= 0 {
            clockIn = 1
            readClock()
        }
        let (duskNow, nightNow) = Self.light(hour: hour)
        // The pads move first, so a frog sitting on one sits where it is now, not a step behind.
        flora.update(dt: dt, time: pond.time, unit: unit, daylight: clamp(1 - 1.3 * nightNow - 0.25 * duskNow, 0, 1))
        updateFeeding(dt)
        updateWildlife(dt)
        // Faces: a blink now and then — more often with the pointer near, looking up at it.
        for (i, k) in pond.koi.enumerated() where i < blinkIn.count {
            let watched = hand.map { sinceHand < 6 && $0.distance(to: k.head) < 70 * unit } ?? false
            blinkIn[i] -= dt * (watched ? 3 : 1)
            blinkLeft[i] -= dt
            if blinkIn[i] <= 0 {
                blinkIn[i] = rng.range(2.5, 7)
                blinkLeft[i] = 0.17
            }
        }
        // A startled koi keeps down a while before the pond's own wish for depth takes it back.
        for (i, k) in pond.koi.enumerated() where startled[i] > 0 {
            startled[i] -= dt
            k.depth += (0.62 - k.depth) * approach(dt, 0.9)
        }
        for (i, k) in pond.koi.enumerated() {
            let want = Self.tier(depth: k.depth, from: tier[i])
            if want != tier[i] {
                tierFrom[i] = tier[i]
                tier[i] = want
                tierFade[i] = 0
            }
            tierFade[i] = min(1, tierFade[i] + dt / 0.6)
        }
        sinceMove += dt
        sinceHand += dt
        if dragonfly.mode == .following, sinceMove > 0.9 { beginDip(at: dragonfly.target) }
        updateDragonfly(dt)
        updateLure(dt)
        updateSplash(dt)
        updateWeather(dt)
        updatePetals(dt)
        // Last, so the bound holds over everything this step added.
        fadeOldRings(dt)
    }

    func readClock() {
        if let h = hourOverride {
            hour = h
            return
        }
        let now = AmbientEnvironment.shared.now
        let s = now.timeIntervalSinceReferenceDate + Double(AmbientEnvironment.shared.timeZone.secondsFromGMT(for: now))
        hour = (s.truncatingRemainder(dividingBy: 86400) + 86400).truncatingRemainder(dividingBy: 86400) / 3600
    }

    /// How much of the dusk's warmth and of the night is on the pond at an hour: night from about nine
    /// to five, easing in and out; the warm light for a couple of hours round sunset, a little at dawn.
    static func light(hour h: Double) -> (dusk: Double, night: Double) {
        let night = h >= 12 ? smoothstep(19.4, 21, h) : 1 - smoothstep(5, 6.5, h)
        let dusk = h >= 12 ? smoothstep(16.8, 18.6, h) * (1 - smoothstep(19.6, 20.9, h))
            : 0.6 * smoothstep(5.2, 6.2, h) * (1 - smoothstep(6.8, 8, h))
        return (dusk, night)
    }

    /// The koi keep off the bank (the shared pond only knows the picture's edges): one headed for land
    /// turns out along the way to open water, and the pond's own drifting pads are nudged off it too.
    func keepOffTheBank(_ dt: Double) {
        for k in pond.koi {
            let L = k.length
            let head = k.head
            let look = head + k.forward * (0.55 * L)
            let margin = 0.42 * L
            let dHead = bank.distance(head), dLook = bank.distance(look)
            let d = min(dLook, dHead + 0.15 * L)
            guard d < margin else { continue }
            let out = bank.away(dLook < dHead ? look : head)
            guard out != .zero else { continue }
            let w = 1 - d / margin
            k.heading += clamp(angleDelta(from: k.heading, to: out.heading) * 3.2, -3.4, 3.4) * w * dt
            // Never aground: on the bank itself it is eased back out.
            if dHead < 2 { k.spine[0] = head + out * (22 * unit * dt) }
        }
        for i in pond.pads.indices {
            let p = pond.pads[i].position
            let d = bank.distance(p) - pond.pads[i].radius
            if d < 4 * unit { pond.pads[i].velocity += bank.away(p) * ((4 * unit - d) * 0.5 * dt) }
        }
    }

    /// Every list is bounded, and nothing pops: past the cap the oldest rings lose their strength over a
    /// fifth of a second and then end, wherever they have got to — the further over, the quicker. Under a
    /// storm of clicks faster than any hand, the list never passes `ringLimit`: what makes room there is
    /// the faintest ring (by then a ring already fading out), never a new one. `faintestCut` keeps the
    /// strongest ring the limit ever had to end (a pin reads it: it must be all but gone).
    func fadeOldRings(_ dt: Double) {
        let over = pond.ripples.count - Self.ringCap
        guard over > 0 else { return }
        let keep = exp(-dt * (1 + Double(over) / 12) / 0.18)
        for i in 0..<over {
            let r = pond.ripples[i]
            let s = r.strength * keep
            pond.ripples[i] = Ripple(center: r.center, age: s < 0.04 ? r.life : r.age, life: r.life, speed: r.speed,
                                     strength: s, rings: r.rings)
        }
        while pond.ripples.count > Self.ringLimit {
            var j = 0, least = Double.infinity
            for (i, r) in pond.ripples.enumerated() {
                let seen = r.strength * max(0, 1 - r.age / r.life)
                if seen < least { least = seen; j = i }
            }
            faintestCut = max(faintestCut, least)
            pond.ripples.remove(at: j)
        }
    }

    /// Food: a koi that lets go of a pellet it had reached has eaten it; free pellets call the nearest
    /// free koi, which rushes over.
    func updateFeeding(_ dt: Double) {
        var any = false
        for i in pond.leaves.indices where pond.leaves[i].id >= Self.pelletBase {
            any = true
            if pond.leaves[i].phase == .sinking { pond.leaves[i].sink += dt * 2.5 }
        }
        for (i, k) in pond.koi.enumerated() where i < chasing.count {
            gulpLeft[i] = max(0, gulpLeft[i] - dt)
            let was = chasing[i]
            if was >= Self.pelletBase, let j = pond.leaves.firstIndex(where: { $0.id == was }) {
                let at = pond.leaves[j].position
                let dist = at.distance(to: k.head)
                if k.interestLeaf != was, dist < 0.42 * k.length {
                    pond.leaves.remove(at: j)
                    gulpLeft[i] = 0.8
                    eaten += 1
                    pond.ripples.append(Ripple(center: at, life: 1.8, speed: 6 * unit, strength: 0.6, rings: 1))
                } else if k.interestLeaf == was, dist > 0.8 * k.length {
                    k.speed = max(k.speed, 0.85 * k.length) // the rush
                }
            }
            chasing[i] = k.interestLeaf ?? 0
        }
        guard any else { return }
        feedIn -= dt
        guard feedIn <= 0 else { return }
        feedIn = 0.25
        for l in pond.leaves where l.id >= Self.pelletBase && l.phase == .floating {
            if pond.koi.contains(where: { $0.interestLeaf == l.id }) { continue }
            var best: (Int, Double)?
            for (i, k) in pond.koi.enumerated() where k.interestLeaf == nil && k.mode != .dart {
                let d = k.head.distance(to: l.position)
                if d < 0.8 * bounds.x, d < (best?.1 ?? .infinity) { best = (i, d) }
            }
            guard let (i, _) = best else { break }
            let k = pond.koi[i]
            k.interestLeaf = l.id
            k.interestLeft = rng.range(9, 14)
            k.mode = .cruise
            k.modeLeft = 12
            k.speed = max(k.speed, 1.1 * k.length)
            chasing[i] = l.id
        }
    }

    /// Whether a koi shows an open mouth: at the surface, on food (or what it takes for food), or gulping.
    func mouthOpen(_ i: Int, _ k: Koi) -> Bool {
        guard k.depth < 0.3 else { return false }
        if i < gulpLeft.count, gulpLeft[i] > 0 { return true }
        if k.mode == .rise, k.gulped { return true }
        guard let id = k.interestLeaf, let l = pond.leaves.first(where: { $0.id == id }) else { return false }
        return l.position.distance(to: k.head) < 0.7 * k.length
    }

    /// A koi's depth tier, with a little hysteresis so one hanging at a border does not flicker.
    static func tier(depth d: Double, from t: Int) -> Int {
        switch t {
        case 0: return d > 0.32 ? (d > 0.5 ? 2 : 1) : 0
        case 1: return d < 0.26 ? 0 : (d > 0.5 ? 2 : 1)
        default: return d < 0.44 ? (d < 0.26 ? 0 : 1) : 2
        }
    }

    func beginDip(at p: Vec2) {
        var d = dragonfly
        // Over a pad it does not dip: it lands there, wings flat, and sits a while.
        if let i = pond.pads.indices.first(where: { pond.pads[$0].position.distance(to: p) < pond.pads[$0].radius * 0.8 }) {
            d.mode = .perched
            d.perchPad = i
            d.perchOffset = (p - pond.pads[i].position).rotated(by: -pond.pads[i].angle)
            d.perchTurn = d.heading - pond.pads[i].angle
            d.landed = false
            d.timer = rng.range(25, 45)
            dragonfly = d
            return
        }
        d.mode = .dipping
        d.target = p
        d.targetAltitude = 0.14
        d.timer = rng.range(30, 50)
        d.tapIn = rng.range(0.4, 1.0)
        dragonfly = d
    }

    func nearestEdge(to p: Vec2, out m: Double) -> Vec2 {
        let candidates = [(p.x, Vec2(-m, p.y)), (bounds.x - p.x, Vec2(bounds.x + m, p.y)),
                          (p.y, Vec2(p.x, -m)), (bounds.y - p.y, Vec2(p.x, bounds.y + m))]
        return candidates.min { $0.0 < $1.0 }!.1
    }

    func somewhere() -> Vec2 {
        Vec2(rng.range(0.12, 0.88) * bounds.x, rng.range(0.14, 0.86) * bounds.y)
    }

    func updateDragonfly(_ dt: Double) {
        var d = dragonfly
        let u = unit
        switch d.mode {
        case .away:
            guard sinceHand > 30, rain < 0.2 else { break }
            nextVisit -= dt
            if nextVisit <= 0 {
                let entry = somewhere()
                d.position = nearestEdge(to: entry, out: 12 * u)
                d.mode = .patrol
                d.legs = rng.int(3, 6)
                d.target = entry
                d.heading = (entry - d.position).heading
                d.altitude = 0.9
                d.targetAltitude = rng.range(0.55, 0.9)
                d.hover = 0
            }
        case .patrol:
            if d.hover <= 0, d.position.distance(to: d.target) < 1.5 {
                d.legs -= 1
                if d.legs <= 0 {
                    if !pond.pads.isEmpty, rng.chance(0.8) {
                        let i = rng.int(0, pond.pads.count - 1)
                        d.mode = .perched
                        d.perchPad = i
                        d.perchOffset = Vec2.angle(rng.range(0, 2 * .pi)) * (pond.pads[i].radius * rng.range(0.25, 0.6))
                        d.perchTurn = rng.range(0, 2 * .pi)
                        d.landed = false
                        d.timer = rng.range(18, 50)
                    } else {
                        d.mode = .leaving
                        d.target = nearestEdge(to: d.position, out: 16 * u)
                        d.targetAltitude = 1
                    }
                } else if rng.chance(0.3) {
                    // A dip: low over the water, a few taps, then on.
                    d.hover = rng.range(2.5, 5)
                    d.targetAltitude = 0.12
                    d.tapIn = rng.range(0.3, 0.8)
                } else {
                    d.hover = rng.range(0.4, 2.2)
                    d.targetAltitude = rng.range(0.5, 0.95)
                    d.target = somewhere()
                }
            }
            if d.hover > 0, d.targetAltitude < 0.3 {
                tapping(&d, dt)
                if d.hover <= dt { d.target = somewhere(); d.targetAltitude = rng.range(0.55, 0.9) }
            }
        case .perched:
            guard pond.pads.indices.contains(d.perchPad) else {
                d.mode = .leaving
                d.target = nearestEdge(to: d.position, out: 16 * u)
                break
            }
            let pad = pond.pads[d.perchPad]
            d.target = pad.position + d.perchOffset.rotated(by: pad.angle)
            if !d.landed {
                d.targetAltitude = 0.3
                if d.position.distance(to: d.target) < 1.2 { d.landed = true }
            } else {
                d.targetAltitude = 0
                d.position = d.target
                d.velocity = .zero
                d.hover = 1
                d.heading = pad.angle + d.perchTurn
                d.timer -= dt
                if d.timer <= 0 {
                    d.mode = .patrol
                    d.landed = false
                    d.legs = rng.int(1, 3)
                    d.target = somewhere()
                    d.targetAltitude = rng.range(0.6, 0.9)
                    d.hover = 0
                }
            }
        case .following:
            if let h = hand { d.target = h }
            // It holds near the pointer and dashes when the pointer gets away from it.
            if d.hover > 0, d.position.distance(to: d.target) > 9 * u { d.hover = 0 }
        case .dipping:
            d.timer -= dt
            tapping(&d, dt)
            if d.position.distance(to: d.target) < 1.5, d.hover <= 0 { d.hover = 0.5 }
            if d.timer <= 0 {
                d.mode = .patrol
                d.legs = rng.int(1, 3)
                d.target = somewhere()
                d.targetAltitude = 0.8
                d.hover = 0
            }
        case .leaving:
            let p = d.position, m = 10 * u
            if p.x < -m || p.y < -m || p.x > bounds.x + m || p.y > bounds.y + m {
                d.mode = .away
                nextVisit = rng.range(70, 220)
            }
        }
        // Rain sends it home (unless it is the pointer's).
        if rain > 0.45, d.mode == .patrol || d.mode == .perched || (d.mode == .dipping && sinceHand > 60) {
            d.mode = .leaving
            d.landed = false
            d.hover = 0
            d.target = nearestEdge(to: d.position, out: 16 * u)
            d.targetAltitude = 1
        }
        if d.present { fly(&d, dt) }
        dragonfly = d
    }

    /// A tap: the tail dips to the water, a tiny ring.
    func tapping(_ d: inout Dragonfly, _ dt: Double) {
        d.tapIn -= dt
        if d.tapIn <= 0 {
            d.tapIn = rng.range(0.7, 1.6)
            d.tap = 1
            let tail = d.position - Vec2.angle(d.heading) * (Dragonfly.tailReach * unit)
            pond.ripples.append(Ripple(center: tail, life: 1.6, speed: 5 * unit, strength: 0.55, rings: 1))
        }
    }

    /// The flight: a dash straight at the target, a dead stop, a hover with a swivel.
    func fly(_ d: inout Dragonfly, _ dt: Double) {
        let u = unit
        let t = pond.time
        d.wingPhase += dt * 2 * .pi * 7.3
        d.tap = max(0, d.tap - dt * 3)
        d.altitude += (d.targetAltitude - d.altitude) * approach(dt, d.mode == .dipping ? 0.5 : 0.35)
        if d.mode == .perched, d.landed { return }
        let toT = d.target - d.position
        let dist = toT.length
        if d.hover > 0 {
            d.hover -= dt
            d.velocity = d.velocity * exp(-dt / 0.07)
            let jitter = Vec2(Noise.wander(t * 1.7, seed: flySeed), Noise.wander(t * 1.7 + 40, seed: flySeed)) * (1.6 * u)
            d.position += (d.velocity + jitter) * dt
            d.heading += Noise.wander(t * 0.6 + 9, seed: flySeed &+ 1) * 1.4 * dt
            // A hovering one drifts back over its spot.
            if dist > 0.5 { d.position += toT * approach(dt, 0.6) }
        } else if dist > 1.2 {
            let top = 190 * u
            let speed = min(dist / 0.11, top)
            let want = toT * (speed / dist)
            d.velocity += (want - d.velocity) * approach(dt, 0.045)
            d.position += d.velocity * dt
            if d.velocity.length > 6 * u {
                d.heading += clamp(angleDelta(from: d.heading, to: d.velocity.heading), -9 * dt, 9 * dt)
            }
        } else {
            d.position = d.target
            d.velocity = .zero
            d.hover = d.mode == .following ? rng.range(0.3, 1.0) : rng.range(0.5, 1.8)
        }
    }

    // MARK: The lure

    var lurePoint: Vec2? {
        let d = dragonfly
        guard d.mode == .dipping, d.altitude < 0.4, d.position.distance(to: d.target) < 4 * unit else { return nil }
        return d.target - Vec2.angle(d.heading) * (Dragonfly.tailReach * unit)
    }

    func updateLure(_ dt: Double) {
        guard let p = lurePoint else {
            if lureLive {
                pond.leaves.removeAll { $0.id == Self.lureID }
                lureLive = false
            }
            for i in wasLured.indices { wasLured[i] = false }
            return
        }
        if let i = pond.leaves.firstIndex(where: { $0.id == Self.lureID }) {
            pond.leaves[i].position = p
            pond.leaves[i].velocity = .zero
            pond.leaves[i].floatLeft = 1e9
        } else {
            pond.leaves.append(Leaf(id: Self.lureID, position: p, velocity: .zero, angle: 0, spin: 0,
                                    phase: .floating, altitude: 0, floatLeft: 1e9, length: 1, fallTime: 1,
                                    swayPhase: 0))
            lureLive = true
            recruitIn = rng.range(0.3, 1.2)
        }
        // A koi that was after it and is not any more has lunged at it: it hops aside, a ring.
        var engaged = 0
        for (i, k) in pond.koi.enumerated() {
            let now = k.interestLeaf == Self.lureID
            if wasLured[i], !now {
                let wait = rng.range(2, 5.5)
                ignoreUntil[i] = pond.time + wait
                if k.head.distance(to: p) < 0.45 * k.length {
                    hop()
                    // It missed: it idles close by, then tries again.
                    if k.mode == .cruise { k.mode = .drift; k.modeLeft = wait + 1 }
                }
            }
            wasLured[i] = now
            if now { engaged += 1 }
        }
        recruitIn -= dt
        guard engaged < 4, recruitIn <= 0 else { return }
        recruitIn = rng.range(0.6, 1.8)
        var best: (Int, Double)?
        for (i, k) in pond.koi.enumerated() where k.interestLeaf == nil && k.mode != .dart && pond.time >= ignoreUntil[i] {
            let dist = k.head.distance(to: p)
            if dist < 0.7 * bounds.x, dist < (best?.1 ?? .infinity) { best = (i, dist) }
        }
        guard let (i, _) = best else { return }
        let k = pond.koi[i]
        k.interestLeaf = Self.lureID
        k.interestLeft = rng.range(9, 16)
        if k.mode == .pause || k.mode == .rise { k.mode = .cruise; k.modeLeft = 12 }
        wasLured[i] = true
    }

    func hop() {
        var d = dragonfly
        d.altitude = 0.7
        d.hover = 0
        let to = d.target + Vec2.angle(rng.range(0, 2 * .pi)) * (rng.range(7, 13) * unit)
        d.target = Vec2(clamp(to.x, 8, bounds.x - 8), clamp(to.y, 8, bounds.y - 8))
        dragonfly = d
    }

    // MARK: Splash and weather

    func updateSplash(_ dt: Double) {
        for i in splashes.indices { splashes[i].age += dt }
        splashes.removeAll { $0.age > 0.45 }
        for i in drops.indices {
            drops[i].age += dt
            drops[i].position += drops[i].velocity * dt
            drops[i].velocity = drops[i].velocity * exp(-dt / 0.35)
            if drops[i].age >= drops[i].life {
                pond.ripples.append(Ripple(center: drops[i].position, life: 1.3, speed: 5 * unit, strength: 0.5, rings: 1))
            }
        }
        drops.removeAll { $0.age >= $0.life }
    }

    func updateWeather(_ dt: Double) {
        nextShower -= dt
        if nextShower <= 0, showerLeft <= 0 {
            showerLeft = rng.range(60, 130)
            nextShower = rng.range(700, 1700)
        }
        let target: Double
        if showerLeft > 0 {
            showerLeft -= dt
            target = showerLeft > 12 ? 1 : 0
        } else { target = 0 }
        rain += (target - rain) * approach(dt, 9)
        guard rain > 0.05 else { return }
        rainCarry += dt * rain * 0.0002 * bounds.x * bounds.y
        while rainCarry >= 1 {
            rainCarry -= 1
            let p = Vec2(rng.range(0, bounds.x), rng.range(0, bounds.y))
            pond.ripples.append(Ripple(center: p, life: rng.range(0.6, 1.1), speed: rng.range(5, 7.5) * unit,
                                       strength: rng.range(0.5, 0.8), rings: rng.chance(0.25) ? 2 : 1))
        }
    }

    func updatePetals(_ dt: Double) {
        nextPetals -= dt
        if nextPetals <= 0, rain < 0.2 {
            nextPetals = rng.range(240, 600)
            gustLeft = rng.range(5, 9)
            gustWind = Vec2.angle(rng.range(0, 2 * .pi)) * (rng.range(9, 15) * unit)
            gustCarry = 0
        }
        guard gustLeft > 0 else { return }
        gustLeft -= dt
        gustCarry += dt * rng.range(1.8, 3.6)
        while gustCarry >= 1 {
            gustCarry -= 1
            // They land along a band across the pond, downwind of where they came in.
            let across = gustWind.normalized.perpendicular
            let mid = Vec2(bounds.x / 2, bounds.y / 2) + gustWind.normalized * rng.range(-0.25, 0.25) * bounds.y
            var p = mid + across * (rng.range(-0.45, 0.45) * min(bounds.x, bounds.y) * 1.4)
            p.x = clamp(p.x, 0.06 * bounds.x, 0.94 * bounds.x)
            p.y = clamp(p.y, 0.06 * bounds.y, 0.94 * bounds.y)
            petalIDs += 1
            pond.leaves.append(Leaf(id: Self.petalBase + petalIDs, position: p,
                                    velocity: gustWind + Vec2.angle(rng.range(0, 2 * .pi)) * (2 * unit),
                                    angle: rng.range(0, 2 * .pi), spin: rng.range(-2.2, 2.2),
                                    floatLeft: rng.range(70, 160), length: rng.range(3.8, 4.8) * unit,
                                    fallTime: rng.range(3, 5.5), swayPhase: rng.range(0, 2 * .pi)))
        }
    }

    /// How much sun is on the water: 1 clear … 0 overcast. Clouds come and go on slow noise; a shower
    /// brings its own.
    var sun: Double {
        let t = pond.time
        let cloud = Noise.smooth(t / 95, seed: skySeed) * 0.75 + Noise.smooth(t / 31 + 7, seed: skySeed &+ 1) * 0.25
        let clouded = smoothstep(0.52, 0.78, cloud)
        return clamp(1 - 0.85 * clouded - rain, 0, 1)
    }

    // MARK: Draw

    public func draw(into canvas: ColorCanvas) {
        let u = unit
        let (duskNow, nightNow) = Self.light(hour: hour)
        let sunNow = sun
        // What reaches the water: the sun through the clouds by day, a little moon at night.
        let light = sunNow * (1 - 0.68 * nightNow) * (1 - 0.2 * duskNow)
        water.refresh(time: pond.time, light: light)
        frame.copy(from: water.layer)
        // On the floor, under everything that swims: the waterweed in the deep.
        flora.paintWeeds(onto: frame, time: pond.time, unit: u)
        if sprites.count != pond.koi.count { sprites = pond.koi.map { KoiSprite(length: $0.length) } }
        if order.count != pond.koi.count { order = Array(pond.koi.indices) }

        // Shadows on the floor: the pads' (surface, so far off), then every koi's (the deeper, the nearer).
        let away = KoiPainter.light * -1
        let reach = 11 * u * (0.35 + 0.65 * light)
        let padOff = away * reach
        let bloom = clamp(1 - 1.3 * nightNow - 0.25 * duskNow, 0, 1)
        for i in pond.pads.indices {
            padSprites[i].update(pad: pond.pads[i], flower: pond.pads[i].flower, tone: whiteLotus[i] ? .white : .pink,
                                 open: bloom)
            padSprites[i].castShadow(at: pond.pads[i].position, onto: frame, floor: water.floor,
                                     dx: Int(padOff.x.rounded()), dy: Int(padOff.y.rounded()))
        }
        // Deepest first.
        for a in 1..<max(1, order.count) {
            var b = a
            while b > 0, pond.koi[order[b - 1]].depth < pond.koi[order[b]].depth { order.swapAt(b - 1, b); b -= 1 }
        }
        for i in order {
            let k = pond.koi[i]
            painter.paint(k, into: sprites[i], blink: i < blinkLeft.count && blinkLeft[i] > 0, mouth: mouthOpen(i, k))
            let off = away * (reach * (0.3 + 0.7 * (1 - min(1, k.depth / 0.7))))
            sprites[i].castShadow(onto: frame, floor: water.floor, dx: Int(off.x.rounded()), dy: Int(off.y.rounded()))
        }
        for i in order {
            let level = Double(tierFrom[i]) + Double(tier[i] - tierFrom[i]) * tierFade[i]
            sprites[i].stamp(onto: frame, water: water.layer, level: Float(level))
        }
        paintUnderwater()

        // The surface: ripples, glints, the floating leaves, the pads, the splash.
        for r in pond.ripples {
            let fade = pow(max(0, 1 - r.age / r.life), 1.6)
            // Rings trail the first at a spacing that grows with the push behind them.
            let spacing = max(3.2, 0.4 * r.speed)
            for k in 0..<r.rings {
                let rad = 1.5 + r.speed * r.age - Double(k) * spacing
                guard rad > 0.5 else { continue }
                frame.ripple(center: r.center, radius: rad, strength: Float(r.strength * fade * (k == 0 ? 1 : 0.55)))
            }
        }
        for g in pond.water.glints where g.age > 0 {
            let v = sin(.pi * g.age / g.life) * light
            guard v > 0.25 else { continue }
            let ink = v > 0.6 ? Ink.causticHi : Ink.caustic
            for dx in 0..<g.length { frame.plot(Int(g.position.x) + dx, Int(g.position.y), ink) }
        }
        for l in pond.leaves where l.phase != .falling && l.id != Self.lureID {
            paintLeaf(l)
        }
        flora.paint(onto: frame)
        for i in pond.pads.indices { padSprites[i].stamp(at: pond.pads[i].position, onto: frame) }
        paintOnTheWater()
        for s in splashes {
            let r = 1 + s.age * 9 * u
            let n = 10
            for j in 0..<n {
                let a = Double(j) / Double(n) * 2 * .pi + s.age * 3
                frame.plot(ifloor(s.center.x + cos(a) * r), ifloor(s.center.y + sin(a) * r * 0.9),
                           s.age < 0.25 ? Ink.white : Ink.causticHi)
            }
        }
        for dr in drops { frame.plot(ifloor(dr.position.x), ifloor(dr.position.y), Ink.causticHi) }

        // The bank back over whatever strayed under it; then what stands on it and leans out from it.
        let land = bank.land.px, dst = frame.px
        for r in bank.runs { (dst + r.start).update(from: land + r.start, count: r.count) }
        let gust = gustLeft > 0 ? 1.0 : rain
        for c in bank.clumps { frame.clump(c, time: pond.time, gust: gust, unit: u, shadow: true) }
        for c in bank.clumps { frame.clump(c, time: pond.time, gust: gust, unit: u, shadow: false) }
        paintOnTheBank(night: nightNow)

        // Above the surface: falling leaves and the dragonfly, each over its shadow.
        for l in pond.leaves where l.phase == .falling {
            frame.leafShadow(l, offset: away * ((2 + 14 * l.altitude) * u))
            paintLeaf(l)
        }
        paintInTheAir(night: nightNow)
        dragonfly.paintShadow(into: frame, unit: u)
        dragonfly.paint(into: frame, unit: u)
        // Nearest of all, the maple's boughs.
        canopy.paint(onto: frame, time: pond.time, gust: gust)

        // Inks to colours.
        refreshPalette(grey: clamp(1 - sunNow, 0, 1), dusk: duskNow, night: nightNow)
        let n = size.count
        let src = frame.px, dst32 = canvas.pixels, lut = self.lut
        // Eight inks a load (VX-1002); the tail one at a time.
        var i = 0
        while i + 8 <= n {
            let w = UnsafeRawPointer(src + i).loadUnaligned(as: UInt64.self)
            dst32[i] = lut[Int(w & 0xFF)]
            dst32[i + 1] = lut[Int((w >> 8) & 0xFF)]
            dst32[i + 2] = lut[Int((w >> 16) & 0xFF)]
            dst32[i + 3] = lut[Int((w >> 24) & 0xFF)]
            dst32[i + 4] = lut[Int((w >> 32) & 0xFF)]
            dst32[i + 5] = lut[Int((w >> 40) & 0xFF)]
            dst32[i + 6] = lut[Int((w >> 48) & 0xFF)]
            dst32[i + 7] = lut[Int(w >> 56)]
            i += 8
        }
        while i < n { dst32[i] = lut[Int(src[i])]; i += 1 }
    }

    func paintLeaf(_ l: Leaf) {
        if l.id >= Self.pelletBase {
            // A food pellet: a brown bead with a lit corner, breaking up as it goes under.
            if l.phase == .sinking, Bayer.at(ifloor(l.position.x), ifloor(l.position.y)) < Float(l.sink) { return }
            let x = ifloor(l.position.x), y = ifloor(l.position.y)
            frame.plot(x, y, Ink.gold)
            frame.plot(x + 1, y, Ink.brown)
            frame.plot(x, y + 1, Ink.brown)
            frame.plot(x + 1, y + 1, Ink.brownSh)
        } else if l.id >= Self.petalBase {
            frame.petal(l)
        } else if l.id % 2 == 0 {
            frame.leaf(l, fill: Ink.gold, edge: Ink.goldSh, rib: Ink.brown)
        } else {
            frame.leaf(l, fill: Ink.hi, edge: Ink.hiSh, rib: Ink.brownSh)
        }
    }

    /// The palette for this light: the hour's (day, through dusk, to night), greyed under cloud. It
    /// moves in small steps, and only then is anything rebuilt.
    func refreshPalette(grey: Double, dusk: Double, night: Double) {
        let g = Int(grey * 32), d = Int(dusk * 32), n = Int(night * 32)
        let key = g | d << 8 | n << 16
        guard key != lutKey else { return }
        lutKey = key
        var p = PondPalette.day
        if d > 0 { p = p.mixed(.dusk, Float(d) / 32) }
        if n > 0 { p = p.mixed(.night, Float(n) / 32) }
        if g > 0 {
            let haze = RGB(hex: 0x1F3236)
            for i in 1..<Ink.count where !Ink.selfLit(i) { p.colors[i] = p.colors[i].mixed(haze, 0.3 * Float(g) / 32) }
        }
        palette = p
        for i in 0..<Ink.count { lut[i] = p.colors[i].packed }
    }
}
