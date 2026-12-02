import Foundation

// What the host knows and a scene may show (plan §3.1): the wall clock and, when the host has one, the
// local temperature. One shared instance; the host writes it, scenes read it while drawing. Since
// VX-1035 there are two clocks: `now`, the scenes' clock, which runs at the show's speed (ShowClock),
// and `realNow`, always the true time (the city's billboard shows it).

public final class AmbientEnvironment: @unchecked Sendable {
    public static let shared = AmbientEnvironment()

    private let lock = NSLock()
    private var pinnedNow: Date?
    private var pinnedReal: Date?
    private var show = ShowClock()
    private var temperature: String?
    private var pinnedZone: TimeZone?
    private var pinnedTwelveHour: Bool?

    public init() {}

    /// The scenes' wall clock: the true time plus the show clock's offset — so at speed 1 it is the true
    /// time, and at another speed a scene that follows the time of day passes through its day that much
    /// faster (`ShowClock`). A set value stays (a render or a test pins it) until `followWallClock()`.
    /// Pinning `now` alone pins both clocks; pin `realNow` as well only where the two differ (a
    /// sped-up render).
    public var now: Date {
        get { lock.withLock { pinnedNow ?? (pinnedReal ?? Date()).addingTimeInterval(show.offset) } }
        set { lock.withLock { pinnedNow = newValue } }
    }

    /// The true time, whatever the speed: what a clock face shows. A set value stays until
    /// `followWallClock()`; with only `now` pinned, it is that.
    public var realNow: Date {
        get { lock.withLock { pinnedReal ?? pinnedNow ?? Date() } }
        set { lock.withLock { pinnedReal = newValue } }
    }

    /// The show clock as it stands (its offset, its ease back).
    public var showClock: ShowClock { lock.withLock { show } }

    /// THE HOST'S ONE CALL PER FRAME, beside `director.step(dt:)` with the same real seconds:
    /// `AmbientEnvironment.shared.advanceShowClock(realSeconds: dt, speed: director.speed, fps: director.config.fps)`.
    public func advanceShowClock(realSeconds dt: Double, speed: Double, fps: Double) {
        lock.withLock { show.advance(realSeconds: dt, speed: speed, fps: fps) }
    }

    /// The zone a scene reads the local hour in: the Mac's own (`TimeZone.current`) unless a host sets
    /// one with `setTimeZone(_:)` — the web page sets the visitor's (VX-1099).
    public var timeZone: TimeZone {
        lock.withLock { pinnedZone } ?? TimeZone.current
    }

    /// The one door to the zone `timeZone` reads: a zone, or nil to follow `TimeZone.current` again.
    public func setTimeZone(_ zone: TimeZone?) {
        lock.withLock { pinnedZone = zone }
    }

    /// Whether a clock face says 12-hour time: the Mac's locale unless a host sets it (the web page sets
    /// the visitor's, VX-1099; nil follows the locale again).
    public var twelveHourClock: Bool {
        if let set = lock.withLock({ pinnedTwelveHour }) { return set }
        let hc = Locale.current.hourCycle
        return hc == .oneToTwelve || hc == .zeroToEleven
    }

    /// Sets (or, with nil, clears) what `twelveHourClock` says.
    public func setTwelveHourClock(_ twelve: Bool?) {
        lock.withLock { pinnedTwelveHour = twelve }
    }

    /// For example "54°F"; nil = unknown, and a scene then shows the time alone.
    public var temperatureText: String? {
        get { lock.withLock { temperature } }
        set { lock.withLock { temperature = newValue } }
    }

    /// A box of the picture, in the scene's pixels (y down), that a scene keeps what the eye rests on clear
    /// of WHEN IT IS BUILT: the web page's title over the show (VX-1100; the city keeps its billboard out
    /// from under it). Read only as a scene is made; it never moves anything already on screen. nil — the
    /// Mac, always — keeps nothing clear, and a scene is exactly as it was.
    public var keepClear: SceneBox? {
        get { lock.withLock { pinnedKeepClear } }
        set { lock.withLock { pinnedKeepClear = newValue } }
    }
    private var pinnedKeepClear: SceneBox?

    /// Lets `now` and `realNow` follow the real clock again after they were set (the show clock's
    /// offset still applies to `now`).
    public func followWallClock() {
        lock.withLock {
            pinnedNow = nil
            pinnedReal = nil
        }
    }
}

/// A box in a scene's own pixels, y down (`AmbientEnvironment.keepClear`).
public struct SceneBox: Equatable, Sendable {
    public var x: Double, y: Double, width: Double, height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }

    /// A box with numbers in it and some area; anything else keeps nothing clear (nil).
    public static func valid(x: Double, y: Double, width: Double, height: Double) -> SceneBox? {
        guard x.isFinite, y.isFinite, width.isFinite, height.isFinite, width > 0, height > 0 else { return nil }
        return SceneBox(x: x, y: y, width: width, height: height)
    }
}

/// The scenes' clock at the show's speed (notes/vx-1035-plan.md §3), as a pure rule: how far the scenes'
/// wall clock runs ahead of (or behind) the true time. At speed 1 the offset is 0 and the scenes see
/// the true time. At any other speed the scenes' clock moves on each frame exactly as far as the scenes
/// do — the Director's own rule, `Director.simulatedSeconds`: `dt × speed`, capped at `speed × 2 / fps`
/// on a slow frame (ladder round 1, n1: the clock used to run on uncapped while the simulation was
/// capped) — so the offset grows by that less `dt`, `(speed − 1) × dt` on every ordinary frame, and the
/// days of a scene that follows the time of day pass that much faster too. Back at speed 1 the offset
/// eases to zero over `easeSeconds`, the short way round the day: first it drops whole days (the time of
/// day stays as it is), so it never winds back more than twelve hours, then it glides there with a
/// smoothstep (no jolt as the ease starts or ends).
///
/// The host feeds it once a frame, beside the Director, with the same real seconds:
///
///     AmbientEnvironment.shared.advanceShowClock(realSeconds: dt, speed: director.speed, fps: director.config.fps)
///     director.step(dt: dt)
///
/// and `AmbientEnvironment.now` reads `realNow + offset`. AmbientRender's `--speed` runs the same rule.
public struct ShowClock: Sendable, Equatable {
    /// How long the ease back to the true time takes, in real seconds.
    public static let easeSeconds = 10.0
    public static let day = 86_400.0

    /// Seconds the scenes' clock runs ahead of the true time (negative: behind).
    public private(set) var offset = 0.0
    /// While easing back: the offset the ease started from (after the whole days were dropped) and the
    /// real seconds it has run.
    public var ease: (from: Double, elapsed: Double)? { easeFrom.map { ($0, easeElapsed) } }
    private var easeFrom: Double?
    private var easeElapsed = 0.0

    public init() {}

    /// One frame: `dt` real seconds at `speed` (as `AmbientConfig.clampedSpeed` reads it) and the show's
    /// frame rate `fps` (which sets the slow frame's cap). A dt that is not a number or below zero is
    /// nothing; one beyond a day counts as a day. At 1× the scenes' clock is the true time, however long
    /// a frame took.
    public mutating func advance(realSeconds dt: Double, speed: Double, fps: Double) {
        let dt = dt.isFinite ? clamp(dt, 0, Self.day) : 0
        let speed = AmbientConfig.clampedSpeed(speed)
        if speed != 1 {
            easeFrom = nil
            easeElapsed = 0
            // The true time moves `dt`; the scenes' clock as far as the scenes this frame.
            offset += Director.simulatedSeconds(forRealSeconds: dt, speed: speed, fps: fps) - dt
            return
        }
        guard offset != 0 else { return }
        if easeFrom == nil {
            easeFrom = Self.shortWay(offset)
            easeElapsed = 0
        }
        easeElapsed += dt
        let t = min(1, easeElapsed / Self.easeSeconds)
        offset = (easeFrom ?? 0) * (1 - t * t * (3 - 2 * t))
        if t >= 1 {
            offset = 0
            easeFrom = nil
            easeElapsed = 0
        }
    }

    /// The scenes' clock for this true time.
    public func now(real: Date) -> Date { real.addingTimeInterval(offset) }

    /// The same time of day the shortest way from zero: whole days dropped, into −12 h … +12 h.
    public static func shortWay(_ offset: Double) -> Double {
        offset - day * (offset / day).rounded()
    }
}
