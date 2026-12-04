import Foundation

// The web page's show (VX-1099): the glue between the page and Ambient's own Director, the same on the
// Mac (the glue's tests, the comparison harness) and in the WebAssembly module (Web/Engine's exports call
// exactly this). One `WebShow` per show on the page; several may be alive at once.
//
// A show is a Director with `stay` on and `advance` off (no rotation: the page moves on), on the web play
// order, at the visitor's frame rate, with Ambient's dissolve. Its frame is handed out as RGBA bytes
// (the Director's `0xFFRRGGBB` words with red and blue swapped), opaque.
//
// Clocks. The engine (`WebEngine`, one per page) keeps the TRUE time — the visitor's clock, or a time the
// page pins — and the visitor's zone and clock style. Each show keeps its own scenes' clock (`ShowClock`,
// the Mac host's rule: the true time at 1×, running ahead at another speed), so two shows at different
// speeds never pull each other's day along. Before every call into its Director a show pins the shared
// `AmbientEnvironment` to its own clocks and the visitor's zone, and lets it go afterwards: so every
// scene that reads the hour (`now`), a clock face (`realNow`) or the local zone (`timeZone`, the city's
// billboard, the koi pond's light, the reef's) reads the visitor's.
//
// The year (`yearPhase`, `seekYear`) is WebYear.swift's, over each scene's own (`SeasonalScene`).
//
// A show at another size (`remake`, VX-1155): a NEW show, made by the Director's own rebuild
// (`Director.rebuilt`, the one place that decides what survives a rebuild on the Mac and here), with this
// show's scenes' clock; this show is untouched.
//
// A box to keep clear (`keepClear`, VX-1100): a box of the picture, in scene pixels, that a scene keeps what
// the eye rests on out from under when it is BUILT — the page's title (the city's billboard). Pinned on the
// environment beside the zone for every call, so a scene made in any of them (the show, a `go`, a
// `restart`, the city's fresh seek) reads it; nil on the Mac. Setting it moves nothing already on screen.

/// What every show on the page shares: the true clock, the visitor's zone and clock style, and how long
/// a seek may run a scene on in one step.
public final class WebEngine: @unchecked Sendable {
    public static let shared = WebEngine()

    private var pinnedUnix: Double?
    private var systemAtPin = 0.0
    private var follows = true
    /// The visitor's offset from UTC, in seconds; nil = the machine's own zone.
    public private(set) var utcOffsetSeconds: Int?
    private var zone: TimeZone?
    /// The visitor's clock style (true = 12-hour); nil = the machine's locale.
    public var twelveHour: Bool?
    /// The most a seek spends running a scene on unseen in one `step`, in milliseconds.
    /// Six, so a seeking step with its drawing comes to about 8 ms at 576 × 373.
    public var seekBudgetMilliseconds = 6.0

    public init() {}

    /// The true time is `unixSeconds` now, in a zone `utcOffsetSeconds` east of UTC. `follows`: the clock
    /// then runs on with the machine's (the page's ordinary case); false holds it at that instant until
    /// the next call (renders, tests and the comparison harness, which move it themselves).
    public func setClock(unixSeconds: Double, utcOffsetSeconds: Int?, follows: Bool = true) {
        pinnedUnix = unixSeconds.isFinite ? unixSeconds : nil
        systemAtPin = Date().timeIntervalSince1970
        self.follows = follows
        if let offset = utcOffsetSeconds {
            let o = clamp(offset, -18 * 3600, 18 * 3600)
            self.utcOffsetSeconds = o
            zone = TimeZone(secondsFromGMT: o)
        } else {
            self.utcOffsetSeconds = nil
            zone = nil
        }
    }

    /// The true time now.
    public var trueNow: Date {
        guard let pinnedUnix else { return Date() }
        guard follows else { return Date(timeIntervalSince1970: pinnedUnix) }
        return Date(timeIntervalSince1970: pinnedUnix + (Date().timeIntervalSince1970 - systemAtPin))
    }

    /// The zone the scenes read (nil = the machine's).
    var timeZone: TimeZone? { zone }
}

public final class WebShow {
    public let size: PixelSize
    public let engine: WebEngine
    let director: Director
    /// This show's scenes' clock (the Mac host's rule, per show).
    private(set) var showClock = ShowClock()
    /// The picture after `step`: RGBA, `size.count × 4` bytes, alpha 255.
    public let rgba: UnsafeMutableBufferPointer<UInt8>
    /// The box the scenes keep clear of as they are built (nil: none). Moves nothing already on screen.
    public var keepClear: SceneBox?
    private var seek: Seek?
    /// A seek asked for while the show was dissolving between scenes: it starts once that has landed.
    private var pendingSeek: Double?

    enum Seek {
        /// The fresh road: the same place at the target, built at the next step.
        case building(target: Double)
        /// The run-on road: the scene itself, run on unseen while a still of it stays up.
        case running(target: Double, scene: any AmbientScene, seed: UInt64, isColor: Bool, remaining: Double,
                     landingLeft: Double)
        /// The turned year dissolving in.
        case landing(target: Double)

        var target: Double {
            switch self {
            case let .building(t), let .running(t, _, _, _, _, _), let .landing(t): t
            }
        }
    }

    /// The Director's config for a show: the web order, staying put, Ambient's dissolve and frame rate
    /// unless the page gives its own.
    static func config(dissolveSeconds: Double?, fps: Double?) -> AmbientConfig {
        var c = AmbientConfig()
        c.fps = fps.map { $0.isFinite ? clamp($0, 1, 240) : 12 } ?? 12
        c.dissolveSeconds = dissolveSeconds.map { $0.isFinite ? clamp($0, 0, 30) : 3 } ?? 3
        c.advance = false
        c.shuffle = false
        c.rotateMinutes = 0
        c.order = WebScenes.listed.map(\.name)
        c.defaultOrder = c.order
        return c
    }

    static var catalog: SceneCatalog { SceneCatalog(types: WebScenes.all.map(\.type)) }

    /// The smallest show, in scene pixels each way. Below it some scenes cannot lay themselves out (the
    /// city's street is some sixty rows tall; the night sky's dome and the tea garden fail under 40): a
    /// size sweep of every scene through every season traps nothing from 64 × 64 up (VX-1099), so the glue
    /// refuses anything smaller rather than let one scene take the whole module down.
    public static let minimumSide = 64
    /// The largest, each way.
    public static let maximumSide = 4096

    /// A show of `scene` (a name the module carries; nil when it carries none such, or for a size outside
    /// `minimumSide … maximumSide`).
    public init?(scene: String, size: PixelSize, seed: UInt64, dissolveSeconds: Double? = nil, fps: Double? = nil,
                 keepClear: SceneBox? = nil, engine: WebEngine = .shared) {
        guard WebScenes.scene(named: scene) != nil,
              (WebShow.minimumSide...WebShow.maximumSide).contains(size.width),
              (WebShow.minimumSide...WebShow.maximumSide).contains(size.height) else { return nil }
        self.size = size
        self.engine = engine
        self.keepClear = keepClear
        rgba = .allocate(capacity: size.count * 4)
        rgba.initialize(repeating: 0)
        let config = WebShow.config(dissolveSeconds: dissolveSeconds, fps: fps)
        var made: Director?
        WebShow.pinned(engine: engine, clock: ShowClock(), keepClear: keepClear) {
            made = Director(size: size, config: config, seed: seed, start: scene, stay: true, catalog: WebShow.catalog)
        }
        director = made!
        for i in 0..<size.count { rgba[i * 4 + 3] = 255 }
    }

    /// This show at `size` (VX-1155): a NEW show, through the Director's rebuild (`Director.rebuilt`), so it
    /// carries what a rebuild carries — the scene this show is on (while one dissolves in by `go` or
    /// `restart`, that one), its place in its year and its hour — and this show's config (the speed, the frame
    /// rate, the dissolve) and its scenes' clock. A turn of the year under way is finished by it: the new show
    /// stands at the last phase asked, at the middle of a day, with nothing left turning. Fresh: the seed, the
    /// pointer (it has not met the new show), `keepClear` (the box for the new size, nil for none). This show
    /// is untouched. Nil for a size outside `minimumSide … maximumSide`.
    public func remake(size: PixelSize, seed: UInt64, keepClear: SceneBox?) -> WebShow? {
        guard (WebShow.minimumSide...WebShow.maximumSide).contains(size.width),
              (WebShow.minimumSide...WebShow.maximumSide).contains(size.height) else { return nil }
        var turningTo: (year: Double, day: Double?)?
        // The last phase asked: a season asked while the last turn still dissolves in waits behind it
        // (`pendingSeek`) and is where the turn under way was going in the end. Not `yearPhase()`, which
        // answers the landing turn's phase first — what the page lights while that turn lands.
        if let year = webYear, let phase = pendingSeek ?? seek?.target {
            turningTo = (year.toScene(phase), 0.5)
        }
        return WebShow(remaking: self, size: size, seed: seed, keepClear: keepClear, turningTo: turningTo)
    }

    private init(remaking old: WebShow, size: PixelSize, seed: UInt64, keepClear: SceneBox?,
                 turningTo: (year: Double, day: Double?)?) {
        self.size = size
        engine = old.engine
        self.keepClear = keepClear
        showClock = old.showClock
        rgba = .allocate(capacity: size.count * 4)
        rgba.initialize(repeating: 0)
        var made: Director?
        WebShow.pinned(engine: engine, clock: showClock, keepClear: keepClear) {
            made = old.director.rebuilt(size: size, config: old.director.config, seed: seed, turningTo: turningTo)
        }
        director = made!
        for i in 0..<size.count { rgba[i * 4 + 3] = 255 }
    }

    deinit { rgba.deallocate() }

    // MARK: Stepping

    /// Advance by `dt` real seconds and paint `rgba`. A long gap is the Director's to cap.
    public func step(dt: Double) {
        showClock.advance(realSeconds: dt, speed: director.speed, fps: director.config.fps)
        withEnvironment {
            if seek == nil, let pending = pendingSeek, !director.isDissolving {
                pendingSeek = nil
                startSeek(pending)
            }
            progressSeek()
            director.step(dt: dt)
            if case .landing = seek, !director.isDissolving { seek = nil }
        }
        copyFrame()
    }

    private func copyFrame() {
        let n = size.count
        let f = director.frame32
        rgba.withMemoryRebound(to: UInt32.self) { out in
            for i in 0..<n {
                let p = f[i]
                // 0xFFRRGGBB → bytes R, G, B, A (little-endian: 0xAABBGGRR).
                out[i] = (p & 0xFF00_FF00) | ((p >> 16) & 0xFF) | ((p & 0xFF) << 16) | 0xFF00_0000
            }
        }
    }

    // MARK: What is on screen

    /// The scene on screen: the one dissolving in, while one is (the one she asked for).
    public var sceneName: String { director.incomingName ?? director.currentName }
    public var dissolving: Bool { director.isDissolving }
    public var seeking: Bool { seek != nil || pendingSeek != nil }

    public var speed: Double {
        get { director.speed }
        set {
            guard newValue.isFinite else { return }
            withEnvironment { director.config.speed = AmbientConfig.clampedSpeed(newValue) }
        }
    }

    // MARK: Moving on

    /// Ambient's dissolve to that scene. A name the module does not carry changes nothing. A seek in
    /// progress is dropped (from a held still, the dissolve starts from that still).
    public func go(_ name: String) {
        guard WebScenes.scene(named: name) != nil else { return }
        seek = nil
        pendingSeek = nil
        withEnvironment { director.go(to: name) }
    }

    /// The same scene afresh, from a new seed. Ignored mid-dissolve (as on the Mac); drops a seek.
    public func restart() {
        guard !director.isDissolving else { return }
        seek = nil
        pendingSeek = nil
        withEnvironment { director.restart() }
    }

    // MARK: The pointer (scene pixels, y down)

    public func pointerMoved(x: Double, y: Double) {
        withEnvironment { director.pointerMoved(x: x, y: y) }
    }

    public func pointerLeft() {
        withEnvironment { director.pointerLeft() }
    }

    /// A click is a move to the point, then the click (as the Mac host reports one).
    public func pointerClicked(x: Double, y: Double) {
        withEnvironment {
            director.pointerMoved(x: x, y: y)
            director.pointerClicked(x: x, y: y)
        }
    }

    // MARK: The year

    /// The year the scene on screen keeps, when it keeps one.
    var webYear: WebYear? { WebScenes.scene(named: sceneName)?.year }

    /// 0 ..< 1 through the scene's year, 0 the first day of spring and the seasons the quarters (nil: no
    /// year). While a seek runs, the phase it is turning to.
    public func yearPhase() -> Double? {
        if let s = seek { return s.target }
        if let p = pendingSeek { return p }
        guard let year = webYear else { return nil }
        return year.pagePhase(of: director.incomingScene ?? director.currentScene)
    }

    /// Turn the year to this phase: the scene runs on unseen (or the same place is built at it) and the
    /// new state dissolves in. Always forward: a phase behind the present is most of a year ahead. A scene
    /// with no year ignores it; one dissolving in turns once it has landed.
    public func seekYear(_ phase: Double) {
        guard phase.isFinite, webYear != nil else { return }
        let target = WebYear.wrap(phase)
        // Dissolving between scenes, or the turned year dissolving in: it turns once that has landed.
        if director.isDissolving {
            pendingSeek = target
            return
        }
        pendingSeek = nil
        withEnvironment { startSeek(target) }
    }

    private func startSeek(_ target: Double) {
        guard let year = webYear else { seek = nil; return }
        switch year.road {
        case .fresh:
            seek = .building(target: target)
        case let .runOn(landing, landingCap):
            let scene: any AmbientScene
            let seed: UInt64, isColor: Bool
            if case let .running(_, s, sd, c, _, _) = seek {
                scene = s; seed = sd; isColor = c
            } else {
                scene = director.currentScene
                seed = director.currentSeed
                isColor = type(of: scene).isColor
            }
            guard let seasonal = scene as? any SeasonalScene else { seek = nil; return }
            var ahead = year.toScene(target) - seasonal.sceneYear
            if ahead < 0 { ahead += 1 }
            if ahead >= 1 { ahead -= 1 }
            if case .running = seek {} else { director.holdPicture() }
            seek = .running(target: target, scene: scene, seed: seed, isColor: isColor,
                            remaining: ahead * type(of: seasonal).yearSeconds, landingLeft: landing == nil ? 0 : landingCap)
        }
    }

    /// One step's share of a seek: build, or run the scene on for at most the engine's budget, and hand
    /// the result to the Director's dissolve once it is ready.
    private func progressSeek() {
        guard let s = seek else { return }
        switch s {
        case let .building(target):
            guard let year = webYear, case .fresh = year.road,
                  let type = WebScenes.scene(named: sceneName)?.type as? any SeasonalScene.Type else { seek = nil; return }
            // The same place (this size and seed) standing at the phase: SeasonalScene's placing initialiser.
            let scene = type.init(size: size, seed: director.currentSeed, year: year.toScene(target), day: nil)
            director.dissolve(into: scene, isColor: type.isColor, seed: director.currentSeed)
            seek = .landing(target: target)
        case .running(let target, let scene, let seed, let isColor, var remaining, var landingLeft):
            guard let year = webYear, case let .runOn(landing, _) = year.road else { seek = nil; return }
            let clock = ContinuousClock()
            let start = clock.now
            let budget = Duration.nanoseconds(Int64(max(0, engine.seekBudgetMilliseconds) * 1_000_000))
            let slice = 1.0 / 15
            var done = false
            // At least one slice a step, however small the budget.
            repeat {
                if remaining > 1e-9 {
                    let h = min(slice, remaining)
                    scene.update(dt: h)
                    remaining -= h
                } else if landingLeft > 1e-9, let window = landing,
                          let day = (scene as? any SeasonalScene)?.sceneDay, !window.contains(day) {
                    let h = min(slice, landingLeft)
                    scene.update(dt: h)
                    landingLeft -= h
                } else {
                    done = true
                    break
                }
            } while clock.now - start < budget
            if done {
                director.dissolve(into: scene, isColor: isColor, seed: seed)
                seek = .landing(target: target)
            } else {
                seek = .running(target: target, scene: scene, seed: seed, isColor: isColor, remaining: remaining,
                                landingLeft: landingLeft)
            }
        case .landing:
            break
        }
    }

    // MARK: The environment

    private func withEnvironment(_ body: () -> Void) {
        WebShow.pinned(engine: engine, clock: showClock, keepClear: keepClear, body)
    }

    /// Runs `body` with the shared environment pinned to this show's clocks, the visitor's zone and clock
    /// style and this show's box to keep clear, then lets the environment follow the machine again.
    static func pinned(engine: WebEngine, clock: ShowClock, keepClear: SceneBox?, _ body: () -> Void) {
        let env = AmbientEnvironment.shared
        let real = engine.trueNow
        env.realNow = real
        env.now = clock.now(real: real)
        env.setTimeZone(engine.timeZone)
        env.setTwelveHourClock(engine.twelveHour)
        env.keepClear = keepClear
        body()
        env.followWallClock()
        env.setTimeZone(nil)
        env.setTwelveHourClock(nil)
        env.keepClear = nil
    }
}
