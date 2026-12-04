import Foundation

// The scene system: a protocol every scene implements, the registry that names them, the picker that
// weighs them, and the Director that runs one (or two, mid-dissolve) and hands the host 32-bit
// frames. Adding a scene = one type conforming to `AmbientScene` under `Scenes/<Name>/` and one line in
// `SceneRegistry.all`; it then plays at weight 1 until a config says otherwise (Config.swift). The
// protocol is the contract of notes/plan.md §3.1, with the second edition's additions
// (notes/vx-1035-plan.md §3): groups, titles, the play order, the queue, previous, go-to, restart and
// speed.

/// The families the show and the browser group scenes into. `allCases` is the default order of groups.
public enum SceneGroup: String, Sendable, CaseIterable, Codable {
    case seasons, water, places, blackAndWhite

    /// What the browser calls the group.
    public var title: String {
        switch self {
        case .seasons: "Seasons"
        case .water: "Water"
        case .places: "Places"
        case .blackAndWhite: "Black & white"
        }
    }
}

public protocol AmbientScene: AnyObject {
    /// The name `ambient on --scene NAME` and the config use.
    static var name: String { get }
    /// One line for `ambient list`.
    static var summary: String { get }
    /// True for a colour scene: the Director then calls `draw(into: ColorCanvas)` and shows it as
    /// painted. False (the default) for a 1-bit scene: `draw(into: Canvas)`, dithered to black and white.
    static var isColor: Bool { get }
    /// The scene's family. Default: `.places` for a colour scene, `.blackAndWhite` for a 1-bit one.
    static var group: SceneGroup { get }
    /// What the browser calls the scene. Default: the name with hyphens as spaces and its first letter
    /// a capital ("koi-ripple" → "Koi ripple").
    static var title: String { get }
    /// Setup: build the scene for a canvas of this size. The same seed always builds the same scene.
    init(size: PixelSize, seed: UInt64)
    /// Advance the simulation by `dt` seconds (the Director keeps every step at or under 1/15 s). At a
    /// high speed it is called many times a frame, so a scene never counts frames or calls, never reads
    /// the system clock (only `AmbientEnvironment.shared.now`), and a scene with seasons makes its year a
    /// pure function of the `dt` it has been given.
    func update(dt: Double)
    /// 1-bit scenes implement this: paint the current state as intensities; the Director dithers it to
    /// 1 bit. The canvas arrives cleared to black. Default: nothing.
    func draw(into canvas: Canvas)
    /// Colour scenes implement this: paint the current state in colour; the Director shows it as it is.
    /// The canvas arrives cleared to black. Default: nothing.
    func draw(into canvas: ColorCanvas)
    /// The pointer is at this point, in scene pixels (y down, origin top-left). Default: nothing.
    func pointerMoved(x: Double, y: Double)
    /// The pointer went still (about 4 s) or left the scene. Default: nothing.
    func pointerLeft()
    /// A click at this point, in scene pixels. Default: nothing.
    func pointerClicked(x: Double, y: Double)
}

public extension AmbientScene {
    static var isColor: Bool { false }
    static var group: SceneGroup { isColor ? .places : .blackAndWhite }
    static var title: String { SceneTitle.from(name: name) }
    func draw(into canvas: Canvas) {}
    func draw(into canvas: ColorCanvas) {}
    func pointerMoved(x: Double, y: Double) {}
    func pointerLeft() {}
    func pointerClicked(x: Double, y: Double) {}
}

/// The default title rule, apart so it can be pinned on any name.
public enum SceneTitle {
    /// "koi-ripple" → "Koi ripple"; "" → "".
    public static func from(name: String) -> String {
        let spaced = name.replacingOccurrences(of: "-", with: " ")
        guard let first = spaced.first else { return spaced }
        return first.uppercased() + spaced.dropFirst()
    }
}

/// The scenes a Director may build. The app always uses the registry; a test hands in its own.
struct SceneCatalog {
    let types: [any AmbientScene.Type]
    static var registered: SceneCatalog { SceneCatalog(types: SceneRegistry.all) }
    func type(named name: String) -> (any AmbientScene.Type)? { types.first { $0.name == name } }
}

public enum ScenePicker {
    /// A weighted-random pick. With more than one candidate the current scene is left out, so a
    /// rotation always changes the picture; with one, it is picked again (the Director re-seeds it).
    public static func pick(from scenes: [SceneWeight], excluding current: String?,
                            using rng: inout SplitMix64) -> String {
        var pool = scenes.filter { $0.weight > 0 }
        if pool.count > 1, let current { pool.removeAll { $0.name == current } }
        guard !pool.isEmpty else { return scenes.first?.name ?? KoiPond.name }
        let total = pool.reduce(0) { $0 + $1.weight }
        var r = rng.unit() * total
        for s in pool {
            r -= s.weight
            if r < 0 { return s.name }
        }
        return pool[pool.count - 1].name
    }
}

/// Runs the show: the current scene, the play order and its cursor, the queue, the rotation clock, the
/// dissolve and the speed. The host calls `step` once per frame and shows `frame32`.
///
/// How the next scene is chosen (notes/vx-1035-plan.md §3): the head of the queue if there is one; else,
/// in order (`config.shuffle` false), the next playable scene after the order's cursor in the play
/// order (`AmbientConfig.playOrder`), wrapping, a scene turned off skipped; else, under shuffle, the
/// weighted-random pick. The cursor is where the order stands: it follows the scene on screen whenever
/// that arrived by the order, by `go(to:)`, by start-up or by the shuffle; a queued scene does not move
/// it, so after a queued scene the order resumes where it was. Every choice spends one draw of the
/// show's random stream whether it needs one or not, so a scene's seed never depends on how it was
/// chosen.
///
/// Time: the scenes advance by the real seconds × `speed` (`simulatedSeconds`), in slices of at most
/// 1/15 s; the rotation's minutes, the dissolve and the pointer's rest are real time. What the scenes'
/// wall clock (`AmbientEnvironment.now`) does at speed is `ShowClock`, which the host feeds beside
/// `step`.
public final class Director {
    public let size: PixelSize
    /// May be replaced while running (the settings pane): weights and minutes take effect at once — the
    /// scene on screen keeps playing, on its new length. A scene the new config turns off never lands:
    /// on screen, it dissolves away at once; dissolving in, another is chosen in its place
    /// (`leaveWhatIsOff`). A scene that was already off (one she asked for by name) is left alone.
    /// `fps` and `pixelScale` are the host's to apply (a new pixel size is a new Director: `rebuilt`).
    public var config: AmbientConfig { didSet { refreshRotation(); leaveWhatIsOff(was: oldValue) } }
    public private(set) var currentName: String
    public private(set) var isDissolving = false
    /// The scene dissolving in, while one is.
    public var incomingName: String? { incoming?.name }
    /// The frame, valid after `step`: one `0xFFRRGGBB` per pixel, row-major (B, G, R, A in memory —
    /// the layout of a `premultipliedFirst | byteOrder32Little` bitmap, so the host hands it over as it
    /// is). A 1-bit scene's pixels are exactly black `0xFF000000` or white `0xFFFFFFFF`, the same
    /// ordered dither as ever; a colour scene's are what it painted.
    public let frame32: UnsafeMutableBufferPointer<UInt32>
    /// When true, rotation never fires (`--stay`); `next()` still works. (`config.advance` false — the
    /// panel's "stay until Space" — holds the show the same way, whatever any scene's minutes say.)
    public var stay: Bool
    /// "Play next": the scenes queued by name, in the order they will play. A name is in it at most
    /// once; it is never saved.
    public private(set) var queue: [String]
    /// The order's cursor: the scene of the play order the show stands at (the scene on screen, unless
    /// that one was queued, or is still dissolving in).
    public private(set) var cursor: String
    /// The scene on screen before the one on screen now (one step of history: `previous()` under
    /// shuffle goes back to it). A fresh copy of the same scene does not count.
    public private(set) var shownBefore: String?

    private let catalog: SceneCatalog
    private var rng: SplitMix64
    private var current: any AmbientScene
    private var currentIsColor: Bool
    /// The seed the scene on screen was built from (the web glue builds the same place at another time of
    /// year from it, VX-1099).
    private(set) var currentSeed: UInt64
    private var incoming: Incoming?
    private var dissolveProgress = 0.0
    private var sinceRotate = 0.0
    /// Seconds the current scene plays before the next (its own minutes, else the config's); 0 = it stays.
    private var rotateAfter = 0.0
    /// A pointer the current scene has been told about and not yet told has left.
    private var pointerPresent = false
    private var pointerStill = 0.0
    /// A pointer that has not moved for this long has left, as far as a scene is concerned.
    public static let pointerRestSeconds = 4.0
    /// One of each surface is enough: a scene draws into a cleared one and it is copied out at once.
    private let canvas: Canvas
    private var colorCanvas: ColorCanvas?
    private let incomingFrame32: UnsafeMutableBufferPointer<UInt32>
    /// Each pixel's moment in the dissolve, uniform in [0, 1): the classic random pixel dissolve.
    private let dissolveOrder: [Float]
    private let oneBit: UnsafeMutableBufferPointer<UInt8>
    private var oneBitIsStale = true

    /// How a scene came to be on screen (or dissolving in), which decides whether the cursor follows it.
    enum Arrival: Equatable {
        case startUp, order, go, queued, shuffle, history, restart
        /// A queued scene is a detour from the order, and a restart is the same scene again.
        var movesCursor: Bool { self != .queued && self != .restart }
    }

    private struct Incoming {
        let name: String
        let scene: any AmbientScene
        let isColor: Bool
        let arrival: Arrival
        let seed: UInt64
    }

    /// What a new Director takes over from the one it replaces (`rebuilt`).
    struct Carry {
        var cursor: String?
        var queue: [String] = []
        var shownBefore: String?
        /// With no `start`: the scene the first choice leaves out (as a rotation away from it would),
        /// and the one shown before the chosen scene.
        var leaving: String?
        /// With a `start`: whether the cursor follows it (it does at a plain start-up).
        var startMovesCursor = true
        /// With a `start` that keeps a year (`SeasonalScene`): the point of its own year, and of its own day,
        /// it is built standing at (nil: the seed's own) — the place of the scene a rebuild lands on.
        var year: Double?
        var day: Double?
    }

    public convenience init(size: PixelSize, config: AmbientConfig, seed: UInt64, start: String? = nil, stay: Bool = false) {
        self.init(size: size, config: config, seed: seed, start: start, stay: stay, catalog: .registered)
    }

    /// `start`, when the catalog knows it, is the first scene (on or off — she asked for it by name);
    /// with none the first scene is chosen as `next()` would choose, from the carried cursor and queue —
    /// at a plain start-up, the first playable scene of the play order (or the weighted pick, under
    /// shuffle).
    init(size: PixelSize, config: AmbientConfig, seed: UInt64, start: String? = nil, stay: Bool = false,
         catalog: SceneCatalog, carry: Carry = Carry()) {
        self.size = size
        self.config = config
        self.stay = stay
        self.catalog = catalog
        rng = SplitMix64(seed: seed)
        var queue = carry.queue
        let name: String
        let arrival: Arrival
        if let start, catalog.type(named: start) != nil {
            name = start
            arrival = carry.startMovesCursor ? .startUp : .restart
        } else {
            let choice = Director.choose(config, catalog, queue: queue, cursor: carry.cursor, leaving: carry.leaving, using: &rng)
            if choice.arrival == .queued { queue.removeFirst() }
            name = choice.name
            arrival = choice.arrival
        }
        self.queue = queue
        currentName = name
        cursor = arrival.movesCursor ? name : carry.cursor ?? name
        if let leaving = carry.leaving, leaving != name { shownBefore = leaving } else { shownBefore = carry.shownBefore }
        let type = catalog.type(named: name) ?? KoiPond.self
        currentSeed = rng.next()
        let placed = start != nil && name == start
        current = Director.build(type, size: size, seed: currentSeed,
                                 year: placed ? carry.year : nil, day: placed ? carry.day : nil)
        currentIsColor = type.isColor
        canvas = Canvas(size: size)
        colorCanvas = type.isColor ? ColorCanvas(size: size) : nil
        frame32 = .allocate(capacity: size.count)
        frame32.initialize(repeating: 0xFF00_0000)
        incomingFrame32 = .allocate(capacity: size.count)
        incomingFrame32.initialize(repeating: 0xFF00_0000)
        oneBit = .allocate(capacity: size.count)
        oneBit.initialize(repeating: 0)
        var orderRNG = SplitMix64(seed: seed ^ 0xD15_501E)
        dissolveOrder = (0..<size.count).map { _ in Float(orderRNG.unit()) }
        refreshRotation()
    }

    private func refreshRotation() {
        rotateAfter = max(0, config.minutes(for: currentName)) * 60
    }

    /// The names a config plays (positive weight, or the koi floor when nothing is on).
    private static func on(_ config: AmbientConfig, _ catalog: SceneCatalog) -> Set<String> {
        Set(config.playable(in: catalog).map(\.name))
    }

    /// After a config change: the scene dissolving in, if the new config has just turned it off, is
    /// replaced by what `next()` would choose now (the dissolve goes on from where it is, into it); else
    /// the scene on screen, if the new config has just turned it off, starts dissolving to the next now.
    /// A scene that was off before the change too — one she asked for by name — is left alone. (Ladder
    /// round 1, F4: turning off the incoming scene mid-dissolve used to land it for its full minutes.)
    private func leaveWhatIsOff(was old: AmbientConfig) {
        let wasOn = Director.on(old, catalog), isOn = Director.on(config, catalog)
        func turnedOff(_ name: String) -> Bool { wasOn.contains(name) && !isOn.contains(name) }
        if let inc = incoming {
            guard turnedOff(inc.name) else { return }
            let choice = Director.choose(config, catalog, queue: queue, cursor: cursor, leaving: currentName, using: &rng)
            if choice.arrival == .queued { queue.removeFirst() }
            replaceIncoming(with: choice.name, choice.arrival)
        } else if turnedOff(currentName) {
            next()
        }
    }

    /// The Director for a new picture size — the Mac host's `rebuildPicture` (a new pixel size) and the web
    /// glue's `remake` — at `size`, on `config`, from a new seed. What survives a rebuild is decided here and
    /// only here, for both hosts (VX-1155, R-A2):
    ///
    /// - The scene it lands on: the scene on screen, unless `config` has just turned that one off or the
    ///   show was dissolving away from one that is off — then the scene that was dissolving in, unless
    ///   `config` has just turned that one off too — then what `next()` would choose. What she asked for is
    ///   not lost: a scene dissolving in by `go(to:)` is where the new Director starts, and a queued one goes
    ///   back to the head of the queue. (Ladder round 2, R2-1: the rebuild used to start on the scene she had
    ///   just turned off and play it for its full minutes.)
    /// - Its place in its year and its hour (`SeasonalScene`): the new scene is built standing where the
    ///   scene it lands on stood — the scene dissolving in when the rebuild lands on it by name (a fresh copy
    ///   of the same scene included, so R's new beginning is kept, not undone), else the scene on screen. A
    ///   scene that arrives because the old one went is a new scene and carries nothing of the old.
    /// - The cursor, the queue, the history and `stay`; the config's `shuffle`, `speed` and frame rate.
    ///
    /// Everything else is fresh: the seed, so the place is drawn anew; a dissolve in progress does not
    /// carry over.
    public func rebuilt(size: PixelSize, config new: AmbientConfig, seed: UInt64) -> Director {
        rebuilt(size: size, config: new, seed: seed, turningTo: nil)
    }

    /// `turningTo`: a turn of the year under way on the scene the rebuild lands on (the web glue's
    /// `seekYear`) — the point of its own year, and of its own day, the turn is taking it to. The new
    /// Director stands there, with nothing left turning.
    func rebuilt(size: PixelSize, config new: AmbientConfig, seed: UInt64,
                 turningTo: (year: Double, day: Double?)?) -> Director {
        let wasOn = Director.on(config, catalog), isOn = Director.on(new, catalog)
        func turnedOff(_ name: String) -> Bool { wasOn.contains(name) && !isOn.contains(name) }
        var carry = Carry(cursor: cursor, queue: queue, shownBefore: shownBefore)
        let asked = incoming.map { $0.arrival == .go && !turnedOff($0.name) } ?? false
        let start: String?
        /// The scene whose place in its year the new one takes: the one the rebuild lands on.
        let landsOn: (any AmbientScene)?
        if !asked, !turnedOff(currentName), isOn.contains(currentName) || incoming == nil {
            start = currentName
            carry.startMovesCursor = false
            if let inc = incoming, inc.arrival == .queued, !turnedOff(inc.name), !queue.contains(inc.name) {
                carry.queue.insert(inc.name, at: 0)
            }
            // A fresh copy of the same scene dissolving in (R; a rotation with one scene on) is where it lands;
            // a queued one went back to the queue above, and it lands on the scene on screen.
            landsOn = incoming.flatMap { $0.name == currentName && $0.arrival != .queued ? $0.scene : nil } ?? current
        } else if let inc = incoming, !turnedOff(inc.name) {
            start = inc.name
            carry.startMovesCursor = inc.arrival.movesCursor
            if inc.name != currentName { carry.shownBefore = currentName }
            landsOn = inc.scene
        } else {
            start = nil
            carry.leaving = currentName
            landsOn = nil
        }
        if start != nil {
            if let turningTo {
                carry.year = turningTo.year
                carry.day = turningTo.day
            } else if let seasonal = landsOn as? any SeasonalScene {
                carry.year = seasonal.sceneYear
                carry.day = seasonal.sceneDay
            }
        }
        return Director(size: size, config: new, seed: seed, start: start, stay: stay, catalog: catalog, carry: carry)
    }

    /// A scene of `type` at this size and seed: standing at `year` and `day` of its own (`SeasonalScene`)
    /// when either is given and it keeps a year, else as its plain initialiser builds it.
    static func build(_ type: any AmbientScene.Type, size: PixelSize, seed: UInt64, year: Double?, day: Double?)
        -> any AmbientScene {
        if year != nil || day != nil, let seasonal = type as? any SeasonalScene.Type {
            return seasonal.init(size: size, seed: seed, year: year, day: day)
        }
        return type.init(size: size, seed: seed)
    }

    deinit {
        frame32.deallocate()
        incomingFrame32.deallocate()
        oneBit.deallocate()
    }

    /// The frame as 1 bit (0 / 255 per pixel), valid after `step` — what the Director handed out before
    /// colour, kept for callers not yet on `frame32`. A 1-bit scene reads here exactly as it always
    /// did; a colour scene reads as its brightness, ordered-dithered. Filled only when asked for.
    public var frame: UnsafeMutableBufferPointer<UInt8> {
        if oneBitIsStale {
            let w = size.width
            for y in 0..<size.height {
                let row = y * w
                let by = (y & 3) << 2
                for x in 0..<w {
                    let p = frame32[row + x]
                    // Rec. 709 brightness in 0…255 (54 + 183 + 19 = 256, so black is 0 and white 255).
                    let luma = (((p >> 16) & 0xFF) * 54 + ((p >> 8) & 0xFF) * 183 + (p & 0xFF) * 19) >> 8
                    oneBit[row + x] = Float(luma) > Dither.bayer4[by | (x & 3)] * 255 ? 255 : 0
                }
            }
            oneBitIsStale = false
        }
        return oneBit
    }

    private func make(_ name: String) -> (scene: any AmbientScene, isColor: Bool, seed: UInt64) {
        let type = catalog.type(named: name) ?? KoiPond.self
        if type.isColor, colorCanvas == nil { colorCanvas = ColorCanvas(size: size) }
        let seed = rng.next()
        return (type.init(size: size, seed: seed), type.isColor, seed)
    }

    // MARK: The play order and the queue

    /// Every scene of the catalog, once, in the order the show plays them (`AmbientConfig.playOrder`).
    public var playOrder: [String] { config.playOrder(in: catalog) }

    /// How fast the scenes' own time runs: the config's `speed`, clamped (`AmbientConfig.clampedSpeed`).
    public var speed: Double { AmbientConfig.clampedSpeed(config.speed) }

    /// The playable scene `step` places from `cursor` along the play order (+1 the next, −1 the one
    /// before), wrapping, a scene turned off skipped; the cursor's own scene once the rest are off. A
    /// cursor the order does not hold stands before the first scene (and after the last).
    static func orderStep(_ config: AmbientConfig, _ catalog: SceneCatalog, from cursor: String?, by step: Int) -> String {
        let order = config.playOrder(in: catalog)
        let on = Director.on(config, catalog)
        let n = order.count
        guard n > 0 else { return config.playable(in: catalog)[0].name }
        let at = cursor.flatMap { order.firstIndex(of: $0) } ?? (step > 0 ? n - 1 : 0)
        for k in 1...n {
            let name = order[((at + step * k) % n + n) % n]
            if on.contains(name) { return name }
        }
        return config.playable(in: catalog)[0].name // nothing of the order is on: the floor
    }

    /// What `next()` brings in: the queue's head; else the order's next after `cursor`; else (shuffle)
    /// the weighted pick, leaving `leaving` out when there is a choice. Spends exactly one draw.
    static func choose(_ config: AmbientConfig, _ catalog: SceneCatalog, queue: [String], cursor: String?,
                       leaving: String?, using rng: inout SplitMix64) -> (name: String, arrival: Arrival) {
        if let head = queue.first {
            _ = rng.next()
            return (head, .queued)
        }
        if config.shuffle {
            return (ScenePicker.pick(from: config.playable(in: catalog), excluding: leaving, using: &rng), .shuffle)
        }
        _ = rng.next()
        return (orderStep(config, catalog, from: cursor, by: 1), .order)
    }

    /// What `next()` would show now — or, mid-dissolve, once the scene dissolving in has landed. (For the
    /// browser: it reads the random stream without spending it, so it is exactly what `next()` draws.)
    public var upNext: String {
        var peek = rng
        let landed = incoming?.name ?? currentName
        let at = incoming.flatMap { $0.arrival.movesCursor ? $0.name : nil } ?? cursor
        return Director.choose(config, catalog, queue: queue, cursor: at, leaving: landed, using: &peek).name
    }

    /// Queues a scene to play next (after any already queued): it plays at the next `next()` or
    /// rotation, on or off (she asked for it by name), and does not move the cursor. A name already
    /// queued, or one the catalog does not know, changes nothing.
    public func enqueue(_ name: String) {
        guard catalog.type(named: name) != nil, !queue.contains(name) else { return }
        queue.append(name)
    }

    /// Takes a scene out of the queue.
    public func dequeue(_ name: String) {
        queue.removeAll { $0 == name }
    }

    public func clearQueue() {
        queue.removeAll()
    }

    // MARK: Moving on

    private func begin(_ name: String, _ arrival: Arrival) {
        let made = make(name)
        incoming = Incoming(name: name, scene: made.scene, isColor: made.isColor, arrival: arrival, seed: made.seed)
        dissolveProgress = 0
        isDissolving = true
    }

    /// A new scene in place of the one dissolving in; the dissolve goes on from where it is.
    private func replaceIncoming(with name: String, _ arrival: Arrival) {
        let made = make(name)
        incoming = Incoming(name: name, scene: made.scene, isColor: made.isColor, arrival: arrival, seed: made.seed)
    }

    /// Begin dissolving to the next scene now (`ambient next`, the Space key, a rotation): the queue's
    /// head, else the order's next after the cursor, else (shuffle) the weighted pick. With one playable
    /// scene this dissolves into a freshly seeded copy of it. Ignored mid-dissolve.
    public func next() {
        guard incoming == nil else { return }
        let choice = Director.choose(config, catalog, queue: queue, cursor: cursor, leaving: currentName, using: &rng)
        if choice.arrival == .queued { queue.removeFirst() }
        begin(choice.name, choice.arrival)
    }

    /// Begin dissolving to the scene before: in order, the playable scene before the cursor (wrapping);
    /// under shuffle, the scene shown before this one, if there was one (else nothing). The queue is
    /// left as it is. Ignored mid-dissolve.
    public func previous() {
        guard incoming == nil else { return }
        if config.shuffle {
            guard let back = shownBefore, catalog.type(named: back) != nil else { return }
            _ = rng.next()
            begin(back, .history)
        } else {
            _ = rng.next()
            begin(Director.orderStep(config, catalog, from: cursor, by: -1), .order)
        }
    }

    /// Dissolve to this scene now, on or off (she asked for it by name), and move the cursor to it so the
    /// order goes on from there. Mid-dissolve it replaces the scene dissolving in and the dissolve goes
    /// on from where it is; a queued scene it interrupts goes back to the head of the queue — unless it
    /// is queued again already (a name is in the queue at most once; ladder round 1, m1). A scene she
    /// goes to leaves the queue. A name the catalog does not know changes nothing.
    public func go(to name: String) {
        guard catalog.type(named: name) != nil else { return }
        if let inc = incoming, inc.arrival == .queued, !queue.contains(inc.name) { queue.insert(inc.name, at: 0) }
        queue.removeAll { $0 == name }
        _ = rng.next()
        if incoming != nil { replaceIncoming(with: name, .go) } else { begin(name, .go) }
    }

    /// Dissolve into a freshly seeded copy of the scene on screen. The cursor stays. Ignored mid-dissolve.
    public func restart() {
        guard incoming == nil else { return }
        _ = rng.next()
        begin(currentName, .restart)
    }

    // MARK: Time

    /// The scenes' advance for one step of `dt` real seconds: `dt × speed`, capped at `speed × 2 / fps`
    /// so that a slow frame cannot snowball into a slower one.
    public func simulatedSeconds(forRealSeconds dt: Double) -> Double {
        Director.simulatedSeconds(forRealSeconds: dt, speed: speed, fps: config.fps)
    }

    /// The longest real gap one step takes in (a wake from display sleep counts as this).
    public static let longestStep = 0.5

    /// The rule itself, which the scenes' clock follows too (`ShowClock`), so that on a slow frame the
    /// scenes' clock and their simulation move on by the same amount (ladder round 1, n1): `dt` (at most
    /// `longestStep`) × `speed`, capped at `speed × 2 / fps`. A frame rate that is no number counts as 12.
    public static func simulatedSeconds(forRealSeconds dt: Double, speed: Double, fps: Double) -> Double {
        let s = AmbientConfig.clampedSpeed(speed)
        let f = fps.isFinite && fps > 0 ? fps : 12
        let real = clamp(dt.isFinite ? dt : 0, 0, longestStep)
        return min(real * s, s * 2 / f)
    }

    /// Advance by `dt` real seconds and render the frame. Long gaps (a wake from display sleep) are
    /// capped at half a second; the rotation, the dissolve and the pointer's rest move by that real
    /// time, the scenes by `simulatedSeconds` of it, every simulation step at or under 1/15 s.
    public func step(dt rawDT: Double) {
        let dt = clamp(rawDT.isFinite ? rawDT : 0, 0, Director.longestStep)
        let sim = simulatedSeconds(forRealSeconds: dt)
        sinceRotate += dt
        if !stay, config.advance, rotateAfter > 0, incoming == nil, sinceRotate >= rotateAfter {
            next()
        }
        if pointerPresent {
            pointerStill += dt
            if pointerStill >= Director.pointerRestSeconds {
                pointerPresent = false
                current.pointerLeft()
            }
        }
        Director.advance(current, sim)
        render(current, isColor: currentIsColor, into: frame32)
        oneBitIsStale = true

        guard let inc = incoming else { return }
        Director.advance(inc.scene, sim)
        render(inc.scene, isColor: inc.isColor, into: incomingFrame32)
        dissolveProgress += config.dissolveSeconds > 0 ? dt / config.dissolveSeconds : 1
        let p = Float(min(1, dissolveProgress))
        for i in 0..<size.count where dissolveOrder[i] < p {
            frame32[i] = incomingFrame32[i]
        }
        if dissolveProgress >= 1 {
            if inc.name != currentName { shownBefore = currentName }
            current = inc.scene
            currentName = inc.name
            currentIsColor = inc.isColor
            currentSeed = inc.seed
            if inc.arrival.movesCursor { cursor = inc.name }
            incoming = nil
            isDissolving = false
            sinceRotate = 0
            pointerPresent = false // the new scene has not met the pointer; the next move introduces it
            refreshRotation()
        }
    }

    // MARK: The pointer
    //
    // The host forwards the pointer in scene pixels and the current scene answers. The host only needs
    // to report moves, clicks and the pointer leaving: the rule that a pointer still for
    // `pointerRestSeconds` has left is kept here, on real time, and a scene hears `pointerLeft` once per
    // visit however many times it is reported.

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        pointerPresent = true
        pointerStill = 0
        current.pointerMoved(x: x, y: y)
    }

    public func pointerLeft() {
        guard pointerPresent else { return }
        pointerPresent = false
        current.pointerLeft()
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        current.pointerClicked(x: x, y: y)
    }

    /// The scene on screen (for the tests, and the web glue).
    var currentScene: any AmbientScene { current }
    /// The scene dissolving in (for the tests).
    var incomingScene: (any AmbientScene)? { incoming?.scene }

    // MARK: The web glue's doors (VX-1099; nothing on the Mac calls them)

    /// Puts a still of the frame on screen in place of the scene on screen, under the same name: the scene
    /// itself is no longer stepped or drawn, the picture stays exactly as it was, and the pointer reaches
    /// nothing. The web glue holds the picture this way while it runs the scene on unseen (`seekYear`).
    /// A pointer the scene still holds leaves it first, as at any departure (the scene comes back through
    /// `dissolve(into:)` and must not keep its stand-in for a pointer the Director has let go; VX-1099
    /// ladder round 1, F1).
    func holdPicture() {
        if colorCanvas == nil { colorCanvas = ColorCanvas(size: size) }
        if pointerPresent { current.pointerLeft() }
        current = HeldPicture(frame: frame32, size: size)
        currentIsColor = true
        pointerPresent = false
    }

    /// Dissolves into `scene` — already built, perhaps already run on — as the scene on screen afresh:
    /// the same name, the cursor where it is (a restart's arrival), by the same random pixel dissolve as
    /// any change of scene. Ignored mid-dissolve.
    func dissolve(into scene: any AmbientScene, isColor: Bool, seed: UInt64) {
        guard incoming == nil else { return }
        if isColor, colorCanvas == nil { colorCanvas = ColorCanvas(size: size) }
        incoming = Incoming(name: currentName, scene: scene, isColor: isColor, arrival: .restart, seed: seed)
        dissolveProgress = 0
        isDissolving = true
    }

    /// One scene's picture into a 32-bit frame: a 1-bit scene dithered to black and white, a colour
    /// scene copied.
    private func render(_ scene: any AmbientScene, isColor: Bool, into out: UnsafeMutableBufferPointer<UInt32>) {
        if isColor, let colorCanvas {
            colorCanvas.clear(.black)
            scene.draw(into: colorCanvas)
            colorCanvas.copy(into: out)
        } else {
            canvas.clear()
            scene.draw(into: canvas)
            canvas.dither(into32: out)
        }
    }

    /// The simulation's stepping rule: `dt` in slices of at most 1/15 s.
    public static func advance(_ scene: any AmbientScene, _ dt: Double) {
        var left = dt
        while left > 1e-9 {
            let h = min(left, 1.0 / 15)
            scene.update(dt: h)
            left -= h
        }
    }
}

/// A frame held still (`Director.holdPicture`): a colour "scene" that paints the pixels it was given and
/// does nothing else. Never registered, never named to the show.
final class HeldPicture: AmbientScene {
    static let name = "held-picture"
    static let summary = "A still of the frame that was on screen"
    static let isColor = true
    private let pixels: [UInt32]

    init(frame: UnsafeMutableBufferPointer<UInt32>, size: PixelSize) {
        pixels = Array(frame.prefix(size.count))
    }

    init(size: PixelSize, seed: UInt64) {
        pixels = [UInt32](repeating: 0xFF00_0000, count: size.count)
    }

    func update(dt: Double) {}

    func draw(into canvas: ColorCanvas) {
        let n = min(pixels.count, canvas.size.count)
        for i in 0..<n { canvas.pixels[i] = pixels[i] }
    }
}
