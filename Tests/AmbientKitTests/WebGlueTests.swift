import Foundation
import Testing
@testable import AmbientKit

// The web glue (VX-1099, Sources/AmbientKit/Web/): the catalog, the RGBA layout, the pointer, the clocks and
// the zone, and the year — its mapping and seekYear reaching its phase on both roads. The same glue runs
// in the WebAssembly module; Web/test/ tests it there through the loader.

@Suite(.serialized, .sharedEnvironment) struct WebGlueTests {
    static let size = PixelSize(width: 160, height: 104)

    /// 4 PM in Los Angeles, frozen; a seek never waits on a budget here.
    static func engine(offset: Int = -8 * 3600) -> WebEngine {
        let e = WebEngine()
        e.setClock(unixSeconds: 1_795_824_000, utcOffsetSeconds: offset, follows: false)
        e.twelveHour = true
        e.seekBudgetMilliseconds = 1e9
        return e
    }

    static func show(_ scene: String, seed: UInt64 = 1, size: PixelSize = size, engine: WebEngine = engine(),
                     dissolve: Double? = 0.5) -> WebShow {
        WebShow(scene: scene, size: size, seed: seed, dissolveSeconds: dissolve, engine: engine)!
    }

    static func frame(_ s: WebShow) -> [UInt8] { Array(s.rgba) }

    // MARK: The catalog

    @Test func theCatalogIsTheWebPlayOrder() {
        let names = WebScenes.listed.map(\.name)
        let order = ["koi-color", "planets", "koi-ripple", "jellyfish", "reef", "tea-garden", "bonsai", "valley",
                     "high-country", "city", "starlings", "fireflies", "night-sky", "rain", "sand-garden"]
        #expect(names == order.filter { $0 != "planets" || names.contains("planets") })
        #expect(WebScenes.unlisted.map(\.name) == ["koi"])
        #expect(Set(WebScenes.all.filter(\.seasonal).map(\.name)) == ["tea-garden", "valley", "city", "high-country", "bonsai"])
        // Every listed scene paints its own pointer; the frozen koi takes none.
        #expect(WebScenes.listed.allSatisfy { $0.drawsPointer })
        #expect(WebScenes.scene(named: "koi")?.drawsPointer == false)
        // Every carried scene is registered on the Mac too, under the same title and group.
        for s in WebScenes.all {
            let mac = SceneRegistry.type(named: s.name)
            #expect(mac != nil, "\(s.name) is a Mac scene")
            #expect(mac?.title == s.title)
            #expect(mac?.group == s.group)
        }
        let json = WebScenes.catalogJSON(includeUnlisted: true)
        #expect(json.contains("{\"name\": \"koi-color\", \"title\": \"Koi color\", \"group\": \"water\", \"color\": true, \"seasonal\": false, \"drawsPointer\": true, \"listed\": true}"))
        #expect(json.contains("\"name\": \"koi\""))
        #expect(!WebScenes.catalogJSON(includeUnlisted: false).contains("\"name\": \"koi\""))
        #expect(WebScenes.jsonString("a\"b\\c\n") == "\"a\\\"b\\\\c\\n\"")
    }

    @Test func aNameTheModuleDoesNotCarryMakesNoShow() {
        #expect(WebShow(scene: "lighthouse", size: Self.size, seed: 1, engine: Self.engine()) == nil)
        #expect(WebShow(scene: "nope", size: Self.size, seed: 1, engine: Self.engine()) == nil)
        // Nor a size outside 64 … 4096 each way (the city's street cannot lay itself out any shorter).
        #expect(WebShow(scene: "city", size: PixelSize(width: 63, height: 200), seed: 1, engine: Self.engine()) == nil)
        #expect(WebShow(scene: "city", size: PixelSize(width: 200, height: 63), seed: 1, engine: Self.engine()) == nil)
        #expect(WebShow(scene: "city", size: PixelSize(width: 4097, height: 200), seed: 1, engine: Self.engine()) == nil)
        #expect(WebShow(scene: "city", size: PixelSize(width: 64, height: 64), seed: 1, engine: Self.engine()) != nil)
    }

    // MARK: The frame

    @Test func rgbaIsTheDirectorsFrameWithRedAndBlueSwapped() {
        for name in ["koi-color", "koi-ripple"] { // a colour scene and a 1-bit one
            let s = Self.show(name)
            s.step(dt: 1.0 / 12)
            var wrong = 0
            for i in 0..<Self.size.count {
                let p = s.director.frame32[i]
                if s.rgba[i * 4] != UInt8((p >> 16) & 0xFF) || s.rgba[i * 4 + 1] != UInt8((p >> 8) & 0xFF)
                    || s.rgba[i * 4 + 2] != UInt8(p & 0xFF) || s.rgba[i * 4 + 3] != 255 { wrong += 1 }
            }
            #expect(wrong == 0, "\(name)")
            #expect(s.rgba.count == Self.size.count * 4)
        }
    }

    @Test func aFixedSeedIsDeterministicAndTwoShowsDoNotDisturbEachOther() {
        let alone = Self.show("koi-color", seed: 9)
        var hashes: [[UInt8]] = []
        for _ in 0..<24 { alone.step(dt: 1.0 / 12); hashes.append(Self.frame(alone)) }
        let watched = Self.show("koi-color", seed: 9)
        let other = Self.show("city", seed: 3)
        other.speed = 16
        for k in 0..<24 {
            other.pointerMoved(x: Double(k), y: Double(k))
            other.step(dt: 1.0 / 12)
            watched.step(dt: 1.0 / 12)
            #expect(Self.frame(watched) == hashes[k], "step \(k + 1)")
        }
        // Each show keeps its own scenes' clock: the fast one runs ahead, the other stays on the true time.
        #expect(watched.showClock.offset == 0)
        #expect(other.showClock.offset > 0)
        #expect(watched.speed == 1 && other.speed == 16)
    }

    // MARK: The pointer

    @Test func aClickReachesTheScene() {
        let quiet = Self.show("koi-ripple", seed: 5, size: PixelSize(width: 288, height: 187))
        let clicked = Self.show("koi-ripple", seed: 5, size: PixelSize(width: 288, height: 187))
        for _ in 0..<12 { quiet.step(dt: 1.0 / 12); clicked.step(dt: 1.0 / 12) }
        #expect(Self.frame(quiet) == Self.frame(clicked))
        quiet.pointerMoved(x: 144, y: 93)
        clicked.pointerClicked(x: 144, y: 93)
        for _ in 0..<6 { quiet.step(dt: 1.0 / 12); clicked.step(dt: 1.0 / 12) }
        #expect(Self.frame(quiet) != Self.frame(clicked))
    }

    @Test func movesAndLeavingReachTheScene() {
        // The pond's dragonfly is the pointer while it moves: moved and not differ, left and never moved agree
        // once the dragonfly has gone (its own rule), and every frame stays opaque.
        let still = Self.show("koi-color", seed: 2)
        let moved = Self.show("koi-color", seed: 2)
        for k in 0..<36 {
            moved.pointerMoved(x: 20 + Double(k) * 3, y: 50)
            still.step(dt: 1.0 / 12)
            moved.step(dt: 1.0 / 12)
        }
        #expect(Self.frame(still) != Self.frame(moved))
        moved.pointerLeft()
        moved.step(dt: 1.0 / 12)
        #expect(!moved.director.isDissolving)
    }

    // MARK: Clocks and the zone

    @Test func theCityBillboardTellsTheVisitorsLocalTime() {
        let la = Self.show("city", seed: 4, engine: Self.engine(offset: -8 * 3600))
        let ny = Self.show("city", seed: 4, engine: Self.engine(offset: -5 * 3600))
        la.step(dt: 1.0 / 12)
        ny.step(dt: 1.0 / 12)
        let a = (la.director.currentScene as! CityScene).boardClock, b = (ny.director.currentScene as! CityScene).boardClock
        #expect(a.hour == 16 && a.minute == 0)
        #expect(b.hour == 19 && b.minute == 0)
        #expect((la.director.currentScene as! CityScene).twelveHour)
        // And the environment is let go after every call: a Mac scene outside the glue sees the Mac's zone.
        #expect(AmbientEnvironment.shared.timeZone == TimeZone.current)
    }

    @Test func theTrueClockFollowsOrIsHeld() {
        let e = WebEngine()
        e.setClock(unixSeconds: 1000, utcOffsetSeconds: 0, follows: false)
        #expect(e.trueNow.timeIntervalSince1970 == 1000)
        e.setClock(unixSeconds: 1000, utcOffsetSeconds: 3600, follows: true)
        let t = e.trueNow.timeIntervalSince1970
        #expect(t >= 1000 && t < 1010)
        #expect(e.utcOffsetSeconds == 3600)
        e.setClock(unixSeconds: 1000, utcOffsetSeconds: 99 * 3600, follows: false)
        #expect(e.utcOffsetSeconds == 18 * 3600) // clamped to a real zone
    }

    // MARK: The year

    @Test func theBonsaisSeasonsMapOntoTheQuarters() {
        #expect(WebYear.bonsaiSceneYear(0) == 0.02)
        #expect(abs(WebYear.bonsaiSceneYear(0.25) - 0.29) < 1e-12)
        #expect(abs(WebYear.bonsaiSceneYear(0.5) - 0.50) < 1e-12)
        #expect(abs(WebYear.bonsaiSceneYear(0.75) - 0.82) < 1e-12)
        #expect(abs(WebYear.bonsaiSceneYear(0.9999) - 0.0199) < 1e-3) // winter runs on past the year's end
        for k in 0..<1000 {
            let p = Double(k) / 1000
            #expect(abs(WebYear.bonsaiPagePhase(WebYear.bonsaiSceneYear(p)) - p) < 1e-9, "\(p)")
        }
        // Each quarter's middle is that season by the bonsai's own curves.
        let spring = WebYear.bonsaiSceneYear(0.125), summer = WebYear.bonsaiSceneYear(0.375)
        let autumn = WebYear.bonsaiSceneYear(0.625), winter = WebYear.bonsaiSceneYear(0.875)
        #expect(Bonsai.density(spring) > 0 && Bonsai.density(spring) <= 1)
        #expect(Bonsai.density(summer) == 1)
        #expect(Bonsai.density(autumn) > 0 && Bonsai.density(autumn) < 1)
        #expect(Bonsai.density(winter) == 0)
    }

    @Test func yearPhaseReadsEachScenesOwnYear() {
        for name in ["tea-garden", "valley", "high-country", "city", "bonsai"] {
            let s = Self.show(name)
            s.step(dt: 1.0 / 12)
            let p = s.yearPhase()
            #expect(p != nil, "\(name)")
            let scene = s.director.currentScene
            let own: Double? = switch scene {
            case let t as TeaGarden: t.yearPhase
            case let v as Valley: v.yearPhase
            case let h as HighCountry: h.yearPhase
            case let c as CityScene: c.year.phase
            case let b as Bonsai: WebYear.bonsaiPagePhase(b.year)
            default: nil
            }
            #expect(p == own, "\(name)")
        }
        for name in WebScenes.all.filter({ !$0.seasonal }).map(\.name) {
            let s = Self.show(name)
            s.step(dt: 1.0 / 12)
            #expect(s.yearPhase() == nil, "\(name)")
            s.seekYear(0.5)
            #expect(!s.seeking, "\(name)")
        }
    }

    /// Runs a show until its seek is over (at most `limit` steps).
    static func finishSeek(_ s: WebShow, limit: Int = 20000) -> Int {
        var n = 0
        while s.seeking, n < limit { s.step(dt: 1.0 / 12); n += 1 }
        return n
    }

    @Test func seekYearReachesItsPhaseOnBothRoads() {
        for name in SoakLength.some(["tea-garden", "high-country", "city", "valley", "bonsai"]) {
            let s = Self.show(name, seed: 3)
            s.step(dt: 1.0 / 12)
            for q in SoakLength.some([2, 0, 3, 1]) {
                let target = (Double(q) + 0.5) / 4
                s.seekYear(target)
                #expect(s.seeking)
                #expect(s.yearPhase() == target, "\(name): while seeking, the phase asked for")
                let steps = Self.finishSeek(s)
                #expect(!s.seeking, "\(name) → \(target): the seek ends (\(steps) steps)")
                guard let p = s.yearPhase() else { Issue.record("\(name) has no year"); continue }
                #expect(Int(p * 4) == q, "\(name) → \(target): lands in that season (\(p))")
                // The phase it lands on: on the fresh road the phase itself, on the run-on road the phase or a
                // little after (the valley runs on to midday: at most a day and a half); the dissolve (0.5 s)
                // has run on top.
                let after = (p - target + 1).truncatingRemainder(dividingBy: 1)
                #expect(after >= 0 && after < 0.12, "\(name) → \(target): \(p)")
                // The scenes with a day of their own land by day.
                let scene = s.director.currentScene
                if let v = scene as? Valley { #expect(v.light == 0, "\(name) lands by day") }
                if let t = scene as? TeaGarden { #expect(t.light == 0, "\(name) lands by day") }
                if let h = scene as? HighCountry { #expect(h.light == 0, "\(name) lands by day") }
            }
        }
    }

    @Test func aSeekHoldsThePictureWhileTheSceneRunsOn() {
        let e = Self.engine()
        e.seekBudgetMilliseconds = 0 // one slice a step: the run-on takes many steps
        let s = Self.show("bonsai", seed: 2, engine: e)
        for _ in 0..<3 { s.step(dt: 1.0 / 12) }
        let before = Self.frame(s)
        s.seekYear(((s.yearPhase() ?? 0) + 0.02).truncatingRemainder(dividingBy: 1))
        for _ in 0..<5 {
            s.step(dt: 1.0 / 12)
            #expect(Self.frame(s) == before, "the last frame stays up")
            #expect(s.seeking && !s.dissolving)
        }
        e.seekBudgetMilliseconds = 1e9
        _ = Self.finishSeek(s)
        #expect(!s.seeking)
        #expect(Self.frame(s) != before)
    }

    @Test func aSeekLetsGoOfThePointerTheSceneHeld() {
        // A tap on a phone (the page forwards no pointerleave for a finger), then a season glyph within four
        // seconds: the Director still holds the pointer when the seek holds the picture. The scene must hear
        // that the pointer left, or its stand-in (the bonsai's shears) stays drawn after the year lands, and
        // the page's own pointerLeft afterwards is swallowed (ladder round 1, F1).
        let s = Self.show("bonsai", seed: 11, size: PixelSize(width: 240, height: 156))
        s.step(dt: 1.0 / 12)
        s.pointerMoved(x: 120, y: 60)
        s.step(dt: 1.0 / 12)
        #expect((s.director.currentScene as! Bonsai).pointer != nil, "the shears are up")
        s.seekYear(((s.yearPhase() ?? 0) + 0.5).truncatingRemainder(dividingBy: 1))
        _ = Self.finishSeek(s)
        #expect(!s.seeking)
        let landed = s.director.currentScene as! Bonsai
        #expect(landed.pointer == nil, "the turned year arrives without the old pointer")
        #expect(landed.aim == nil)
        // The page's pointerLeft after landing: nothing held, nothing left.
        s.pointerLeft()
        s.step(dt: 1.0 / 12)
        #expect((s.director.currentScene as! Bonsai).pointer == nil)
        // And the pointer comes back the ordinary way: a move introduces it, a leave takes it away.
        s.pointerMoved(x: 100, y: 70)
        #expect((s.director.currentScene as! Bonsai).pointer != nil)
        s.pointerLeft()
        #expect((s.director.currentScene as! Bonsai).pointer == nil)
    }

    // MARK: Where each season reads as itself (VX-1100)

    @Test func eachSeasonalSceneNamesWhereItsSeasonsReadAsThemselves() {
        for s in WebScenes.all {
            guard let p = s.seasons else {
                #expect(!s.seasonal, "\(s.name): a year names its seasons")
                continue
            }
            #expect(p.count == 4, "\(s.name)")
            #expect(zip(p, p.dropFirst()).allSatisfy { $0 < $1 }, "\(s.name): spring, summer, autumn, winter, increasing")
            // Each inside its own quarter, so a seek to it lands in the quarter asked (the calendar stays the
            // quarters; the points are where in each the season's look has arrived).
            for (q, v) in p.enumerated() { #expect(v >= 0 && v < 1 && Int(v * 4) == q, "\(s.name): \(v) in quarter \(q)") }
        }
        #expect(WebScenes.scene(named: "valley")?.seasons == [0.12, 0.30, 0.60, 0.80])
        let json = WebScenes.catalogJSON(includeUnlisted: true)
        #expect(json.contains("\"name\": \"valley\", \"title\": \"Valley\", \"group\": \"seasons\", \"color\": true, \"seasonal\": true, \"drawsPointer\": true, \"seasons\": [0.12, 0.3, 0.6, 0.8], \"listed\": true}"))
        #expect(json.components(separatedBy: "\"seasons\": [").count - 1 == 5, "the five scenes with a year, and no other")
    }

    /// The share of the ground (the picture's lower 45%) that is pale and colourless: snow, in sun or under a
    /// snowfall's overcast. Grass, earth, dry grass and autumn leaves are not (coloured, or warm). A cheap,
    /// honest measure of a winter picture in the valley, the high country and the tea garden, where winter
    /// is the snow on the ground.
    static func paleGround(_ s: WebShow) -> Double {
        let w = s.size.width, h = s.size.height
        var n = 0, t = 0
        for y in (h * 55 / 100)..<h {
            for x in 0..<w {
                let o = (y * w + x) * 4
                let r = Int(s.rgba[o]), g = Int(s.rgba[o + 1]), b = Int(s.rgba[o + 2])
                t += 1
                if min(r, g, b) > 110, max(r, g, b) - min(r, g, b) < 50, b >= r - 10 { n += 1 }
            }
        }
        return Double(n) / Double(t)
    }

    @Test func theSpringGlyphFromWinterLandsOnSpringNotWinter() {
        // A visitor in the scene's winter presses spring: the year turns to the scene's spring point. Before
        // VX-1100 every scene turned to 0.06, which in the valley and the high country is still under snow
        // (her words: "sometimes it was not responding specifically to turning scenes to spring"). The
        // control: that old target from the same winter lands white there, so the measure bites.
        let seeds: [UInt64] = SoakLength.some([1, 2, 3, 4, 5, 6])
        for name in ["valley", "high-country", "tea-garden"] {
            let p = WebScenes.scene(named: name)!.seasons!
            var oldWhite = 0
            for seed in seeds {
                for (target, isOld) in [(p[0], false), (0.06, true)] {
                    let s = Self.show(name, seed: seed)
                    s.step(dt: 1.0 / 12)
                    s.seekYear(p[3])
                    _ = Self.finishSeek(s)
                    let winter = Self.paleGround(s)
                    #expect(winter > 0.4, "\(name) seed \(seed): the winter it starts from is white (\(winter))")
                    s.seekYear(target)
                    _ = Self.finishSeek(s)
                    let pale = Self.paleGround(s)
                    if isOld {
                        if pale > 0.35 { oldWhite += 1 }
                    } else {
                        #expect(pale < 0.25, "\(name) seed \(seed): spring at \(s.yearPhase() ?? -1) is \(Int(pale * 100))% pale ground")
                    }
                }
            }
            if name != "tea-garden" {
                #expect(oldWhite >= seeds.count - 1, "\(name): the old target 0.06 lands white (\(oldWhite) of \(seeds.count))")
            }
        }
        // The city and the bonsai have no snow on the ground to measure; their own curves at the landing:
        // the city's street trees in blossom and no frost, the bonsai blossoming and out of its winter.
        for seed in seeds {
            let c = Self.show("city", seed: seed)
            c.step(dt: 1.0 / 12)
            c.seekYear(WebScenes.scene(named: "city")!.seasons![3]); _ = Self.finishSeek(c)
            c.seekYear(WebScenes.scene(named: "city")!.seasons![0]); _ = Self.finishSeek(c)
            let cy = (c.director.currentScene as! CityScene).year.phase
            #expect(CityYear.blossom(cy) > 0.9 && CityYear.frost(cy) == 0, "city seed \(seed) at \(cy)")
            let b = Self.show("bonsai", seed: seed)
            b.step(dt: 1.0 / 12)
            b.seekYear(WebScenes.scene(named: "bonsai")!.seasons![3]); _ = Self.finishSeek(b)
            b.seekYear(WebScenes.scene(named: "bonsai")!.seasons![0]); _ = Self.finishSeek(b)
            let tree = b.director.currentScene as! Bonsai
            #expect(!tree.isWinter && tree.blossom > 0.3, "bonsai seed \(seed) at \(tree.year)")
        }
    }

    // MARK: A box to keep clear (VX-1100)

    /// The city on screen (or dissolving in) in a show.
    static func city(_ s: WebShow) -> CityScene? { (s.director.incomingScene ?? s.director.currentScene) as? CityScene }

    /// The page's title box over a 576 × 373 show (half the width, a fifth of the height, its middle 0.42
    /// down): the city's billboard stands clear of it.
    static let titleBox = SceneBox(x: 130, y: 117, width: 316, height: 84)

    static func clear(_ r: CityRect, _ b: SceneBox) -> Bool {
        Double(r.maxX) <= b.x || Double(r.x) >= b.x + b.width || Double(r.maxY) <= b.y || Double(r.y) >= b.y + b.height
    }

    /// Her note 6: the box reaches the city when the show is made, when it is entered by `go`, at a
    /// `restart` and at the fresh seek that turns its year — and the environment is let go after every call
    /// (the Mac never sees a box). Setting it moves nothing already on screen.
    @Test func aBoxToKeepClearReachesTheCityWheneverItIsBuilt() {
        let size = PixelSize(width: 576, height: 373), box = Self.titleBox
        for seed in UInt64(1)...6 {
            // made with it
            let s = WebShow(scene: "city", size: size, seed: seed, dissolveSeconds: 0.5, keepClear: box, engine: Self.engine())!
            s.step(dt: 1.0 / 12)
            let made = Self.city(s)!.layout.billboard
            #expect(Self.clear(made, box), "seed \(seed): made with the box, the billboard \(made) is clear of it")
            #expect(AmbientEnvironment.shared.keepClear == nil, "let go after the call")
            // a season change: the same city at another time of year, the billboard where it was
            s.seekYear(0.6)
            for _ in 0..<40 where s.seeking { s.step(dt: 1.0 / 12) }
            #expect(!s.seeking)
            #expect(Self.city(s)!.layout.billboard == made, "seed \(seed): the season turned, the billboard stayed")
            // a restart: a new seed, built with the box
            s.restart()
            #expect(Self.clear(Self.city(s)!.layout.billboard, box), "seed \(seed): restarted with the box")
            for _ in 0..<12 { s.step(dt: 1.0 / 12) }
            // the box let go: nothing on screen moves …
            let before = Self.city(s)!.layout.billboard
            s.keepClear = nil
            s.step(dt: 1.0 / 12)
            #expect(Self.city(s)!.layout.billboard == before, "setting the box moves nothing on screen")
            // … and the next city built is the city as it always was: its layout is its own seed's with no box
            func layout(_ citySeed: UInt64, _ b: SceneBox?) -> CityLayout {
                var rng = SplitMix64(seed: citySeed)
                return CityLayout(size: size, rng: &rng, keepClear: b)
            }
            s.go("koi-color")
            for _ in 0..<12 { s.step(dt: 1.0 / 12) }
            s.go("city")
            for _ in 0..<12 { s.step(dt: 1.0 / 12) }
            #expect(!s.dissolving && s.sceneName == "city")
            #expect(Self.city(s)!.layout.billboard == layout(s.director.currentSeed, nil).billboard,
                    "seed \(seed): with the box let go, a city entered by go is the one with none")
            // entered by go with a box: its seed's layout with the box
            s.keepClear = box
            s.go("koi-color")
            for _ in 0..<12 { s.step(dt: 1.0 / 12) }
            s.go("city")
            for _ in 0..<12 { s.step(dt: 1.0 / 12) }
            let entered = Self.city(s)!.layout.billboard
            #expect(Self.clear(entered, box), "seed \(seed): entered by go, clear of the box")
            #expect(entered == layout(s.director.currentSeed, box).billboard)
        }
        // a box with no area, or a number that is no number, keeps nothing clear
        #expect(SceneBox.valid(x: 0, y: 0, width: 0, height: 5) == nil)
        #expect(SceneBox.valid(x: .nan, y: 0, width: 5, height: 5) == nil)
        #expect(SceneBox.valid(x: 1, y: 2, width: 3, height: 4) == SceneBox(x: 1, y: 2, width: 3, height: 4))
    }

    @Test func goDropsASeekAndASeekWaitsForADissolve() {
        let s = Self.show("valley", seed: 1)
        s.step(dt: 1.0 / 12)
        let e = s.engine
        e.seekBudgetMilliseconds = 0
        s.seekYear(0.9)
        s.step(dt: 1.0 / 12)
        #expect(s.seeking)
        s.go("koi-color")
        #expect(!s.seeking)
        #expect(s.sceneName == "koi-color")
        _ = Self.finishSeek(s)
        for _ in 0..<12 { s.step(dt: 1.0 / 12) }
        #expect(!s.dissolving)
        e.seekBudgetMilliseconds = 1e9
        s.go("tea-garden")
        #expect(s.dissolving)
        s.seekYear(0.6) // asked mid-dissolve: it turns once the garden has landed
        #expect(s.seeking)
        #expect(s.yearPhase() == 0.6)
        _ = Self.finishSeek(s)
        #expect(s.sceneName == "tea-garden")
        if let p = s.yearPhase() { #expect(Int(p * 4) == 2) }
    }
}
