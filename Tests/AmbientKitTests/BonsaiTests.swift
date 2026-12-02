import Foundation
import Testing
@testable import AmbientKit

// VX-997 — `bonsai`, her tree grown from characters. The rig steps the scene as the Director does (no step
// over 1/15 s), so what a test sees is what the show would.

final class BonsaiRig {
    let size: PixelSize
    let scene: Bonsai
    let canvas: ColorCanvas

    init(size: PixelSize = PixelSize(width: 576, height: 373), seed: UInt64, growAhead: Double? = nil) {
        self.size = size
        scene = Bonsai(size: size, seed: seed, growAhead: growAhead)
        canvas = ColorCanvas(size: size)
    }

    /// One frame at 12 fps, in the Director's slices.
    func step() {
        scene.update(dt: 1.0 / 15)
        scene.update(dt: 1.0 / 12 - 1.0 / 15)
    }

    func run(_ seconds: Double, each: ((Int) -> Void)? = nil) {
        for f in 0..<Int((seconds * 12).rounded()) {
            step()
            each?(f)
        }
    }

    func render() {
        canvas.clear(.black)
        scene.draw(into: canvas)
    }

    func hash() -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for v in canvas.pixels { h = (h ^ UInt64(v)) &* 0x100_0000_01b3 }
        return h
    }

    func pixel(_ x: Int, _ y: Int) -> RGB { canvas.color(x, y) }

    func drive(_ hand: inout WanderPointer) {
        hand.advance(dt: 1.0 / 12) { event in
            switch event {
            case let .moved(x, y): scene.pointerMoved(x: x, y: y)
            case let .clicked(x, y): scene.pointerClicked(x: x, y: y)
            case .left: scene.pointerLeft()
            }
        }
    }

    /// Keep the unseen shears away, so a test sees growth and its own cuts alone.
    func sheathe() {
        scene.nextPrune = .infinity
        scene.nextHardPrune = .infinity
    }

    var nodes: Int { scene.limbs.reduce(0) { $0 + ($1.alive ? $1.nodes.count : 0) } }
    var leavesOn: Int { scene.leaves.reduce(0) { $0 + ($1.on ? 1 : 0) } }

    /// Pixels whose colour belongs to one of these leaf families.
    func count(_ families: [[UInt32]]) -> Int {
        var inks = Set<UInt32>()
        for f in families { for c in f { inks.insert(c) } }
        var n = 0
        for v in canvas.pixels where inks.contains(v | 0xFF00_0000) { n += 1 }
        return n
    }
}

@Suite struct BonsaiTests {
    // MARK: Registered, in colour

    @Test func itIsRegisteredAndPlaysInColourThroughTheDirector() {
        #expect(SceneRegistry.type(named: "bonsai") == Bonsai.self)
        #expect(Bonsai.isColor)
        let size = PixelSize(width: 490, height: 319)
        let d = Director(size: size, config: AmbientConfig(), seed: 5, start: "bonsai", stay: true)
        #expect(d.currentName == "bonsai")
        for _ in 0..<24 { d.step(dt: 1.0 / 12) }
        var colours = Set<UInt32>()
        for i in stride(from: 0, to: size.count, by: 5) { colours.insert(d.frame32[i]) }
        #expect(colours.count > 20, "a colour scene paints many colours: \(colours.count)")
        d.pointerMoved(x: 245, y: 150)
        d.pointerClicked(x: 245, y: 150)
        d.step(dt: 1.0 / 12)
    }

    // MARK: The same seed and hand, the same tree

    @Test func theSameSeedAndHandPaintTheSameFrames() {
        let a = BonsaiRig(seed: 42), b = BonsaiRig(seed: 42)
        var ha = WanderPointer(size: a.size, seed: 9), hb = WanderPointer(size: b.size, seed: 9)
        for second in 0..<60 {
            for _ in 0..<12 {
                a.drive(&ha); a.step()
                b.drive(&hb); b.step()
            }
            if second % 6 == 5 {
                a.render(); b.render()
                #expect(a.hash() == b.hash(), "frames differ at \(second) s")
            }
        }
        #expect(a.scene.pruneCount > 0, "the hand's clicks should have cut something")
        let other = BonsaiRig(seed: 43)
        other.run(60)
        other.render()
        a.render()
        #expect(other.hash() != a.hash(), "a different seed should grow a different tree")
    }

    // MARK: It grows

    @Test func itGrowsOverMinutesFromABareTrunk() {
        let r = BonsaiRig(seed: 11, growAhead: 0)
        r.sheathe()
        r.scene.year = 0.12
        r.render()
        let nodes0 = r.nodes, primaries0 = r.scene.primaryCount()
        let leafy0 = r.count([BonsaiPalette.fresh, BonsaiPalette.summer, BonsaiPalette.blossom])
        var nodes2 = 0
        r.run(150) { f in if f == 12 * 60 { nodes2 = r.nodes } }
        r.render()
        let leafy = r.count([BonsaiPalette.fresh, BonsaiPalette.summer, BonsaiPalette.blossom])
        #expect(primaries0 == 0 && nodes0 <= 2, "it starts as a bare young trunk")
        #expect(nodes2 > nodes0 + 15, "a minute in, the trunk has climbed: \(nodes0) → \(nodes2)")
        #expect(r.nodes > nodes2 + 25, "and keeps growing: \(nodes2) → \(r.nodes)")
        #expect(r.scene.primaryCount() >= 2, "branches have broken from the trunk")
        #expect(r.leavesOn > 40, "pads have come into leaf: \(r.leavesOn)")
        #expect(leafy > leafy0 + 500, "the leaves show: \(leafy0) → \(leafy) pixels")
        // The wood thickens under what it carries: the trunk's base outgrows its top.
        let rad = r.scene.limbs[0].rad
        #expect(rad[2] > rad[rad.count - 1] * 2.5)
    }

    // MARK: The shears

    /// A node well out along a primary branch, and where it is.
    static func branchPoint(_ r: BonsaiRig) -> (limb: Int, node: Int, at: Vec2)? {
        let s = r.scene
        let i = (1..<Bonsai.maxLimbs).filter { s.limbs[$0].alive && s.limbs[$0].depth == 1 }
            .max { s.limbs[$0].nodes.count < s.limbs[$1].nodes.count }
        guard let i, s.limbs[i].nodes.count >= 16 else { return nil }
        let n = s.limbs[i].nodes.count * 2 / 3
        return (i, n, s.limbs[i].nodes[n])
    }

    @Test func aClickPrunesTheNearestBranchAndItsGlyphsFallToTheSoil() throws {
        let r = BonsaiRig(seed: 6)
        r.sheathe()
        r.scene.year = 0.3
        r.run(1)
        let (i, _, p) = try #require(BonsaiTests.branchPoint(r))
        let before = r.scene.limbs[i].nodes.count
        let motes0 = r.scene.moteCount, cuts0 = r.scene.pruneCount
        r.scene.pointerMoved(x: p.x, y: p.y)
        let aim = try #require(r.scene.aim, "the shears should be over a branch")
        #expect(aim.limb == i || r.scene.limbs[aim.limb].parent == i)
        r.scene.pointerClicked(x: p.x, y: p.y)
        #expect(r.scene.pruneCount == cuts0 + 1)
        #expect(r.scene.limbs[i].nodes.count < before, "the branch is shorter")
        #expect(r.scene.limbs[i].scar && r.scene.limbs[i].regrowAt > r.scene.time)
        let fell = r.scene.moteCount - motes0
        #expect(fell >= 6, "its glyphs and leaves come away: \(fell)")
        let barks = r.scene.motes[0..<r.scene.moteCount].filter { $0.kind == .bark }
        #expect(!barks.isEmpty, "the wood's own glyphs fall")
        // They fall and come to rest on the ground below.
        r.run(14)
        let rested = r.scene.motes[0..<r.scene.moteCount].filter { $0.resting }
        #expect(rested.count >= fell / 2, "\(rested.count) of \(fell) have come to rest")
        let ground = Float(r.scene.soilY) - 12
        #expect(rested.allSatisfy { $0.y >= ground }, "they rest on the soil, the stand or the table")
    }

    @Test func theStubGrowsBackAnotherWay() throws {
        let r = BonsaiRig(seed: 8)
        r.sheathe()
        r.scene.year = 0.1
        r.run(1)
        let (i, n, _) = try #require(BonsaiTests.branchPoint(r))
        let curve = (r.scene.limbs[i].a1, r.scene.limbs[i].a2)
        r.scene.prune(limb: i, node: n)
        let stub = r.scene.limbs[i].nodes.count
        #expect(stub == n)
        r.run(120)
        #expect(r.scene.limbs[i].alive && !r.scene.limbs[i].scar)
        #expect(r.scene.limbs[i].nodes.count > stub + 4, "it grew again: \(stub) → \(r.scene.limbs[i].nodes.count)")
        #expect(r.scene.limbs[i].a1 != curve.0 || r.scene.limbs[i].a2 != curve.1, "along a new curve")
    }

    @Test func aClickFarFromTheTreeCutsNothing() {
        let r = BonsaiRig(seed: 3)
        r.run(1)
        let nodes = r.nodes
        r.scene.pointerClicked(x: 2, y: 2)
        r.scene.pointerClicked(x: Double(r.size.width - 3), y: Double(r.size.height - 3))
        #expect(r.scene.pruneCount == 0)
        #expect(r.nodes == nodes)
    }

    @Test func theShearsShowAtThePointerAndLeaveWithIt() throws {
        let r = BonsaiRig(seed: 4)
        let plain = BonsaiRig(seed: 4)
        r.sheathe(); plain.sheathe()
        r.run(1); plain.run(1)
        let (_, _, p) = try #require(BonsaiTests.branchPoint(r))
        for _ in 0..<6 {
            r.scene.pointerMoved(x: p.x, y: p.y)
            r.step(); plain.step()
        }
        #expect(r.scene.aim != nil)
        r.render(); plain.render()
        var differs = 0
        for dy in -6...6 { for dx in -12...12 where r.pixel(Int(p.x) + dx, Int(p.y) + dy) != plain.pixel(Int(p.x) + dx, Int(p.y) + dy) { differs += 1 } }
        #expect(differs >= 10, "the shears are drawn at the pointer: \(differs)")
        r.scene.pointerLeft()
        #expect(r.scene.aim == nil && r.scene.pointer == nil)
    }

    @Test func leftAloneTheShearsTrimNowAndThenAndTheTreeLivesOn() {
        let r = BonsaiRig(seed: 21)
        r.scene.year = 0.15
        var minPrimaries = Int.max
        r.run(16 * 60) { f in if f % 120 == 0 { minPrimaries = min(minPrimaries, r.scene.primaryCount()) } }
        #expect(r.scene.pruneCount >= 8, "light trims every minute or two, and a hard pruning: \(r.scene.pruneCount)")
        #expect(minPrimaries >= 2, "it is never cut to nothing")
        #expect(r.scene.limbs[0].alive)
    }

    // MARK: The year

    @Test func theYearTurnsThroughBlossomLeafAutumnAndBareWinter() {
        let r = BonsaiRig(seed: 5)
        r.sheathe()
        func look(_ y: Double) -> (blossom: Int, green: Int, autumn: Int, on: Int) {
            r.scene.year = y
            for _ in 0..<4 { r.scene.tickLeaves() }
            r.scene.moteCount = 0
            r.render()
            return (r.count([BonsaiPalette.blossom]), r.count([BonsaiPalette.summer, BonsaiPalette.fresh]),
                    r.count([BonsaiPalette.red, BonsaiPalette.orange, BonsaiPalette.gold]), r.leavesOn)
        }
        let spring = look(0.11), summer = look(0.38), autumn = look(0.68), winter = look(0.9)
        #expect(spring.blossom > 400, "blossom in spring: \(spring)")
        #expect(summer.green > 3000 && summer.blossom == 0, "green in summer: \(summer)")
        #expect(autumn.autumn > 600 && autumn.on < summer.on, "reds and golds, thinning: \(autumn)")
        #expect(winter.on == 0, "bare in winter: \(winter)")
    }

    @Test func itSnowsInWinterAndTheSnowSettlesThenMelts() {
        let r = BonsaiRig(seed: 2)
        r.sheathe()
        r.scene.year = 0.84
        var sawSnow = false
        r.run(100) { _ in
            if r.scene.motes[0..<r.scene.moteCount].contains(where: { $0.kind == .snow }) { sawSnow = true }
        }
        #expect(sawSnow, "snow falls in winter")
        #expect(r.scene.snowCover > 0.05, "and settles: \(r.scene.snowCover)")
        r.scene.year = 0.3
        r.run(40)
        #expect(r.scene.snowCover == 0, "and melts")
    }

    @Test func leavesThatFallInAutumnComeToRestAndFade() {
        let r = BonsaiRig(seed: 9)
        r.sheathe()
        r.scene.year = 0.66
        var maxResting = 0
        r.run(90) { _ in maxResting = max(maxResting, r.scene.motes[0..<r.scene.moteCount].filter { $0.resting && $0.kind == .leaf }.count) }
        #expect(maxResting > 40, "fallen leaves lie on the ground: \(maxResting)")
        #expect(r.scene.moteCount <= Bonsai.maxMotes)
    }

    // MARK: The bark is real Swift

    @Test func theBarkIsThisPackagesOwnSwift() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources")
        var text = ""
        let walker = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        for case let url as URL in walker where url.pathExtension == "swift" && url.lastPathComponent != "BonsaiSource.swift" {
            text += (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        }
        #expect(text.count > 10000)
        for line in BonsaiSource.lines {
            #expect(text.contains(line), "not found in the sources: \(line)")
            #expect(line.utf8.allSatisfy { $0 >= 32 && $0 < 127 }, "the font draws ASCII only: \(line)")
        }
        #expect(BonsaiSource.lines.count >= 40)
    }

    @Test func theFontDrawsTheTreesCharacters() {
        for ch in Array("/\\|_~&*@%8<>=x.") {
            let art = BonsaiFont.art(ch)
            #expect(art.count == BonsaiFont.cellH && art.contains { $0.contains("#") }, "\(ch)")
        }
        // The wood's own strokes span the cell's seven rows, so runs of them join.
        #expect(BonsaiFont.art("|")[0...6].allSatisfy { $0.contains("#") })
        #expect(BonsaiFont.art("/")[0].contains("#") && BonsaiFont.art("/")[6].contains("#"))
    }

    // MARK: The visitor

    @Test func aBirdVisitsPerchesOnTopOfTheCrownAndFliesFromTheShears() throws {
        let r = BonsaiRig(seed: 4)
        r.sheathe()
        r.scene.year = 0.3
        var perched = false
        r.run(300) { _ in if r.scene.bird.state == .perched { perched = true } }
        #expect(perched, "a bird comes within five minutes")
        // Wait for the next time it sits.
        var limit = 0
        while r.scene.bird.state != .perched, limit < 12 * 600 { r.step(); limit += 1 }
        try #require(r.scene.bird.state == .perched)
        let b = r.scene.bird
        if b.perchLeaf >= 0 {
            // Nothing of the crown above where it stands.
            let cell = r.scene.leafCellOf(b.perchLeaf)
            let top = try #require(r.scene.crownTop(cell.x))
            #expect(r.scene.leafCellOf(top).y >= cell.y)
        }
        // It is drawn where it sits.
        let plain = r.scene.bird
        r.render()
        let with = r.hash()
        r.scene.bird.state = .away
        r.render()
        #expect(r.hash() != with)
        r.scene.bird = plain
        // The shears come near: it goes.
        r.scene.pointerMoved(x: b.x + 10, y: b.y - 6)
        r.step()
        #expect(r.scene.bird.state == .leaving)
        r.scene.pointerLeft()
        r.run(4)
        #expect(r.scene.bird.state == .away)
    }

    @Test func theBirdHasItsOwnDiceSoFrighteningItNeverChangesTheTree() {
        let a = BonsaiRig(seed: 4), b = BonsaiRig(seed: 4)
        a.sheathe(); b.sheathe()
        a.scene.year = 0.3; b.scene.year = 0.3
        var scared = false
        for _ in 0..<(12 * 240) {
            if a.scene.bird.state == .perched, !scared {
                a.scene.pointerMoved(x: a.scene.bird.x, y: a.scene.bird.y)
                a.scene.pointerLeft()
                scared = true
            }
            a.step(); b.step()
        }
        #expect(scared)
        #expect(a.nodes == b.nodes && a.leavesOn == b.leavesOn, "the tree grew the same either way")
    }

    // MARK: Burn-in

    /// Rail 8 for colour: sampled every 5 s for 20 minutes, no pixel is bright (luminance over 0.5) in
    /// more than 60% of the samples — through the turn of the year, with the shears at work.
    @Test(arguments: SoakLength.some([(UInt64(3), 0.3), (UInt64(12), 0.05)]))
    func nothingBrightStaysStill(seed: UInt64, year: Double) {
        let r = BonsaiRig(size: PixelSize(width: 480, height: 310), seed: seed)
        r.scene.year = year
        var lit = [Int](repeating: 0, count: r.size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            r.run(5)
            r.render()
            for i in 0..<lit.count where RGB(packed: r.canvas.pixels[i]).luminance > 0.5 { lit[i] += 1 }
        }
        let worst = lit.indices.max { lit[$0] < lit[$1] }!
        let share = Double(lit[worst]) / Double(samples)
        print("bonsai nothingBrightStaysStill seed \(seed): worst pixel bright in \(Int(share * 100))% of samples at (\(worst % r.size.width), \(worst / r.size.width))")
        if SoakLength.provesBars { #expect(share < 0.6, "pixel (\(worst % r.size.width), \(worst / r.size.width)) bright in \(Int(share * 100))% of samples") }
    }

    // MARK: Any size, for hours

    @Test(arguments: [(480, 310), (490, 319), (576, 373), (600, 400)])
    func itFitsAndRunsAtEverySize(w: Int, h: Int) {
        for seed in SoakLength.some([UInt64(1), 2, 77]) {
            let r = BonsaiRig(size: PixelSize(width: w, height: h), seed: seed)
            let s = r.scene
            #expect(s.potL > 0 && s.potR < s.cols - 1 && s.slabL >= 0 && s.slabR < s.cols, "seed \(seed): the pot fits")
            #expect(s.tableRow < s.rows && s.soilRow > s.rows / 2)
            var hand = WanderPointer(size: r.size, seed: seed)
            r.run(SoakLength.seconds(240)) { _ in r.drive(&hand) }
            r.render()
            for l in s.limbs where l.alive {
                for p in l.nodes {
                    #expect(p.x >= 0 && p.x < Double(w) && p.y > 0 && p.y < s.soilY + 8, "seed \(seed): a node at \(p)")
                }
            }
        }
    }

    @Test func anyCanvasAtAllIsHarmless() {
        for size in [PixelSize(width: 1, height: 1), PixelSize(width: 12, height: 400), PixelSize(width: 400, height: 12),
                     PixelSize(width: 144, height: 94), PixelSize(width: 1200, height: 800)] {
            let r = BonsaiRig(size: size, seed: 5)
            var hand = WanderPointer(size: size, seed: 3)
            r.run(20) { _ in r.drive(&hand) }
            r.scene.pointerClicked(x: Double(size.width) / 2, y: Double(size.height) / 2)
            r.scene.update(dt: .nan)
            r.scene.update(dt: -1)
            r.run(2)
            r.render()
        }
    }

    @Test func anHourStaysAliveAndBounded() {
        let r = BonsaiRig(seed: 31)
        var maxLimbs = 0, minLimbs = Int.max, years = Set<Int>()
        r.run(SoakLength.seconds(3600)) { f in
            guard f % 60 == 0 else { return }
            let n = r.scene.aliveCount()
            maxLimbs = max(maxLimbs, n)
            minLimbs = min(minLimbs, n)
            years.insert(Int(r.scene.year * 4))
        }
        if SoakLength.provesBars { #expect(years.count == 4, "every season came round") }
        #expect(maxLimbs <= Bonsai.maxLimbs && minLimbs >= 6, "limbs \(minLimbs)…\(maxLimbs)")
        #expect(r.scene.moteCount <= Bonsai.maxMotes)
        if SoakLength.provesBars { #expect(r.scene.pruneCount >= 20) }
        r.render()
        for l in r.scene.limbs where l.alive {
            #expect(l.nodes.allSatisfy { $0.isFinite } && l.rad.allSatisfy { $0.isFinite && $0 < 80 })
        }
    }
}
