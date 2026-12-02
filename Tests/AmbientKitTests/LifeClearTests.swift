import Foundation
import Testing
@testable import AmbientKit

// life-clear: Conway's Life shown plainly (VX-1035 plan §6 row N7). The rule itself pinned against
// known patterns; the soft border; the gun and its eater; every staged collision; the picture's
// language (bloom, age, ember); the lens; the hand; the acts and the show moving on; the same show at
// any slicing of time; sizes; burn-in; the click storm.

@Suite struct LifeClearTests {
    static let size = PixelSize(width: 576, height: 373)
    static let dt = 1.0 / 12

    static func paint(_ s: LifeClear, into c: ColorCanvas) -> [UInt32] {
        c.clear(.black)
        s.draw(into: c)
        return Array(c.pixels)
    }

    static func run(_ s: LifeClear, seconds: Double, hand: inout WanderPointer?) {
        for _ in 0..<Int((seconds / dt).rounded()) {
            hand?.advance(dt: dt) { e in
                switch e {
                case let .moved(x, y): s.pointerMoved(x: x, y: y)
                case let .clicked(x, y): s.pointerClicked(x: x, y: y)
                case .left: s.pointerLeft()
                }
            }
            s.update(dt: dt)
        }
    }

    static func run(_ s: LifeClear, seconds: Double) {
        var none: WanderPointer?
        run(s, seconds: seconds, hand: &none)
    }

    /// The visible field as rows of "O" and ".".
    static func picture(_ f: ClearField) -> [String] {
        (0..<f.viewRows).map { y in String((0..<f.viewCols).map { f.isAlive($0, y) ? "O" : "." }) }
    }

    static func cells(_ f: ClearField) -> Set<[Int]> {
        var out: Set<[Int]> = []
        for y in 0..<f.viewRows {
            for x in 0..<f.viewCols where f.isAlive(x, y) { out.insert([x, y]) }
        }
        return out
    }

    /// The middle pixel of a visible cell's tile, and its top-left corner pixel.
    static func centre(_ s: LifeClear, _ x: Int, _ y: Int) -> Int {
        (s.originY + y * s.pitch + s.cell / 2) * s.size.width + s.originX + x * s.pitch + s.cell / 2
    }

    static func corner(_ s: LifeClear, _ x: Int, _ y: Int) -> Int {
        (s.originY + y * s.pitch) * s.size.width + s.originX + x * s.pitch
    }

    /// A point in scene pixels inside the visible cell (x, y).
    static func point(_ s: LifeClear, _ x: Int, _ y: Int) -> (x: Double, y: Double) {
        (Double(s.originX + x * s.pitch) + Double(s.cell) / 2, Double(s.originY + y * s.pitch) + Double(s.cell) / 2)
    }

    /// A scene with an empty field and no act coming for a long while.
    static func emptyScene(_ size: PixelSize = LifeClearTests.size) -> LifeClear {
        let s = LifeClear(size: size, seed: 1)
        s.stageAct(.methuselah)
        s.field.emptyView(at: 0)
        return s
    }

    @Test func itIsRegisteredAsAColourScene() {
        let type = SceneRegistry.type(named: "life-clear")
        #expect(type.map { ObjectIdentifier($0) } == ObjectIdentifier(LifeClear.self))
        #expect(LifeClear.isColor)
    }

    // MARK: The rule

    @Test func theRuleIsBornOnThreeAndSurvivesOnTwoOrThree() {
        for n in 0...8 {
            #expect(ClearField.lives(alive: false, neighbours: n) == (n == 3))
            #expect(ClearField.lives(alive: true, neighbours: n) == (n == 2 || n == 3))
        }
    }

    @Test func aBlinkerHasPeriodTwo() {
        let f = ClearField(viewCols: 20, viewRows: 20)
        f.place(ClearLibrary.blinker, atX: 8, y: 9, time: 0)
        let start = Self.cells(f)
        f.step(at: 1)
        #expect(Self.cells(f) == [[9, 8], [9, 9], [9, 10]])
        #expect(f.births == 2 && f.deaths == 2)
        f.step(at: 2)
        #expect(Self.cells(f) == start)
        #expect(f.neighbours(9, 9) == 2)
    }

    @Test func aBlockStandsStillAndAges() {
        let f = ClearField(viewCols: 20, viewRows: 20)
        f.place(ClearLibrary.block, atX: 5, y: 5, time: 0)
        let start = Self.cells(f)
        for g in 1...40 {
            f.step(at: Double(g))
            #expect(Self.cells(f) == start)
            #expect(f.births == 0 && f.deaths == 0)
        }
        #expect(f.age[f.index(5, 5)] == 40)
        #expect(f.population == 4)
    }

    @Test func aGliderMovesOneCellDiagonallyEveryFourGenerations() {
        let f = ClearField(viewCols: 30, viewRows: 30)
        f.place(ClearLibrary.glider, atX: 4, y: 4, time: 0)
        let start = Self.cells(f)
        for step in 1...8 {
            for g in 0..<4 { f.step(at: Double(step * 4 + g)) }
            #expect(Self.cells(f) == Set(start.map { [$0[0] + step, $0[1] + step] }))
        }
        // And the other three headings go their own ways.
        for (dx, dy) in [(-1, 1), (1, -1), (-1, -1)] {
            let g = ClearField(viewCols: 30, viewRows: 30)
            g.place(ClearLibrary.glider(dx: dx, dy: dy), atX: 13, y: 13, time: 0)
            let before = Self.cells(g)
            for k in 0..<8 { g.step(at: Double(k)) }
            #expect(Self.cells(g) == Set(before.map { [$0[0] + 2 * dx, $0[1] + 2 * dy] }))
        }
    }

    @Test func theSpaceshipsCrossAtHalfTheSpeedOfLight() {
        for ship in ClearLibrary.ships {
            let f = ClearField(viewCols: 50, viewRows: 20)
            f.place(ship, atX: 36, y: 7, time: 0)
            let start = Self.cells(f)
            for g in 0..<20 { f.step(at: Double(g)) }
            #expect(Self.cells(f) == Set(start.map { [$0[0] - 10, $0[1]] }))
        }
    }

    /// Gosper's gun: its own cells repeat every 30 generations, and it has fired a glider each time.
    @Test func theGunHasPeriodThirty() {
        let f = ClearField(viewCols: 80, viewRows: 60)
        f.place(ClearLibrary.gun, atX: 4, y: 4, time: 0)
        func gunCells() -> Set<[Int]> { Self.cells(f).filter { $0[1] < 15 && $0[0] < 42 } }
        var seen: [Set<[Int]>] = []
        var populations: [Int] = []
        for g in 1...150 {
            f.step(at: Double(g))
            if g >= 60 { seen.append(gunCells()); populations.append(f.population) }
        }
        for i in 0..<(seen.count - 30) { #expect(seen[i] == seen[i + 30]) }
        #expect((1..<30).allSatisfy { seen[0] != seen[$0] })
        // Five more cells — one more glider — every period, while none has reached an edge.
        #expect(populations[30] - populations[0] == 5)
        #expect(populations[60] - populations[30] == 5)
    }

    // MARK: The soft border

    /// Gliders and ships that leave the visible field are gone for good: with a gun firing off the
    /// edge, the field settles into the gun's own period, with no wreckage creeping back.
    @Test func travellersLeaveByTheSoftBorderAndNothingComesBack() {
        let f = ClearField(viewCols: 60, viewRows: 44)
        f.place(ClearLibrary.gun, atX: 4, y: 4, time: 0)
        var history: [[String]] = []
        for g in 1...900 {
            f.step(at: Double(g))
            f.retire(at: Double(g))
            if g > 600 { history.append(Self.picture(f)) }
        }
        for i in 0..<(history.count - 30) { #expect(history[i] == history[i + 30]) }
        // A ship flying straight out is gone too.
        let s = ClearField(viewCols: 40, viewRows: 20)
        s.place(ClearLibrary.heavyweightShip, atX: 20, y: 7, time: 0)
        for g in 1...200 { s.step(at: Double(g)); s.retire(at: Double(g)) }
        #expect(s.population == 0)
        #expect(!s.alive.contains(1))
    }

    @Test func theGunFeedsTheEaterForever() {
        let f = ClearField(viewCols: 90, viewRows: 60)
        let near = ClearComposer.eaterNearGun
        for k in [0, 7, 22] {
            f.emptyView(at: 0)
            f.emptyMargin(at: 0)
            f.place(ClearLibrary.gun, atX: 4, y: 4, time: 0)
            let ex = 4 + near.x + k, ey = 4 + near.y + k
            f.place(ClearLibrary.eater, atX: ex, y: ey, time: 0)
            var populations: [Int] = []
            for g in 1...900 {
                f.step(at: Double(g))
                if g > 600 { populations.append(f.population) }
            }
            for i in 0..<(populations.count - 30) { #expect(populations[i] == populations[i + 30]) }
            #expect(Set(populations).count > 1)
            // Nothing gets past the eater.
            #expect(Self.cells(f).allSatisfy { $0[0] < ex + 6 && $0[1] < ey + 6 }, "k = \(k)")
        }
    }

    @Test func everyStagedCollisionMakesWhatItSays() {
        for c in ClearComposer.collisionTable {
            for (mirror, flip) in [(false, false), (true, false), (false, true), (true, true)] {
                let f = ClearField(viewCols: 70, viewRows: 60)
                for var e in ClearComposer.gliders(of: c, meetingAtX: 33, y: 28) {
                    if mirror { e.x = 70 - e.x - 3; e.pattern = e.pattern.mirrored }
                    if flip { e.y = 60 - e.y - 3; e.pattern = e.pattern.flipped }
                    f.place(e.pattern, atX: e.x, y: e.y, time: 0)
                }
                #expect(f.population == 10)
                let meet = 4 * ClearComposer.collisionApproach
                for g in 1...(meet + 140) {
                    f.step(at: Double(g))
                    // From the meeting on, the pair and its wreck stay inside the reach the table gives.
                    guard !mirror, !flip, g >= meet else { continue }
                    for cell in Self.cells(f) {
                        #expect(c.reach.contains(cell[0] - 33, cell[1] - 28), "\(c) at generation \(g)")
                    }
                }
                #expect(f.population == c.settles, "\(c)")
                f.step(at: 0)
                f.step(at: 0)
                #expect(f.population == c.settles, "\(c)")
            }
        }
    }

    /// The collisions keep to their own ground: run together, every pair leaves exactly what it leaves
    /// when it runs alone — no glider strays into a neighbour's wreck — at every size, in every mirroring
    /// the composer deals; and the Pro's field holds at least six of them.
    @Test(arguments: SoakLength.some(LifeClearTests.stagingSizes))
    func theCollisionsKeepToTheirOwnGround(size: PixelSize) {
        let probe = LifeClear(size: size, seed: 1)
        let cols = probe.field.viewCols, rows = probe.field.viewRows
        var composer = ClearComposer(cols: cols, rows: rows)
        var rng = SplitMix64(seed: 11)
        func settle(_ exhibits: [ClearExhibit], until end: Int) -> Set<[Int]> {
            let f = ClearField(viewCols: cols, viewRows: rows)
            var next = 0
            for g in 0..<end {
                while next < exhibits.count, exhibits[next].at <= g {
                    f.place(exhibits[next].pattern, atX: exhibits[next].x, y: exhibits[next].y, time: Double(g))
                    next += 1
                }
                f.step(at: Double(g + 1))
                f.retire(at: Double(g + 1))
            }
            return Self.cells(f)
        }
        for round in 0..<SoakLength.count(5) {
            let act = composer.compose(.collisions, rng: &rng)
            let pairs = stride(from: 0, to: act.exhibits.count, by: 2).map { Array(act.exhibits[$0..<($0 + 2)]) }
            #expect(pairs.allSatisfy { $0[0].at == $0[1].at })
            #expect(pairs.count >= (size.width >= 400 ? 6 : 2), "\(size): \(pairs.count) pairs")
            // An even generation, so blinkers stand the same way in every run.
            let end = act.hold - act.hold % 2
            var alone: Set<[Int]> = []
            for p in pairs { alone.formUnion(settle(p, until: end)) }
            #expect(settle(act.exhibits, until: end) == alone, "\(size), round \(round)")
        }
    }

    // MARK: The picture's language

    @Test func aBirthBloomsFromTheCentreAndCoolsWithAge() {
        let s = Self.emptyScene()
        let c = ColorCanvas(size: Self.size)
        let tile = Self.paint(s, into: c)[Self.centre(s, 30, 20)]
        s.field.place(ClearLibrary.block, atX: 30, y: 20, time: s.clock)
        // At once: a spark at the centre, the tile's corner still ground.
        var px = Self.paint(s, into: c)
        #expect(px[Self.centre(s, 30, 20)] == ClearInk.ramp[ClearInk.flash].packed)
        #expect(px[Self.corner(s, 30, 20)] == tile)
        // A quarter second on: the whole square, warm and bright.
        s.update(dt: 0.24)
        px = Self.paint(s, into: c)
        #expect(px[Self.corner(s, 30, 20)] == px[Self.centre(s, 30, 20)])
        #expect(RGB(packed: px[Self.centre(s, 30, 20)]).luminance > 0.6)
        // Generation by generation it cools; it never warms again.
        var lastInk = 0
        var inksSeen: Set<UInt32> = []
        for _ in 0..<(70 * 3) {
            s.update(dt: Self.dt)
            let p = Self.paint(s, into: c)[Self.centre(s, 30, 20)]
            inksSeen.insert(p)
            let ink = ClearInk.ramp.firstIndex { $0.packed == p } ?? -1
            #expect(ink >= min(lastInk, ClearInk.oldest))
            lastInk = max(lastInk, ink)
        }
        #expect(inksSeen.count >= 9)
        // A still life ends dim and cool: nothing bright stands still.
        let old = RGB(packed: Self.paint(s, into: c)[Self.centre(s, 30, 20)])
        #expect(old.luminance < 0.4)
        #expect(old.b > old.r && old.b > old.g)
    }

    @Test func aDeathShrinksOutAndLeavesAnEmberThatFades() {
        let s = Self.emptyScene()
        let c = ColorCanvas(size: Self.size)
        let tile = Self.paint(s, into: c)[Self.centre(s, 30, 20)]
        // One cell alone dies at the next generation.
        s.field.set(30, 20, at: s.clock)
        var px = Self.paint(s, into: c)
        var steps = 0
        while s.field.isAlive(30, 20), steps < 20 { s.update(dt: 0.05); steps += 1 }
        #expect(!s.field.isAlive(30, 20))
        s.update(dt: 0.03)
        px = Self.paint(s, into: c)
        // Shrinking: the centre still wears the cell's ink, the corner already the hottest ember.
        #expect(px[Self.corner(s, 30, 20)] == ClearInk.embers[0].packed)
        #expect(px[Self.centre(s, 30, 20)] != ClearInk.embers[0].packed)
        s.update(dt: 0.4)
        px = Self.paint(s, into: c)
        #expect(px[Self.centre(s, 30, 20)] == ClearInk.embers[0].packed)
        // The ember cools through its inks and is gone inside ten seconds; it is never bright.
        var seen: [UInt32] = []
        for _ in 0..<100 {
            s.update(dt: 0.1)
            let p = Self.paint(s, into: c)[Self.centre(s, 30, 20)]
            if seen.last != p { seen.append(p) }
            #expect(RGB(packed: p).luminance < 0.3)
        }
        #expect(seen.count == ClearInk.embers.count + 1)
        #expect(seen.last == tile)
    }

    /// A glider leaves a trail of embers behind it: where it has been stays readable.
    @Test func aGliderDrawsAFadingTrail() {
        let s = Self.emptyScene()
        let c = ColorCanvas(size: Self.size)
        s.field.place(ClearLibrary.glider, atX: 20, y: 20, time: s.clock)
        Self.run(s, seconds: 6)
        let px = Self.paint(s, into: c)
        let embers = Set(ClearInk.embers.map(\.packed))
        var trail = 0
        for y in 18..<30 {
            for x in 18..<30 where embers.contains(px[Self.centre(s, x, y)]) { trail += 1 }
        }
        #expect(trail >= 12)
        #expect(s.field.population == 5)
    }

    // MARK: The lens

    @Test func theLensCountsTheNeighboursAndMarksTheFate() {
        let s = Self.emptyScene()
        let c = ColorCanvas(size: Self.size)
        // An L of three: the empty corner cell has three neighbours and will be born.
        s.field.set(30, 20, at: 0); s.field.set(31, 20, at: 0); s.field.set(30, 21, at: 0)
        let bare = Self.paint(s, into: c)
        let p = Self.point(s, 31, 21)
        s.pointerMoved(x: p.x, y: p.y)
        // Step the clock without reaching a generation, so the lens fades in and nothing else changes.
        s.update(dt: 0.2)
        #expect(s.lensPresence > 0.7)
        #expect(s.field.neighbours(31, 21) == 3)
        let lit = Self.paint(s, into: c)
        #expect(lit != bare)
        // The fate ring runs in the gap round the centre cell: gold, for a birth.
        let ringPixel = (s.originY + 21 * s.pitch - 1) * s.size.width + s.originX + 31 * s.pitch + 1
        let ring = RGB(packed: lit[ringPixel])
        #expect(ring.r > 200 && ring.g > 150 && ring.b < 140)
        // The seed at the centre of the cell about to be born.
        #expect(lit[Self.centre(s, 31, 21)] != bare[Self.centre(s, 31, 21)])
        // Away from the neighbourhood and its digit nothing is touched.
        var touched = 0
        for i in 0..<lit.count where lit[i] != bare[i] { touched += 1 }
        #expect(touched < 6 * s.pitch * s.pitch + 200)
        // When the pointer leaves, the lens fades away.
        s.pointerLeft()
        s.field.emptyView(at: s.clock)
        Self.run(s, seconds: 12)
        let after = Self.paint(s, into: c)
        #expect(s.lensPresence == 0)
        #expect(after[ringPixel] == ClearInk.gap.packed)
    }

    /// Left alone, the lens visits by itself now and then — always a quiet cell, never while a hand is
    /// on the field — so the counting can be seen without touching anything.
    @Test func theGuideVisitsQuietCellsWhileNoHandIsOnTheField() {
        let s = LifeClear(size: Self.size, seed: 2)
        s.stageAct(.gun)
        var visits = 0, shown = 0.0
        var last: (x: Int, y: Int)?
        for _ in 0..<Int(120 / Self.dt) {
            s.update(dt: Self.dt)
            if s.guidePresence > 0.5 { shown += Self.dt }
            if let c = s.guideCell, last == nil || last! != c {
                visits += 1
                // A quiet cell: alive and old, or empty beside one that is.
                #expect(s.field.anyAlive(near: c.x, c.y, within: 1))
            }
            last = s.guideCell
        }
        #expect(visits >= 3 && visits <= 8)
        #expect(shown > 10 && shown < 60)
        // A hand on the field sends the guide away.
        while s.guideCell == nil || s.guidePresence < 0.9 { s.update(dt: Self.dt) }
        s.pointerMoved(x: 100, y: 100)
        Self.run(s, seconds: 2)
        #expect(s.guideCell == nil && s.guidePresence == 0)
        s.pointerMoved(x: 101, y: 100)
        Self.run(s, seconds: 60)
        #expect(s.guideCell == nil)
    }

    // MARK: The hand

    @Test func aClickTogglesTheCellUnderIt() {
        let s = Self.emptyScene()
        s.field.place(ClearLibrary.block, atX: 30, y: 20, time: 0)
        let near = Self.point(s, 33, 20)
        s.pointerClicked(x: near.x, y: near.y)
        #expect(s.field.isAlive(33, 20))
        s.pointerClicked(x: near.x, y: near.y)
        #expect(!s.field.isAlive(33, 20))
        #expect(s.field.diedAt[s.field.index(33, 20)] == s.clock)
        let on = Self.point(s, 30, 20)
        s.pointerClicked(x: on.x, y: on.y)
        #expect(!s.field.isAlive(30, 20))
        #expect(s.field.population == 3)
    }

    @Test func aClickOnFarEmptyGroundSetsDownAGliderHeadingForTheCentre() {
        for (cx, cy, dx, dy) in [(10, 8, 1, 1), (80, 8, -1, 1), (10, 50, 1, -1), (80, 50, -1, -1)] {
            let s = Self.emptyScene()
            let p = Self.point(s, cx, cy)
            s.pointerMoved(x: p.x, y: p.y)
            s.pointerClicked(x: p.x, y: p.y)
            s.update(dt: 0.2)
            #expect(s.field.population == 5)
            let before = Self.cells(s.field)
            let from = s.field.generation
            while s.field.generation < from + 16 { s.update(dt: Self.dt) }
            #expect(Self.cells(s.field) == Set(before.map { [$0[0] + 4 * dx, $0[1] + 4 * dy] }))
        }
    }

    /// A slow sweep after a click draws, cell by cell, as a hand drawing does (the clock advances between
    /// the moves, as frames do); the pen runs out; a pointer that only moves draws nothing.
    @Test func aClickAndSweepDrawsALine() {
        let s = Self.emptyScene()
        let a = Self.point(s, 20, 20)
        s.pointerMoved(x: a.x, y: a.y)
        s.pointerClicked(x: a.x, y: a.y)
        for x in 21...28 {
            let p = Self.point(s, x, 20)
            s.pointerMoved(x: p.x, y: p.y)
            s.update(dt: 1.0 / 24)
        }
        // Every cell along the sweep was born (Life has been at work on the line since).
        #expect((20...28).allSatisfy { s.field.bornAt[s.field.index($0, 20)] >= 0 })
        // The pen runs out: a sweep never floods the field.
        let t = Self.emptyScene()
        t.pointerClicked(x: a.x, y: a.y)
        var drawn = 0
        for x in 21...90 {
            let p = Self.point(t, x, 20)
            t.pointerMoved(x: p.x, y: p.y)
            t.update(dt: 1.0 / 24)
            if t.field.bornAt[t.field.index(x, 20)] > 0 { drawn = x - 20 }
        }
        #expect(drawn == LifeClear.penCells)
        // A pointer that only moves draws nothing.
        let u = Self.emptyScene()
        for x in 10...60 {
            let p = Self.point(u, x, 30)
            u.pointerMoved(x: p.x, y: p.y)
            u.update(dt: 1.0 / 24)
        }
        #expect(u.field.population == 0)
    }

    /// The host says when the button goes down, never when it comes up, so a click followed by the hand
    /// moving on must not read as a drag: going fast, the pen lifts at once and nothing is drawn — the
    /// click itself still answers — and a click on far empty ground still sets down its glider.
    @Test func aClickThenAHandMovingOnDrawsNothing() {
        // The same click, the hand then resting or leaving fast: the field is the same either way.
        func field(leaving: Bool) -> [String] {
            let s = Self.emptyScene()
            s.field.place(ClearLibrary.block, atX: 30, y: 20, time: 0)
            let at = Self.point(s, 33, 21)
            s.pointerMoved(x: at.x, y: at.y)
            s.pointerClicked(x: at.x, y: at.y)
            #expect(s.field.isAlive(33, 21))
            // Away at about 70 cells a second, a frame at a time.
            for k in 1...8 {
                if leaving {
                    let p = Self.point(s, 33 + 6 * k, 21 + k)
                    s.pointerMoved(x: p.x, y: p.y)
                }
                s.update(dt: 1.0 / 12)
            }
            return Self.picture(s.field)
        }
        #expect(field(leaving: true) == field(leaving: false))
        // On far empty ground: the glider comes, however fast the hand leaves.
        let g = Self.emptyScene()
        let far = Self.point(g, 12, 10)
        g.pointerMoved(x: far.x, y: far.y)
        g.pointerClicked(x: far.x, y: far.y)
        for k in 1...4 {
            let p = Self.point(g, 12 + 7 * k, 10 + 3 * k)
            g.pointerMoved(x: p.x, y: p.y)
            g.update(dt: 1.0 / 12)
        }
        #expect(g.field.population == 5)
    }

    // MARK: The acts

    @Test(arguments: SceneSizeTests.paneSizes)
    func everyActIsSetDownInsideTheFieldWithRoom(size: PixelSize) {
        let s = LifeClear(size: size, seed: 4)
        var composer = ClearComposer(cols: s.field.viewCols, rows: s.field.viewRows)
        var rng = SplitMix64(seed: 77)
        #expect(composer.repertoire.count >= 3)
        if size.width >= 245 { #expect(composer.repertoire.count == ClearActKind.allCases.count) }
        for kind in composer.repertoire {
            for _ in 0..<12 {
                let act = composer.compose(kind, rng: &rng)
                #expect(!act.exhibits.isEmpty)
                #expect(act.hold > 0 && act.limit >= act.hold)
                #expect(act.exhibits.count <= 40)
                for e in act.exhibits {
                    #expect(e.x >= 0 && e.y >= 0 && e.x + e.pattern.width <= s.field.viewCols
                        && e.y + e.pattern.height <= s.field.viewRows, "\(kind) at \(size)")
                    #expect(e.at >= 0 && e.at < act.limit)
                }
                // Exhibits that share the field at the same time never touch (ships follow one
                // another down a lane, and a collision's two gliders are meant to meet).
                guard kind != .fleet, kind != .collisions else { continue }
                for (i, a) in act.exhibits.enumerated() {
                    for b in act.exhibits[(i + 1)...] {
                        #expect(!a.rect.grown(1).intersects(b.rect), "\(kind) at \(size)")
                    }
                }
            }
        }
    }

    /// Each act, played alone from an empty field: what it stages is really there.
    @Test func theActsStageWhatTheyPromise() {
        // The gun act: after a while there is a steady stream and the population has stopped growing.
        let g = LifeClear(size: Self.size, seed: 2)
        g.stageAct(.gun)
        Self.run(g, seconds: 100)
        #expect(g.stage.act.kind == .gun)
        let a = g.field.population
        Self.run(g, seconds: 30)
        #expect(abs(g.field.population - a) <= 12)
        #expect(a > 60)
        // The fleet: ships are crossing, and they leave without wreckage.
        let f = LifeClear(size: Self.size, seed: 2)
        f.stageAct(.fleet)
        Self.run(f, seconds: 60)
        #expect(f.field.population > 20 && f.field.population < 220)
        // The puffer leaves blocks behind it: old cells in two rows.
        let p = LifeClear(size: Self.size, seed: 2)
        p.stageAct(.puffer)
        Self.run(p, seconds: 40)
        var old = 0
        for y in 0..<p.field.viewRows {
            for x in 0..<p.field.viewCols where p.field.isAlive(x, y) && p.field.age[p.field.index(x, y)] > 40 { old += 1 }
        }
        #expect(old >= 24)
        // The collisions act ends with every stall holding what its pair made.
        let c = LifeClear(size: Self.size, seed: 2)
        c.stageAct(.collisions)
        let pairs = c.stage.act.exhibits.count / 2
        #expect(pairs >= 4)
        #expect(pairs >= 6)
        // The last pair has met and its wreck is settling; the gallery is still standing.
        Self.run(c, seconds: Double((pairs - 1) * ClearComposer.collisionEvery + 4 * ClearComposer.collisionApproach + 50) * LifeClear.period)
        #expect(c.stage.act.kind == .collisions && c.stage.phase == .playing)
        #expect(c.field.population > 0 && c.field.population <= pairs * 18)
    }

    static let stagingSizes = [PixelSize(width: 576, height: 373), PixelSize(width: 245, height: 160),
                               PixelSize(width: 864, height: 559), PixelSize(width: 490, height: 319)]

    /// A ship flips over every two generations and sweeps seven rows; the fleet's lanes leave two clear
    /// rows each side of that sweep, so every ship crosses and every piece of furniture between the lanes
    /// is still standing, untouched, when the last ship has gone. (Red at thirteen-row lanes: a cell in
    /// the one gap row counted the ship and a beehive both, and the act went to chaos.)
    @Test(arguments: SoakLength.some(LifeClearTests.stagingSizes))
    func theFleetPassesWithoutTouchingTheFurniture(size: PixelSize) {
        for seed in SoakLength.some(Array(UInt64(1)...4)) {
            let s = LifeClear(size: size, seed: seed)
            s.stageAct(.fleet)
            let act = s.stage.act
            let shipShapes = ClearLibrary.ships.flatMap { [$0, $0.mirrored, $0.flipped, $0.mirrored.flipped] }
            let furniture = act.exhibits.filter { !shipShapes.contains($0.pattern) }
            let launches = act.exhibits.filter { shipShapes.contains($0.pattern) }
            #expect(furniture.count >= 3 && launches.count >= 6, "\(size) seed \(seed)")
            // The last ship launched, crossed the whole field and gone out by the far side.
            let gone = (launches.map(\.at).max() ?? 0) + 2 * s.field.viewCols + 24
            var peak = 0
            while s.stage.actGeneration < gone {
                s.update(dt: LifeClear.period)
                peak = max(peak, s.field.population)
            }
            #expect(s.stage.phase == .playing && s.stage.act.kind == .fleet)
            let standing = furniture.reduce(0) { $0 + $1.pattern.population }
            #expect(s.field.population == standing, "\(size) seed \(seed)")
            for e in furniture {
                for y in 0..<e.pattern.height {
                    for x in 0..<e.pattern.width where e.pattern.at(x, y) {
                        #expect(s.field.isAlive(e.x + x, e.y + y), "\(size) seed \(seed): furniture at \(e.x), \(e.y)")
                    }
                }
            }
            #expect(peak < standing + 4 * 30, "\(size) seed \(seed)")
        }
    }

    /// The gun and the clockwork set their pieces down with room for every phase: once everything is
    /// down (and the gun's stream has reached its eater) the whole field repeats with the common period of
    /// its pieces — 30 generations for the gun, its pulsar and pentadecathlon; 120 for the clockwork's
    /// periods 2, 3, 8 and 15 — so no exhibit ever touches another. Each act is laid on a bare field
    /// exactly as the stage lays it, every mirroring the composer deals.
    @Test(arguments: SoakLength.some(LifeClearTests.stagingSizes))
    func theStagedPiecesKeepTheirOwnTime(size: PixelSize) {
        let probe = LifeClear(size: size, seed: 1)
        let cols = probe.field.viewCols, rows = probe.field.viewRows
        var composer = ClearComposer(cols: cols, rows: rows)
        var rng = SplitMix64(seed: 5)
        for (kind, period) in [(ClearActKind.gun, 30), (.clockwork, 120)] {
            for round in 0..<SoakLength.count(6) {
                let act = composer.compose(kind, rng: &rng)
                let f = ClearField(viewCols: cols, viewRows: rows)
                var next = 0, g = 0
                func generation() {
                    while next < act.exhibits.count, act.exhibits[next].at <= g {
                        let e = act.exhibits[next]
                        f.place(e.pattern, atX: e.x, y: e.y, time: Double(g))
                        next += 1
                    }
                    g += 1
                    f.step(at: Double(g))
                    f.retire(at: Double(g))
                }
                let from = (act.exhibits.map(\.at).max() ?? 0) + (kind == .gun ? 360 : 40)
                #expect(from < act.hold, "\(kind) \(size)")
                while g < from { generation() }
                var first: [[String]] = []
                for _ in 0..<period {
                    first.append(Self.picture(f))
                    generation()
                }
                var same = 0
                for k in 0..<period {
                    if Self.picture(f) == first[k] { same += 1 }
                    generation()
                }
                #expect(same == period, "\(kind) at \(size), round \(round): \(same) of \(period) generations repeat")
            }
        }
    }

    /// Over twenty minutes the show moves from act to act, through every kind, the field cleared
    /// between; it is never crowded and never empty for long.
    @Test func theShowMovesFromActToAct() {
        let s = LifeClear(size: Self.size, seed: 9)
        var kinds: Set<ClearActKind> = []
        var emptyRun = 0.0, longestEmpty = 0.0, peak = 0
        var clearings = 0
        var wasClearing = false
        for _ in 0..<Int(SoakLength.seconds(40 * 60) / Self.dt) {
            s.update(dt: Self.dt)
            kinds.insert(s.stage.act.kind)
            peak = max(peak, s.field.population)
            emptyRun = s.field.population == 0 ? emptyRun + Self.dt : 0
            longestEmpty = max(longestEmpty, emptyRun)
            let clearing = s.stage.phase != .playing
            if clearing, !wasClearing { clearings += 1 }
            wasClearing = clearing
        }
        print("life-clear over 40 min: \(s.stage.actsPlayed) acts, \(kinds.count) kinds, peak population \(peak), longest empty \(longestEmpty) s")
        if SoakLength.provesBars {
            #expect(s.stage.actsPlayed >= 8)
            #expect(kinds.count == ClearActKind.allCases.count)
            #expect(clearings >= s.stage.actsPlayed)
        }
        #expect(longestEmpty < 6)
        #expect(Double(peak) < 0.12 * Double(s.field.viewCols * s.field.viewRows))
    }

    @Test func theClearingWaveEmptiesTheFieldAndANewActBegins() {
        let s = LifeClear(size: Self.size, seed: 5)
        s.stageAct(.clockwork)
        Self.run(s, seconds: 20)
        #expect(s.field.population > 60)
        let before = s.stage.actsPlayed
        s.stage.endAct(s.field)
        #expect(s.stage.phase == .clearing(0))
        // Part-way through, part of the field is cleared and part still stands, and the front is drawn:
        // a band of lit tiles just where the wave is ending cells.
        Self.run(s, seconds: Double(ClearStage.waveGenerations) * LifeClear.period / 2)
        #expect(s.field.population > 0)
        let c = ColorCanvas(size: Self.size)
        let sheen = Set(ClearInk.sheen.map(\.packed))
        let lit = Self.paint(s, into: c).filter { sheen.contains($0) }.count
        #expect(lit > 20 * s.cell * s.cell)
        if let front = s.stage.waveFront(at: s.clock, period: LifeClear.period) {
            #expect(front > 0.3 && front < 0.7)
            for y in 0..<s.field.viewRows {
                for x in 0..<s.field.viewCols where s.stage.waveDistance(x, y) < front - 0.05 {
                    #expect(!s.field.isAlive(x, y), "alive behind the front at \(x), \(y)")
                }
            }
        } else {
            Issue.record("no front mid-wave")
        }
        Self.run(s, seconds: Double(ClearStage.waveGenerations) * LifeClear.period / 2 + 0.5)
        #expect(s.field.population == 0)
        #expect(!s.field.alive.contains(1))
        Self.run(s, seconds: Double(ClearStage.restGenerations) * LifeClear.period + 0.5)
        #expect(s.stage.actsPlayed == before + 1)
        #expect(s.stage.phase == .playing)
        #expect(s.field.population > 0)
        #expect(s.stage.waveFront(at: s.clock, period: LifeClear.period) == nil)
        #expect(!Self.paint(s, into: c).contains { sheen.contains($0) })
    }

    // MARK: Time

    /// The show is a function of the scene's accumulated time: however `dt` is sliced (a slow frame, the
    /// Director's 1/15 s slices at 32×), the same generations happen and the same acts follow.
    @Test func theShowIsTheSameHoweverTimeIsSliced() {
        func field(after generations: Int, dt: Double) -> ([String], ClearActKind, Int) {
            let s = LifeClear(size: Self.size, seed: 6)
            while s.field.generation < generations { s.update(dt: dt) }
            return (Self.picture(s.field), s.stage.act.kind, s.stage.actsPlayed)
        }
        let generations = SoakLength.count(2600)
        let a = field(after: generations, dt: 1.0 / 12)
        for dt in [1.0 / 15, 1.0 / 30, 0.25, 0.0371] {
            let b = field(after: generations, dt: dt)
            #expect(a.0 == b.0)
            #expect(a.1 == b.1 && a.2 == b.2)
        }
        if SoakLength.provesBars { #expect(a.2 >= 2) }
        // About four generations a second.
        let s = LifeClear(size: Self.size, seed: 6)
        Self.run(s, seconds: 60)
        #expect(abs(s.field.generation - 240) <= 1)
    }

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        func frames(seed: UInt64) -> [UInt32] {
            let s = LifeClear(size: Self.size, seed: seed)
            var hand: WanderPointer? = WanderPointer(size: Self.size, seed: 5)
            let c = ColorCanvas(size: Self.size)
            var all: [UInt32] = []
            for _ in 0..<4 {
                Self.run(s, seconds: SoakLength.seconds(25), hand: &hand)
                all += Self.paint(s, into: c)
            }
            return all
        }
        let a = frames(seed: 3)
        #expect(a == frames(seed: 3))
        #expect(a != frames(seed: 4))
    }

    @Test func throughTheDirectorItIsShownAsPainted() {
        let d = Director(size: Self.size, config: AmbientConfig(), seed: 9, start: "life-clear", stay: true)
        for _ in 0..<(12 * 30) { d.step(dt: Self.dt) }
        #expect(d.currentName == "life-clear")
        let colours = Set((0..<Self.size.count).map { d.frame32[$0] })
        #expect(colours.count > 6)
    }

    /// A small deliberate palette: left alone, every pixel is the ground, a tile, or one of the inks.
    @Test func everyPixelIsAnInkOfThePalette() {
        let s = LifeClear(size: Self.size, seed: 8)
        s.guideEnabled = false // the lens (the guide's too) blends over the field
        let c = ColorCanvas(size: Self.size)
        let allowed = Set(s.inks.packed + [ClearInk.gap.packed] + ClearInk.sheen.map(\.packed)
            + ClearInk.borderStrength.map { ClearInk.gap.mixed(ClearInk.tile, $0).packed })
        #expect(allowed.count <= 64)
        for _ in 0..<SoakLength.count(40) {
            Self.run(s, seconds: 17.3)
            #expect(Self.paint(s, into: c).allSatisfy { allowed.contains($0) })
        }
    }

    // MARK: Sizes

    @Test(arguments: SceneSizeTests.paneSizes + [PixelSize(width: 600, height: 400), PixelSize(width: 480, height: 310)])
    func itHoldsTogetherAtEverySize(size: PixelSize) {
        let s = LifeClear(size: size, seed: 12)
        #expect(s.fieldFits)
        #expect(s.cell >= 3 && s.cell <= 9)
        // Large cells: between about sixty and a hundred and ten across, whatever the picture.
        #expect(s.field.viewCols >= 60 && s.field.viewCols <= 110, "\(s.field.viewCols) cells across at \(size)")
        // The field is centred, with less than a cell of bare ground at any side.
        #expect(s.originX >= 0 && s.originX < s.pitch && s.originY >= 0 && s.originY < s.pitch)
        var hand: WanderPointer? = WanderPointer(size: size, seed: 12)
        let c = ColorCanvas(size: size)
        for _ in 0..<SoakLength.count(10) {
            Self.run(s, seconds: 30, hand: &hand)
            let px = Self.paint(s, into: c)
            #expect(Set(px).count > 2)
        }
        #expect(s.rings.count <= LifeClear.ringCap)
    }

    @Test func aCanvasTooSmallForAFieldIsLeftBare() {
        for size in [PixelSize(width: 1, height: 1), PixelSize(width: 20, height: 9), PixelSize(width: 40, height: 40)] {
            let s = LifeClear(size: size, seed: 1)
            var hand: WanderPointer? = WanderPointer(size: size, seed: 1)
            let c = ColorCanvas(size: size)
            Self.run(s, seconds: 30, hand: &hand)
            _ = Self.paint(s, into: c)
            s.pointerClicked(x: -5, y: 1e9)
            s.pointerMoved(x: .nan, y: 3)
        }
    }

    // MARK: Burn-in

    /// Rail 8 by luminance (plan §4): sampled every 5 s for 20 minutes, no pixel is bright (luminance over
    /// 0.5) in more than ~60% of samples — left alone, and under a hand that keeps clicking and resting.
    @Test(arguments: SoakLength.some([false, true]))
    func nothingBrightStaysStill(withHand: Bool) {
        let size = PixelSize(width: 288, height: 187)
        let s = LifeClear(size: size, seed: 3)
        var hand: WanderPointer? = withHand ? WanderPointer(size: size, seed: 3) : nil
        let c = ColorCanvas(size: size)
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            Self.run(s, seconds: 5, hand: &hand)
            c.clear(.black)
            s.draw(into: c)
            for i in 0..<lit.count where RGB(packed: c.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        print("life-clear nothingBrightStaysStill\(withHand ? " (hand)" : ""): worst pixel bright in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.6, "a pixel was bright in \(Int(worst * 100))% of samples") }
    }

    // MARK: The click storm (plan §5)

    /// 400 clicks at scattered points across 20 simulated seconds, in an act that is playing; then, after
    /// a settle, one more click still answers (the frames after it differ from the same run without
    /// it). The only list the scene keeps for the hand is the click rings (capped at `ringCap`); the
    /// stage's exhibits are bounded by the act. The field never floods for good: a field gone to noise
    /// is cleared by the act-change rule.
    @Test(arguments: SoakLength.some([ClearActKind.gun, .clockwork, .methuselah]))
    func aClickStormLeavesItWorking(kind: ClearActKind) {
        func storm(lastClick: Bool) -> (frames: [UInt32], scene: LifeClear, peakShare: Double) {
            let s = LifeClear(size: Self.size, seed: 21)
            s.stageAct(kind)
            Self.run(s, seconds: 10)
            var rng = SplitMix64(seed: 99)
            let c = ColorCanvas(size: Self.size)
            let cellsInView = Double(s.field.viewCols * s.field.viewRows)
            var peak = 0.0
            var clicks = 0
            for step in 0..<240 { // 20 s at 12 steps a second
                while clicks < (step + 1) * 400 / 240 {
                    let x = rng.range(0, Double(Self.size.width)), y = rng.range(0, Double(Self.size.height))
                    s.pointerMoved(x: x, y: y)
                    s.pointerClicked(x: x, y: y)
                    clicks += 1
                }
                s.update(dt: Self.dt)
                #expect(s.rings.count <= LifeClear.ringCap)
                peak = max(peak, Double(s.field.population) / cellsInView)
            }
            #expect(clicks == 400)
            s.pointerLeft()
            // The settle: long enough for the noise rule to have cleared a flooded field.
            for _ in 0..<(12 * 150) {
                s.update(dt: Self.dt)
                peak = max(peak, Double(s.field.population) / cellsInView)
            }
            if lastClick {
                // On a cell's far side from everything: whatever the phase, the click must show.
                s.pointerMoved(x: 200.4, y: 150.2)
                s.pointerClicked(x: 200.4, y: 150.2)
            }
            var frames: [UInt32] = []
            for _ in 0..<6 {
                s.update(dt: Self.dt)
                frames += Self.paint(s, into: c)
            }
            return (frames, s, peak)
        }
        let with = storm(lastClick: true), without = storm(lastClick: false)
        #expect(with.frames != without.frames)
        // The click did something to the field itself, not only to the ring: a cell was born or died.
        let a = with.scene.field, b = without.scene.field
        #expect(Array(a.bornAt) != Array(b.bornAt) || Array(a.diedAt) != Array(b.diedAt))
        #expect(with.scene.rings.count <= LifeClear.ringCap)
        #expect(with.scene.stage.act.exhibits.count <= 40)
        // Never flooded for good: by the end of the settle the field is far from crowded.
        let share = Double(without.scene.field.population) / Double(without.scene.field.viewCols * without.scene.field.viewRows)
        print("life-clear click storm (\(kind)): peak \(Int(with.peakShare * 100))% of the field alive, \(Int(share * 100))% after the settle, \(without.scene.stage.actsPlayed) act changes")
        #expect(share < ClearStage.crowdedShare)
        #expect(with.peakShare <= ClearStage.floodShare + 0.05)
    }

    /// A click answers in every phase of the stage: while an act plays, while the wave clears, and on
    /// the empty field between acts.
    @Test func aClickAnswersInEveryPhase() {
        for phase in 0..<3 {
            func frames(click: Bool) -> [UInt32] {
                let s = LifeClear(size: Self.size, seed: 30)
                s.stageAct(.clockwork)
                Self.run(s, seconds: 8)
                if phase >= 1 {
                    s.stage.endAct(s.field)
                    Self.run(s, seconds: phase == 1 ? 1.0 : Double(ClearStage.waveGenerations) * LifeClear.period + 0.6)
                    #expect(phase == 1 ? s.stage.phase != .playing : s.field.population == 0)
                }
                if click {
                    s.pointerMoved(x: 300, y: 200)
                    s.pointerClicked(x: 300, y: 200)
                }
                let c = ColorCanvas(size: Self.size)
                var all: [UInt32] = []
                for _ in 0..<4 {
                    s.update(dt: Self.dt)
                    all += Self.paint(s, into: c)
                }
                return all
            }
            #expect(frames(click: true) != frames(click: false), "phase \(phase)")
        }
    }
}
