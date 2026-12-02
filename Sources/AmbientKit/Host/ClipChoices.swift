import Foundation

// Saving a clip (VX-1035, X2b; R-1035-6): the sizes the Clips tab offers and the choices it holds, as pure
// rules, pinned in ClipChoiceTests. The movie itself is Clip/'s (ClipPlan, MovieWriter, ClipRenderer); it is
// written by the helper (`AmbientRender --render-movie`, ClipHelper.swift), never in the show's own process.

/// The sizes offered. Each is a WHOLE multiple of the show's own picture — square, crisp pixels at the
/// screen's shape — or, for 4K, the largest whole multiple that fits 3840 × 2160. Large is the default: the
/// largest multiple up to ×4 that H.264 takes (ClipPlan clamps it), 2304 × 1492 on the Pro's 576 × 373 and
/// 1960 × 1276 on the Air's 490 × 319.
public enum ClipSize: String, CaseIterable, Sendable, Equatable {
    case small, medium, large, uhd

    public static let standard = ClipSize.large

    /// What the panel calls it.
    public var title: String {
        switch self {
        case .small: "Small"
        case .medium: "Medium"
        case .large: "Large"
        case .uhd: "4K"
        }
    }

    /// The word `bin/ambient clip --size` takes.
    public var word: String { self == .uhd ? "4k" : rawValue }

    public init?(word: String) {
        guard let size = ClipSize.allCases.first(where: { $0.word == word.lowercased() }) else { return nil }
        self = size
    }

    /// The writer's target: source × 2, × 3, × 4, or the 2160 box.
    public var target: ClipPlan.Target {
        switch self {
        case .small: .sourceTimes(2)
        case .medium: .sourceTimes(3)
        case .large: .sourceTimes(4)
        case .uhd: .uhd2160
        }
    }

    /// The movie's size for the show's picture at `sceneSize` (as the writer makes it: even sides).
    public func movieSize(sceneSize: PixelSize) -> PixelSize {
        ClipPlan(sceneSize: sceneSize, target: target).movieSize
    }
}

/// `AmbientRender --target`: `1080`, `2160` (the largest whole multiple inside that box), `xN` (exactly
/// source × N, N from 1 to 6 — the writer clamps it to what H.264 takes), or one of the panel's size words
/// (`small`, `medium`, `large`, `4k`: `bin/ambient clip --size` hands its word straight through, so the
/// words mean here exactly what they mean in the panel).
public enum ClipTarget {
    public static func parse(_ text: String) -> ClipPlan.Target? {
        if let size = ClipSize(word: text) { return size.target }
        switch text.lowercased() {
        case "1080": return .hd1080
        case "2160": return .uhd2160
        default:
            guard text.lowercased().hasPrefix("x"), let n = Int(text.dropFirst()), (1...6).contains(n) else { return nil }
            return .sourceTimes(n)
        }
    }

    /// The `--target` that asks for `plan`'s movie: the box's name for the two boxes, else the plan's own
    /// multiple (the same movie, since only a filled box is bigger than its picture).
    public static func argument(for plan: ClipPlan) -> String {
        switch plan.target {
        case .hd1080 where !plan.fillsBox: "1080"
        case .uhd2160 where !plan.fillsBox: "2160"
        default: "x\(plan.multiple)"
        }
    }
}

/// What the Clips tab holds: for the session only, never saved to her config (PROVISIONAL).
public struct ClipChoices: Equatable, Sendable {
    /// The lengths offered as buttons, in seconds; the field takes any length from 1 s to an hour.
    public static let lengths: [Double] = [15, 30, 60, 120]
    /// The frame rates offered.
    public static let frameRates = ClipPlan.frameRates

    /// The scene; nil follows the scene on screen.
    public var scene: String?
    /// The film's length in seconds (ClipPlan.secondsRange).
    public var seconds: Double = 15
    /// The speed; nil follows the show's.
    public var speed: Double?
    public var size = ClipSize.standard
    /// 30 or 60.
    public var fps = 30

    public init() {}

    /// The scene a clip would be made of now.
    public func sceneName(onScreen: String) -> String { scene ?? onScreen }

    /// The speed a clip would run at now (as the show clamps it).
    public func speed(show: Double) -> Double { AmbientConfig.clampedSpeed(speed ?? show) }

    /// The field's length: finite, from a second to an hour; nonsense changes nothing.
    public mutating func setSeconds(_ value: Double) {
        guard value.isFinite else { return }
        seconds = min(max(value, ClipPlan.secondsRange.lowerBound), ClipPlan.secondsRange.upperBound)
    }

    /// The speed buttons: one of the show's steps; the show's own speed again is "follow the show".
    public mutating func setSpeed(_ value: Double, show: Double) {
        let s = AmbientConfig.clampedSpeed(value)
        speed = s == AmbientConfig.clampedSpeed(show) ? nil : s
    }

    /// The movie these choices make of the show's picture at `sceneSize`.
    public func plan(sceneSize: PixelSize, showSpeed: Double) -> ClipPlan {
        ClipPlan(sceneSize: sceneSize, target: size.target, fps: fps, seconds: seconds, speed: speed(show: showSpeed))
    }

    // MARK: The one line saying what will be made

    /// "60 s of film showing 16 minutes of Valley".
    public static func summary(plan: ClipPlan, title: String) -> String {
        "\(filmText(plan.seconds)) of film showing \(simulatedText(plan.simulatedSeconds)) of \(title)"
    }

    /// The film's length: "15 s", "90 s", then minutes from two: "2 min", "2.5 min".
    public static func filmText(_ seconds: Double) -> String {
        seconds < 120 ? "\(tenths(seconds)) s" : "\(tenths(seconds / 60)) min"
    }

    /// The scenes' own time the film shows: seconds under a minute and a half, then minutes under an hour
    /// and a half, then hours — "45 seconds", "16 minutes", "32 hours".
    public static func simulatedText(_ seconds: Double) -> String {
        if seconds < 90 { return "\(tenths(seconds)) \(tenths(seconds) == "1" ? "second" : "seconds")" }
        if seconds < 90 * 60 { return "\(tenths(seconds / 60)) minutes" }
        return "\(tenths(seconds / 3600)) hours"
    }

    /// At most one decimal, and none when it is whole: "16", "7.5".
    static func tenths(_ x: Double) -> String {
        guard x.isFinite else { return "0" }
        return String(format: "%g", (x * 10).rounded() / 10)
    }
}
