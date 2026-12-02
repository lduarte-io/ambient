import Foundation
import Testing
@testable import AmbientKit

// VX-1035, the engine's second edition (notes/vx-1035-plan.md §3): groups and titles, the play order and
// its placement rule, `order`/`shuffle`/`speed` layered and saved sparse, and the Director's order,
// queue, previous, go-to, restart, up-next and speed — each rule as an exact state test. The Director
// pins run on a small catalog of trivial scenes named a…f, so the registry can grow without moving them.

// MARK: Test scenes (in the test target only — never in the registry)

/// A trivial 1-bit scene whose name its subclass gives.
class LetterScene: AmbientScene {
    class var name: String { "?" }
    static let summary = "A letter (tests only)"
    required init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {}
    func draw(into canvas: Canvas) { canvas.clear(0.25) }
}
final class SceneA: LetterScene { override class var name: String { "a" } }
final class SceneB: LetterScene { override class var name: String { "b" } }
final class SceneC: LetterScene { override class var name: String { "c" } }
final class SceneD: LetterScene { override class var name: String { "d" } }
final class SceneE: LetterScene { override class var name: String { "e" } }
final class SceneF: LetterScene { override class var name: String { "f" } }

/// A colour scene that remembers every `update` it was given.
final class RecordingScene: AmbientScene {
    static let name = "rec"
    static let summary = "Records its updates (tests only)"
    static let isColor = true
    var updates: [Double] = []
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) { updates.append(dt) }
    func draw(into canvas: ColorCanvas) { canvas.clear(RGB(10, 20, 30)) }
}

var letters: SceneCatalog { SceneCatalog(types: [SceneA.self, SceneB.self, SceneC.self, SceneD.self, SceneE.self]) }
var lettersAndF: SceneCatalog { SceneCatalog(types: [SceneA.self, SceneB.self, SceneC.self, SceneD.self, SceneE.self, SceneF.self]) }

/// A config that plays a…e in that order, with `off` turned off.
func lettersConfig(order: [String] = ["a", "b", "c", "d", "e"], off: [String] = [], shuffle: Bool = false) -> AmbientConfig {
    var c = AmbientConfig()
    c.order = order
    c.defaultOrder = order
    c.shuffle = shuffle
    c.rotateMinutes = 0
    c.dissolveSeconds = 0.2
    for name in off { c.set(SceneWeight(name: name, weight: 0)) }
    return c
}

let small = PixelSize(width: 16, height: 10)

/// Steps until the dissolve has landed.
func land(_ d: Director) {
    for _ in 0..<200 where d.isDissolving { d.step(dt: 0.05) }
    #expect(!d.isDissolving)
}

/// `next()` and land; the scene now on screen.
@discardableResult
func advance(_ d: Director) -> String {
    d.next()
    land(d)
    return d.currentName
}

// MARK: Groups and titles

@Suite struct SceneGroupTests {
    @Test func theGroupsTheirOrderAndTheirTitles() {
        #expect(SceneGroup.allCases == [.seasons, .water, .places, .blackAndWhite])
        #expect(SceneGroup.allCases.map(\.title) == ["Seasons", "Water", "Places", "Black & white"])
    }

    @Test func theDefaultsFollowColourAndTheName() {
        #expect(SceneA.group == .blackAndWhite)
        #expect(RecordingScene.group == .places)
        #expect(TestGreyScene.title == "Test grey")
        #expect(SceneTitle.from(name: "koi-ripple") == "Koi ripple")
        #expect(SceneTitle.from(name: "night-sky") == "Night sky")
        #expect(SceneTitle.from(name: "a") == "A")
        #expect(SceneTitle.from(name: "") == "")
    }

    /// The six scenes E1 gives a group line, and every other registered scene on its default.
    @Test func everyRegisteredSceneIsInItsGroup() {
        let want: [String: SceneGroup] = [
            "valley": .seasons, "high-country": .seasons, "bonsai": .seasons, "tea-garden": .seasons, "wildflowers": .seasons, "city": .seasons,
            "koi-color": .water, "jellyfish": .water, "reef": .water, "shore": .water, "big-sur": .water, "lighthouse": .water,
            "planets": .places, "fireflies": .places, "starlings": .places, "rome": .places, "life-clear": .places,
            "koi": .blackAndWhite, "koi-ripple": .blackAndWhite, "rain": .blackAndWhite, "snow-pines": .blackAndWhite,
            "night-sky": .blackAndWhite, "murmuration": .blackAndWhite, "sand-garden": .blackAndWhite, "life": .blackAndWhite,
        ]
        #expect(SceneRegistry.all.count == want.count)
        for type in SceneRegistry.all {
            #expect(type.group == want[type.name], "\(type.name)")
            #expect(!type.title.isEmpty)
        }
        #expect(Valley.title == "Valley" && KoiRipplePond.title == "Koi ripple")
    }
}

// MARK: The play order and the three new keys

@Suite struct PlayOrderTests {
    static let committedOrder = ["valley", "high-country", "bonsai", "tea-garden", "wildflowers", "city",
                                 "koi-color", "jellyfish", "reef", "shore", "big-sur", "lighthouse",
                                 "planets", "fireflies", "starlings", "rome", "life-clear",
                                 "koi", "koi-ripple", "rain", "snow-pines", "night-sky", "murmuration", "sand-garden", "life"]

    /// The repo's default order is the grouped one: seasons, water, places, black and white — every
    /// registered scene once, nothing else.
    @Test func theCommittedOrderIsTheGroupedDefault() throws {
        let (c, problem) = AmbientConfig.load(ConfigTests.committed)
        #expect(problem == nil)
        #expect(c.order == Self.committedOrder)
        #expect(c.defaultOrder == Self.committedOrder)
        #expect(c.playOrder == Self.committedOrder)
        #expect(!c.shuffle && c.speed == 1)
        #expect(Set(c.order) == Set(SceneRegistry.all.map { $0.name }) && c.order.count == SceneRegistry.all.count)
        let groups = c.order.compactMap { SceneRegistry.type(named: $0)?.group }
        let rank = groups.map { SceneGroup.allCases.firstIndex(of: $0)! }
        #expect(rank == rank.sorted(), "the default order is grouped")
    }

    @Test func herNamesInHerOrderUnknownDroppedRepeatsIgnored() {
        var c = AmbientConfig()
        c.order = ["d", "ants", "b", "d", "nope", "a", "b"]
        #expect(c.playOrder(in: letters) == ["d", "b", "a", "c", "e"]) // c, e: in no order, registry order
        c.order = []
        #expect(c.playOrder(in: letters) == ["a", "b", "c", "d", "e"])
    }

    /// A scene her order does not name lands right after the nearest scene before it in the default order
    /// that is already placed — beside its neighbours, never at the far end — or at the front.
    @Test func aSceneHerOrderDoesNotNameLandsBesideItsDefaultNeighbour() {
        var c = AmbientConfig()
        c.defaultOrder = ["a", "b", "c", "d", "e"]
        c.order = ["e", "c", "a"] // written before b and d existed
        #expect(c.playOrder(in: lettersAndF) == ["e", "c", "d", "a", "b", "f"]) // f: in no order, last
        c.order = ["d", "a"] // b then c follow a, one after the other; e follows its neighbour d
        #expect(c.playOrder(in: letters) == ["d", "e", "a", "b", "c"])
        c.order = ["c", "b"] // nothing before `a` in the default order: the front
        #expect(c.playOrder(in: letters) == ["a", "c", "d", "e", "b"])
        c.defaultOrder = ["a", "zzz", "b", "c", "d", "e"] // a name this build does not know places nothing
        c.order = ["e", "a"]
        #expect(c.playOrder(in: letters) == ["e", "a", "b", "c", "d"])
    }

    /// Through the files, as the app reads them: the default file's order stays the guide under hers.
    @Test func aSceneAddedToTheDefaultsLaterLandsBesideItsNeighboursInHerOrder() throws {
        let f = try SparseConfigTests.Files(#"{"order": ["a", "b", "c", "d", "e", "f"]}"#)
        defer { f.remove() }
        try FileManager.default.createDirectory(at: f.user.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"order": ["e", "c", "a"]}"#.utf8).write(to: f.user) // hers, from before b, d and f
        let c = f.load()
        #expect(c.order == ["e", "c", "a"] && c.defaultOrder == ["a", "b", "c", "d", "e", "f"])
        #expect(c.playOrder(in: lettersAndF) == ["e", "f", "c", "d", "a", "b"]) // f beside e, its neighbour
        // Saved back after another change, her order is written as she left it (sparse), not frozen whole.
        var changed = c
        changed.rotateMinutes = 4
        try changed.save(to: f.user, over: f.defaults)
        #expect(try f.json()["order"] as? [String] == ["e", "c", "a"])
    }

    @Test func theThreeKeysSaveSparseAndReadBack() throws {
        let f = try SparseConfigTests.Files(#"{"rotateMinutes": 10, "order": ["a", "b", "c"], "shuffle": false, "speed": 1}"#)
        defer { f.remove() }
        var c = f.defaults
        c.order = ["c", "a", "b"]
        c.shuffle = true
        c.speed = 8
        try c.save(to: f.user, over: f.defaults)
        let json = try f.json()
        #expect(Set(json.keys) == ["order", "shuffle", "speed"])
        #expect(json["order"] as? [String] == ["c", "a", "b"] && json["shuffle"] as? Bool == true && json["speed"] as? Double == 8)
        #expect(f.load() == c)
        // Each back to the default's value: no longer written, and following the defaults again.
        c.order = ["a", "b", "c"]
        c.shuffle = false
        c.speed = 1
        try c.save(to: f.user, over: f.defaults)
        #expect(try String(contentsOf: f.user, encoding: .utf8) == "{}\n")
        try f.writeDefaults(#"{"order": ["b", "a", "c"], "shuffle": true, "speed": 2}"#)
        #expect(f.load().order == ["b", "a", "c"] && f.load().shuffle && f.load().speed == 2)
    }

    @Test func speedIsClampedAsItIsRead() throws {
        #expect(AmbientConfig.speedRange == 0.25...32)
        for (text, want) in [("100", 32.0), ("0.01", 0.25), ("-3", 0.25), ("16", 16), ("0.5", 0.5)] {
            let c = try JSONDecoder().decode(AmbientConfig.self, from: Data(#"{"speed": \#(text)}"#.utf8))
            #expect(c.speed == want, "\(text)")
        }
        #expect(AmbientConfig.clampedSpeed(.nan) == 1 && AmbientConfig.clampedSpeed(.infinity) == 1)
        var c = AmbientConfig()
        c.speed = 1000
        #expect(Director(size: small, config: c, seed: 1, catalog: letters).speed == 32)
        c.speed = -.infinity
        #expect(Director(size: small, config: c, seed: 1, catalog: letters).speed == 1)
    }

    /// Her file as it is today: no rotation by itself, the order's first scene first, Space in order —
    /// and a save writes back exactly what it held.
    @Test func herExistingFileLoadsAndBehaves() throws {
        let dir = try ConfigTests.scratch()
        defer { try? FileManager.default.removeItem(at: dir) }
        let hers = dir.appendingPathComponent("config.json")
        try Data(#"{ "fps": 30, "rotateMinutes": 0 }"#.utf8).write(to: hers)
        let (c, problems) = AmbientConfig.load(default: ConfigTests.committed, user: hers)
        #expect(problems.isEmpty)
        #expect(c.fps == 30 && c.rotateMinutes == 0 && !c.shuffle && c.speed == 1)
        #expect(c.order == Self.committedOrder && c.playOrder == Self.committedOrder)
        let defaults = AmbientConfig.load(default: ConfigTests.committed, user: nil).config
        try c.save(to: hers, over: defaults)
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: hers)) as? [String: Any])
        #expect(Set(json.keys) == ["fps", "rotateMinutes"])

        let d = Director(size: PixelSize(width: 245, height: 160), config: c, seed: 7)
        #expect(d.currentName == "valley" && d.cursor == "valley")
        for _ in 0..<1300 { d.step(dt: 0.5) } // nearly eleven minutes: the default ten would have rotated
        #expect(!d.isDissolving && d.currentName == "valley")
        #expect(d.upNext == Self.committedOrder[1])
        d.next()
        #expect(d.incomingName == Self.committedOrder[1])
    }
}

// MARK: The Director's order, queue, previous, go-to and restart

@Suite struct DirectorOrderTests {
    @Test func aPlainStartIsTheOrdersFirstPlayableScene() {
        #expect(Director(size: small, config: lettersConfig(), seed: 1, catalog: letters).currentName == "a")
        let d = Director(size: small, config: lettersConfig(order: ["c", "a", "b", "d", "e"], off: ["c"]), seed: 1, catalog: letters)
        #expect(d.currentName == "a" && d.cursor == "a")
        let asked = Director(size: small, config: lettersConfig(off: ["d"]), seed: 1, start: "d", catalog: letters)
        #expect(asked.currentName == "d" && asked.cursor == "d") // asked for by name: on or off
    }

    @Test func nextGoesInOrderSkippingWhatIsOffAndWraps() {
        let d = Director(size: small, config: lettersConfig(off: ["c"]), seed: 1, catalog: letters)
        #expect([advance(d), advance(d), advance(d), advance(d), advance(d)] == ["b", "d", "e", "a", "b"])
        #expect(d.cursor == "b")
        #expect(d.playOrder == ["a", "b", "c", "d", "e"]) // off scenes stay in the order; next skips them
    }

    @Test func rotationGoesInOrder() {
        var cfg = lettersConfig()
        cfg.rotateMinutes = 0.01 // 0.6 s
        let d = Director(size: small, config: cfg, seed: 1, catalog: letters)
        var seen = [d.currentName]
        for _ in 0..<400 where seen.count < 7 {
            d.step(dt: 0.05)
            if d.currentName != seen.last { seen.append(d.currentName) }
        }
        #expect(seen == ["a", "b", "c", "d", "e", "a", "b"])
    }

    @Test func withOnePlayableSceneNextDissolvesIntoAFreshCopy() {
        let d = Director(size: small, config: lettersConfig(off: ["b", "c", "d", "e"]), seed: 1, catalog: letters)
        let first = d.currentScene
        #expect(advance(d) == "a" && d.currentScene !== first)
    }

    /// The queue plays first and does not move the cursor: after it, the order resumes where it was.
    @Test func aQueuedScenePlaysNextAndTheOrderResumesWhereItWas() {
        let d = Director(size: small, config: lettersConfig(), seed: 1, catalog: letters)
        d.enqueue("d")
        d.enqueue("d") // twice is one entry
        d.enqueue("nope") // unknown: nothing
        d.enqueue("c")
        #expect(d.queue == ["d", "c"] && d.upNext == "d")
        #expect(advance(d) == "d" && d.cursor == "a" && d.queue == ["c"])
        #expect(advance(d) == "c" && d.cursor == "a" && d.queue.isEmpty)
        #expect(advance(d) == "b" && d.cursor == "b")
        d.enqueue("e")
        d.enqueue("a")
        d.dequeue("e")
        #expect(d.queue == ["a"])
        d.clearQueue()
        #expect(d.queue.isEmpty && advance(d) == "c")
    }

    @Test func aQueuedScenePlaysAtTheNextRotationToo() {
        var cfg = lettersConfig()
        cfg.rotateMinutes = 0.01
        let d = Director(size: small, config: cfg, seed: 1, catalog: letters)
        d.enqueue("e")
        for _ in 0..<40 where !d.isDissolving { d.step(dt: 0.05) }
        #expect(d.incomingName == "e")
        land(d)
        for _ in 0..<40 where !d.isDissolving { d.step(dt: 0.05) }
        #expect(d.incomingName == "b") // the order resumes after a
    }

    @Test func aQueuedSceneThatIsOffStillPlays() {
        let d = Director(size: small, config: lettersConfig(off: ["d"]), seed: 1, catalog: letters)
        d.enqueue("d")
        #expect(advance(d) == "d" && advance(d) == "b")
    }

    @Test func goToMovesTheCursorSoTheOrderGoesOnFromThere() {
        let d = Director(size: small, config: lettersConfig(), seed: 1, catalog: letters)
        d.go(to: "d")
        #expect(d.isDissolving && d.incomingName == "d")
        land(d)
        #expect(d.currentName == "d" && d.cursor == "d")
        #expect(advance(d) == "e")
        d.go(to: "nope")
        #expect(!d.isDissolving)
    }

    /// She asked for it by name: a scene turned off still plays, the order goes on from it, and a later
    /// config change that does not touch it leaves it on screen.
    @Test func goToWorksForASceneThatIsOff() {
        var cfg = lettersConfig(off: ["c"])
        let d = Director(size: small, config: cfg, seed: 1, catalog: letters)
        d.go(to: "c")
        land(d)
        #expect(d.currentName == "c" && d.cursor == "c")
        cfg.set(SceneWeight(name: "a", weight: 1, minutes: 3))
        d.config = cfg
        #expect(!d.isDissolving && d.currentName == "c")
        // …and a pixel size keeps it too, as it is not being left.
        let fresh = d.rebuilt(size: PixelSize(width: 20, height: 12), config: cfg, seed: 2)
        #expect(fresh.currentName == "c" && fresh.cursor == "c" && !fresh.isDissolving)
        #expect(advance(d) == "d")
    }

    /// Mid-dissolve, go-to replaces the scene dissolving in and the dissolve goes on from where it is.
    @Test func goToMidDissolveReplacesTheIncomingScene() {
        var cfg = lettersConfig()
        cfg.dissolveSeconds = 1
        let d = Director(size: small, config: cfg, seed: 1, catalog: letters)
        d.next()
        for _ in 0..<6 { d.step(dt: 0.1) }
        #expect(d.incomingName == "b")
        d.go(to: "e")
        #expect(d.isDissolving && d.incomingName == "e" && d.currentName == "a")
        var steps = 0
        while d.isDissolving, steps < 20 { d.step(dt: 0.1); steps += 1 }
        #expect(steps <= 5, "the dissolve went on from where it was (\(steps) steps)")
        #expect(d.currentName == "e" && d.cursor == "e")
        #expect(advance(d) == "a")
    }

    @Test func goToTakesItsSceneOutOfTheQueueAndAnInterruptedQueuedSceneWaitsAtItsHead() {
        let d = Director(size: small, config: lettersConfig(), seed: 1, catalog: letters)
        d.enqueue("c")
        d.enqueue("d")
        d.go(to: "d")
        #expect(d.queue == ["c"])
        land(d)
        d.next() // dissolving to the queued c
        #expect(d.incomingName == "c" && d.queue.isEmpty)
        d.go(to: "b")
        #expect(d.incomingName == "b" && d.queue == ["c"])
        land(d)
        #expect(d.currentName == "b" && d.cursor == "b")
        #expect(advance(d) == "c" && d.cursor == "b")
        #expect(advance(d) == "c" && d.cursor == "c") // now in order: c follows b
    }

    /// Ladder round 1, m1 (the reviewer's sequence): queue c, Space (c dissolving in from the queue, the
    /// queue empty), Next on c again, then Play on another scene mid-dissolve. The interrupted c goes back
    /// to the queue only if it is not queued already, so the queue holds it once and it plays once (it
    /// used to be in the queue twice: it played twice, the footer's ids collided, one ✕ took out both).
    @Test func goToMidDissolveNeverQueuesASceneTwice() {
        let d = Director(size: small, config: lettersConfig(), seed: 1, catalog: letters)
        d.enqueue("c")
        d.next()
        #expect(d.incomingName == "c" && d.queue.isEmpty)
        d.enqueue("c")
        #expect(d.queue == ["c"])
        d.go(to: "e")
        #expect(d.incomingName == "e" && d.queue == ["c"])
        land(d)
        #expect(advance(d) == "c" && d.queue.isEmpty)
        #expect(advance(d) == "a") // in order after e: c played once
    }

    @Test func previousInOrderIsThePlayableSceneBeforeTheCursor() {
        let d = Director(size: small, config: lettersConfig(off: ["b"]), seed: 1, start: "d", catalog: letters)
        d.previous()
        land(d)
        #expect(d.currentName == "c" && d.cursor == "c")
        d.previous()
        land(d)
        #expect(d.currentName == "a") // b is off
        d.previous()
        land(d)
        #expect(d.currentName == "e" && d.cursor == "e") // wrapping
        #expect(advance(d) == "a")
        // From a queued scene, previous goes before the cursor, not before the queued scene.
        d.enqueue("d")
        #expect(advance(d) == "d" && d.cursor == "a")
        d.previous()
        land(d)
        #expect(d.currentName == "e")
        // Ignored mid-dissolve, like next.
        d.next()
        d.previous()
        #expect(d.incomingName == "a")
    }

    /// Under shuffle, previous is one step of history: the scene shown before this one, else nothing.
    @Test func previousUnderShuffleIsTheSceneShownBefore() {
        for seed: UInt64 in 1...8 {
            let d = Director(size: small, config: lettersConfig(shuffle: true), seed: seed, start: "a", catalog: letters)
            d.previous()
            #expect(!d.isDissolving, "nothing shown before yet")
            let picked = advance(d)
            #expect(picked != "a" && d.shownBefore == "a")
            d.previous()
            land(d)
            #expect(d.currentName == "a" && d.shownBefore == picked)
            d.previous()
            land(d)
            #expect(d.currentName == picked)
            // A fresh copy of the same scene is not history.
            d.restart()
            land(d)
            #expect(d.shownBefore == "a")
        }
    }

    @Test func restartIsAFreshCopyOfTheSceneOnScreen() {
        let d = Director(size: small, config: lettersConfig(), seed: 1, start: "c", catalog: letters)
        d.enqueue("e")
        let old = d.currentScene
        d.restart()
        #expect(d.incomingName == "c")
        land(d)
        #expect(d.currentName == "c" && d.currentScene !== old && d.cursor == "c" && d.queue == ["e"])
        d.next()
        d.restart() // ignored mid-dissolve
        #expect(d.incomingName == "e")
    }

    /// upNext is exactly what next() then brings — in order, from the queue, under shuffle, and
    /// mid-dissolve (what comes once the scene dissolving in has landed).
    @Test func upNextIsWhatNextShows() {
        for shuffle in [false, true] {
            for seed: UInt64 in 1...12 {
                let d = Director(size: small, config: lettersConfig(off: ["c"], shuffle: shuffle), seed: seed, catalog: letters)
                for round in 0..<6 {
                    if round == 2 { d.enqueue("c") }
                    let said = d.upNext
                    d.next()
                    #expect(d.incomingName == said, "shuffle \(shuffle) seed \(seed) round \(round)")
                    d.step(dt: 0.05)
                    let then = d.upNext
                    land(d)
                    #expect(d.upNext == then)
                    d.next()
                    #expect(d.incomingName == then, "mid-dissolve, shuffle \(shuffle) seed \(seed) round \(round)")
                    land(d)
                }
            }
        }
    }

    /// Turned off in the config while dissolving in: replaced by what next() would choose; on screen:
    /// dissolving away to it — in order, both.
    @Test func aSceneTurnedOffMovesOnInOrder() {
        var cfg = lettersConfig()
        let d = Director(size: small, config: cfg, seed: 1, catalog: letters)
        d.next()
        #expect(d.incomingName == "b")
        cfg.set(SceneWeight(name: "b", weight: 0))
        d.config = cfg
        #expect(d.incomingName == "c")
        land(d)
        cfg.set(SceneWeight(name: "c", weight: 0))
        d.config = cfg
        #expect(d.incomingName == "d")
    }

    /// A new pixel size carries the cursor, the queue and the history; shuffle is the config's.
    @Test func aRebuildCarriesTheCursorTheQueueAndTheHistory() {
        var cfg = lettersConfig()
        let d = Director(size: small, config: cfg, seed: 1, catalog: letters)
        #expect(advance(d) == "b")
        d.enqueue("e")
        d.enqueue("a")
        #expect(advance(d) == "e" && d.cursor == "b")
        let bigger = PixelSize(width: 24, height: 14)
        let fresh = d.rebuilt(size: bigger, config: cfg, seed: 9)
        #expect(fresh.currentName == "e" && fresh.cursor == "b" && fresh.queue == ["a"] && fresh.shownBefore == "b")
        #expect(advance(fresh) == "a" && advance(fresh) == "c")
        cfg.shuffle = true
        let shuffled = fresh.rebuilt(size: small, config: cfg, seed: 3)
        shuffled.previous()
        #expect(shuffled.incomingName == "a") // one step of history, under shuffle
    }

    /// A rebuild mid-dissolve keeps the scene on screen (R2-1's rule) but loses nothing she asked for:
    /// a scene she pressed Play on is where it starts, and a queued one waits at the head of the queue.
    @Test func aRebuildMidDissolveKeepsWhatSheAskedFor() {
        let cfg = lettersConfig()
        let played = Director(size: small, config: cfg, seed: 1, catalog: letters)
        played.go(to: "d")
        played.step(dt: 0.05)
        let p = played.rebuilt(size: small, config: cfg, seed: 2)
        #expect(p.currentName == "d" && p.cursor == "d" && !p.isDissolving && p.shownBefore == "a")
        let queued = Director(size: small, config: cfg, seed: 1, catalog: letters)
        queued.enqueue("e")
        queued.enqueue("c")
        queued.next()
        #expect(queued.incomingName == "e" && queued.queue == ["c"])
        let q = queued.rebuilt(size: small, config: cfg, seed: 2)
        #expect(q.currentName == "a" && q.queue == ["e", "c"] && q.cursor == "a")
        // By the order (a Space press), it is as before: the scene on screen, the cursor where it was.
        let spaced = Director(size: small, config: cfg, seed: 1, catalog: letters)
        spaced.next()
        let s = spaced.rebuilt(size: small, config: cfg, seed: 2)
        #expect(s.currentName == "a" && s.cursor == "a" && s.upNext == "b")
    }

    /// A rebuild while the show dissolves away from a scene she has just turned off starts on the scene
    /// that was dissolving in (it was going there anyway), with the cursor it would have had.
    @Test func aRebuildMidDissolveAwayFromAnOffSceneStartsOnTheIncomingOne() {
        var cfg = lettersConfig()
        let d = Director(size: small, config: cfg, seed: 1, start: "c", catalog: letters)
        cfg.set(SceneWeight(name: "c", weight: 0))
        d.config = cfg
        #expect(d.incomingName == "d")
        d.step(dt: 0.05)
        let fresh = d.rebuilt(size: small, config: cfg, seed: 4)
        #expect(fresh.currentName == "d" && fresh.cursor == "d" && !fresh.isDissolving && fresh.shownBefore == "c")
        // Both at once (the old Director never heard): what next() would choose, in order.
        let e = Director(size: small, config: lettersConfig(), seed: 1, start: "c", catalog: letters)
        let both = e.rebuilt(size: small, config: lettersConfig(off: ["c"]), seed: 4)
        #expect(both.currentName == "d" && both.cursor == "d")
    }
}

// MARK: Speed

@Suite struct DirectorSpeedTests {
    let catalog = SceneCatalog(types: [RecordingScene.self, SceneA.self])

    func director(speed: Double, fps: Double = 12, stay: Bool = true) -> (Director, RecordingScene) {
        var cfg = AmbientConfig()
        cfg.speed = speed
        cfg.fps = fps
        cfg.dissolveSeconds = 1
        let d = Director(size: small, config: cfg, seed: 1, start: "rec", stay: stay, catalog: catalog)
        return (d, d.currentScene as! RecordingScene)
    }

    /// The scenes advance by dt × speed, in slices of at most 1/15 s — the same simulation, only more
    /// of it per frame — and a step's advance is capped at speed × 2 / fps.
    /// (speed, fps, the step's real seconds, the scenes' advance).
    static let cases: [(Double, Double, Double, Double)] = [
        (1, 12, 1.0 / 12, 1.0 / 12), (8, 12, 1.0 / 12, 8.0 / 12), (32, 12, 1.0 / 12, 32.0 / 12),
        (0.25, 12, 1.0 / 12, 0.25 / 12), (8, 12, 0.5, 16.0 / 12), (1, 12, 0.5, 2.0 / 12),
        (32, 30, 0.1, 64.0 / 30), (16, 12, 3600, 32.0 / 12),
    ]

    @Test(arguments: Self.cases)
    func theScenesAdvanceByDtTimesSpeedInSmallSlicesWithTheCap(speed: Double, fps: Double, dt: Double, want: Double) {
        let (d, scene) = director(speed: speed, fps: fps)
        #expect(abs(d.simulatedSeconds(forRealSeconds: min(dt, 0.5)) - want) < 1e-12)
        scene.updates.removeAll()
        d.step(dt: dt)
        #expect(abs(scene.updates.reduce(0, +) - want) < 1e-9, "advanced \(scene.updates.reduce(0, +))")
        #expect(scene.updates.allSatisfy { $0 > 0 && $0 <= 1.0 / 15 + 1e-12 })
        #expect(scene.updates.count == Int((want * 15 - 1e-9).rounded(.up)))
    }

    /// Minutes on screen are minutes she waits: the rotation, the dissolve and the pointer's rest are
    /// real time at any speed.
    @Test func rotationTheDissolveAndThePointersRestStayOnRealTime() throws {
        for speed in [0.25, 1, 8, 32] {
            var cfg = AmbientConfig()
            cfg.speed = speed
            cfg.rotateMinutes = 0.05 // 3 s
            cfg.dissolveSeconds = 1
            let d = Director(size: small, config: cfg, seed: 1, start: "rec", catalog: catalog)
            let rotated = try #require(DirectorTests.secondsUntilItRotates(d))
            #expect(abs(rotated - 3) < 0.15, "speed \(speed): rotated after \(rotated) s")
            var t = 0.0
            while d.isDissolving, t < 5 { d.step(dt: 0.1); t += 0.1 }
            #expect(abs(t - 1) < 0.15, "speed \(speed): dissolved in \(t) s")
        }
        // The pointer's four seconds are four real seconds, while the scene itself ran 32 times as fast.
        var fast = AmbientConfig()
        fast.speed = 32
        let d = Director(size: small, config: fast, seed: 4, start: "test-color", stay: true, catalog: testCatalog)
        let colour = try #require(d.currentScene as? TestColorScene)
        d.pointerMoved(x: 3, y: 3)
        for _ in 0..<38 { d.step(dt: 0.1) }
        #expect(colour.lefts == 0)
        for _ in 0..<4 { d.step(dt: 0.1) }
        #expect(colour.lefts == 1)
        #expect(abs(colour.time - 42 * 0.1 * 32) < 1e-6)
    }
}

// MARK: "Stay until Space" holds every scene (A1-1, VX-1008)

/// The panel's "stay until Space" writes `advance = false`, and the Director then moves nothing on by
/// itself, whatever any scene's minutes say; "go to the next" writes `advance = true` and every scene's
/// minutes are as they were. VX-1008: "i shoudl be able to choose whether i want to progress as well".
@Suite struct StayUntilSpaceTests {
    /// RED ON OLD: staying used to write `rotateMinutes = 0`, so a scene with its own minutes still moved
    /// on. Now it is held, and Space, the queue and Play still move the show.
    @Test func stayingHoldsASceneWithItsOwnMinutes() {
        var cfg = lettersConfig()
        cfg.rotateMinutes = 0.02 // 1.2 s
        cfg.set(SceneWeight(name: "a", weight: 1, minutes: 0.01)) // 0.6 s of its own
        let stay = BrowserRules.setMovesOn(false, cfg, defaults: cfg, last: nil)
        let d = Director(size: small, config: stay, seed: 1, catalog: letters)
        #expect(d.currentName == "a")
        for _ in 0..<400 { d.step(dt: 0.05) } // twenty seconds
        #expect(!d.isDissolving && d.currentName == "a")
        #expect(advance(d) == "b") // Space
        for _ in 0..<400 { d.step(dt: 0.05) }
        #expect(!d.isDissolving && d.currentName == "b") // the usual minutes held too
        d.enqueue("d")
        #expect(advance(d) == "d") // the queue
        d.go(to: "e") // Play
        land(d)
        #expect(d.currentName == "e")
    }

    /// RED ON OLD (which needed a memory of the minutes to bring back, and here had none): staying touches
    /// no minutes, so going on again is exactly the config before — and the show moves on as it did.
    @Test func goingOnAgainBringsEveryScenesMinutesBackAsTheyWere() {
        var cfg = lettersConfig()
        cfg.rotateMinutes = 0.02
        cfg.set(SceneWeight(name: "a", weight: 1, minutes: 0.01))
        let defaults = lettersConfig() // its usual minutes are 0
        let stayed = BrowserRules.setMovesOn(false, cfg, defaults: defaults, last: nil)
        #expect(stayed.rotateMinutes == 0.02 && stayed.minutes(for: "a") == 0.01)
        let back = BrowserRules.setMovesOn(true, stayed, defaults: defaults, last: nil)
        #expect(back == cfg)
        let d = Director(size: small, config: back, seed: 1, catalog: letters)
        var seconds = 0.0
        while !d.isDissolving, seconds < 5 { d.step(dt: 0.05); seconds += 0.05 }
        #expect(d.incomingName == "b" && abs(seconds - 0.6) < 0.08, "moved on after \(seconds) s")
    }

    /// The Director's side, exactly: with `advance` off nothing rotates (a queued scene waits for Space
    /// too); turned back on while the show runs, the scene on screen is on its minutes again, counted from
    /// when it arrived — past them already, it goes at once, to the head of the queue.
    @Test func theDirectorMovesNothingOnWhileAdvanceIsOff() {
        var cfg = lettersConfig()
        cfg.rotateMinutes = 0.01
        cfg.advance = false
        let d = Director(size: small, config: cfg, seed: 1, catalog: letters)
        d.enqueue("d")
        for _ in 0..<400 { d.step(dt: 0.05) }
        #expect(!d.isDissolving && d.currentName == "a" && d.queue == ["d"])
        #expect(d.upNext == "d")
        cfg.advance = true
        d.config = cfg
        d.step(dt: 0.05)
        #expect(d.incomingName == "d")
        land(d)
        for _ in 0..<40 where !d.isDissolving { d.step(dt: 0.05) }
        #expect(d.incomingName == "b") // and then the order, on its minutes
    }

    /// `advance` is layered and saved sparse like every other key: written only while it is false.
    @Test func advanceIsLayeredAndSavedSparse() throws {
        let f = try SparseConfigTests.Files(#"{"rotateMinutes": 10}"#)
        defer { f.remove() }
        #expect(f.defaults.advance && AmbientConfig().advance)
        var c = f.defaults
        c.advance = false
        try c.save(to: f.user, over: f.defaults)
        let json = try f.json()
        #expect(Set(json.keys) == ["advance"] && json["advance"] as? Bool == false)
        #expect(f.load() == c && !f.load().advance)
        c.advance = true
        try c.save(to: f.user, over: f.defaults)
        #expect(try String(contentsOf: f.user, encoding: .utf8) == "{}\n")
        try f.writeDefaults(#"{"advance": false}"#)
        #expect(!f.load().advance)
        let decoded = try JSONDecoder().decode(AmbientConfig.self, from: Data(#"{"advance": false, "rotateMinutes": 3}"#.utf8))
        #expect(!decoded.advance && decoded.rotateMinutes == 3)
    }

    /// Her file as it is today, `{ "fps": 30, "rotateMinutes": 0 }`: it stays (pinned in
    /// `herExistingFileLoadsAndBehaves`) and the panel says "stay until Space". Going to the next brings the
    /// default's minutes back and writes nothing new; staying again writes `advance` alone; going on again
    /// leaves her file as it was.
    @Test func herFileFromBeforeAdvanceSaysStayAndEachChoiceWritesOnlyItself() throws {
        let dir = try ConfigTests.scratch()
        defer { try? FileManager.default.removeItem(at: dir) }
        let hers = dir.appendingPathComponent("config.json")
        try Data(#"{ "fps": 30, "rotateMinutes": 0 }"#.utf8).write(to: hers)
        let defaults = AmbientConfig.load(default: ConfigTests.committed, user: nil).config
        var c = AmbientConfig.load(default: ConfigTests.committed, user: hers).config
        func keys() throws -> Set<String> {
            Set(try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: hers)) as? [String: Any]).keys)
        }
        #expect(c.advance && c.rotateMinutes == 0)
        #expect(!BrowserRules.movesOn(c)) // the panel shows "stay until Space"
        c = BrowserRules.setMovesOn(true, c, defaults: defaults, last: nil) // "go to the next"
        #expect(BrowserRules.movesOn(c) && c.rotateMinutes == defaults.rotateMinutes)
        try c.save(to: hers, over: defaults)
        #expect(try keys() == ["fps"])
        c = BrowserRules.setMovesOn(false, c, defaults: defaults, last: nil) // "stay until Space"
        #expect(!BrowserRules.movesOn(c) && c.rotateMinutes == defaults.rotateMinutes)
        try c.save(to: hers, over: defaults)
        #expect(try keys() == ["fps", "advance"])
        c = BrowserRules.setMovesOn(true, c, defaults: defaults, last: nil) // "go to the next"
        try c.save(to: hers, over: defaults)
        #expect(try keys() == ["fps"])
    }
}
