import Foundation

// The clip's plan (VX-1035, X1): every number a movie needs, decided once, purely, from what was asked —
// the scene's size, a target, the frames a second, the length and the speed. Pinned in ClipTests. The
// writer (`MovieWriter`) and the driver (`ClipRenderer`) only follow it. MovieWriter.swift's header says
// the road that uses the three (the helper: ClipHelper, MovieRun).

public struct ClipPlan: Sendable, Equatable {
    /// How big the movie may be.
    public enum Target: Sendable, Equatable, CustomStringConvertible {
        /// The largest WHOLE multiple of the scene that fits inside this box (at least 1×).
        case box(width: Int, height: Int)
        /// Exactly this multiple ("source × N").
        case sourceTimes(Int)

        /// 1920 × 1080, the default.
        public static let hd1080 = Target.box(width: 1920, height: 1080)
        /// 3840 × 2160.
        public static let uhd2160 = Target.box(width: 3840, height: 2160)

        public var description: String {
            switch self {
            case let .box(w, h): "\(w) × \(h)"
            case let .sourceTimes(n): "source × \(n)"
            }
        }
    }

    // MARK: The rules' bounds

    /// A clip is at least a second and at most an hour.
    public static let secondsRange: ClosedRange<Double> = 1...3600
    /// The speeds the show itself allows (the config's `speed`, VX-1035 §3): ½× steps down to ¼×, up to 32×.
    public static let speedRange: ClosedRange<Double> = 0.25...32
    /// The two frame rates offered.
    public static let frameRates = [30, 60]
    /// H.264's largest frame at the levels every player takes (Level 5.1/5.2: 36,864 macroblocks of
    /// 16 × 16, which is 4096 × 2304), and no side over 4096.
    public static let largestMacroblocks = 36_864
    public static let largestSide = 4096

    // MARK: What was asked, as clamped

    public let sceneSize: PixelSize
    public let target: Target
    /// True: the movie is the whole box, the picture centred on black (for a feed that wants exactly
    /// 16:9). False (the default): the movie is the picture itself — the screen's shape. No road uses it
    /// yet: the Clips tab, `bin/ambient clip` and `--render-movie` all make the picture's own shape.
    public let fillsBox: Bool
    /// 30 or 60.
    public let fps: Int
    /// The movie's length in seconds (real, played-back seconds).
    public let seconds: Double
    /// How many times faster than real the scenes' own time runs in the movie.
    public let speed: Double

    // MARK: What follows

    /// Each scene pixel becomes `multiple × multiple` movie pixels: square, crisp, never stretched.
    public let multiple: Int
    /// The scene at `multiple`.
    public let pictureSize: PixelSize
    /// The movie: even in both directions (H.264's 4:2:0 colour needs it), at least the picture.
    public let movieSize: PixelSize
    /// Where the picture's top-left corner sits in the movie: centred, rounded down to an EVEN pixel so
    /// the encoder's 2 × 2 colour blocks line up with the picture's pixel blocks (with an even multiple,
    /// a colour edge never smears across a column). The rest is black.
    public let pictureX: Int
    public let pictureY: Int
    /// The movie's frames: `seconds × fps`, rounded, at least one.
    public let frameCount: Int
    /// The H.264 average bit rate, in bits a second (`bitRate(movie:fps:)`).
    public let bitsPerSecond: Int
    /// What was clamped, one plain sentence each ("The length 0 s was raised to 1 s."). Empty when
    /// everything was taken as asked.
    public let adjustments: [String]

    /// The real seconds between two movie frames.
    public var realSecondsPerFrame: Double { 1 / Double(fps) }
    /// The SIMULATED seconds each movie frame advances the show: `speed / fps`.
    public var simulatedSecondsPerFrame: Double { speed / Double(fps) }
    /// The simulated time the whole movie covers.
    public var simulatedSeconds: Double { Double(frameCount) * simulatedSecondsPerFrame }

    public init(sceneSize: PixelSize, target: Target = .hd1080, fillsBox: Bool = false, fps: Int = 30,
                seconds: Double = 15, speed: Double = 1) {
        var notes: [String] = []
        self.sceneSize = sceneSize

        // Frames a second: 30 or 60, the nearer (a tie or nonsense goes to 30).
        let rate = fps > 45 ? 60 : 30
        if rate != fps { notes.append("The frame rate \(fps) was taken as \(rate) (30 or 60 are offered).") }
        self.fps = rate

        // Length.
        let r = ClipPlan.secondsRange
        let length: Double
        if seconds.isNaN { length = r.lowerBound; notes.append("The length was not a number; \(Self.text(length)) s was used.") }
        else if seconds < r.lowerBound { length = r.lowerBound; notes.append("The length \(Self.text(seconds)) s was raised to \(Self.text(length)) s.") }
        else if seconds > r.upperBound { length = r.upperBound; notes.append("The length \(Self.text(seconds)) s was cut to an hour.") }
        else { length = seconds }
        self.seconds = length

        // Speed: nonsense (not a number, zero, backwards) is 1×; otherwise clamped to the show's range.
        let s = ClipPlan.speedRange
        let pace: Double
        if !speed.isFinite || speed <= 0 {
            pace = speed == .infinity ? s.upperBound : 1
            notes.append("The speed \(Self.text(speed))× was taken as \(Self.text(pace))×.")
        } else if speed < s.lowerBound { pace = s.lowerBound; notes.append("The speed \(Self.text(speed))× was raised to ¼×.") }
        else if speed > s.upperBound { pace = s.upperBound; notes.append("The speed \(Self.text(speed))× was cut to 32×.") }
        else { pace = speed }
        self.speed = pace

        // The target, and the multiple it allows.
        var target = target
        var wanted: Int
        switch target {
        case var .box(bw, bh):
            if bw < 1 || bh < 1 {
                notes.append("The box \(bw) × \(bh) is empty; 1920 × 1080 was used.")
                (bw, bh) = (1920, 1080)
            } else if !ClipPlan.fits(width: bw, height: bh) {
                notes.append("The box \(bw) × \(bh) is beyond what H.264 takes here; 3840 × 2160 was used.")
                (bw, bh) = (3840, 2160)
            }
            target = .box(width: bw, height: bh)
            wanted = min(bw / sceneSize.width, bh / sceneSize.height)
            if wanted < 1 {
                notes.append("The scene (\(sceneSize.width) × \(sceneSize.height)) is larger than the box; it is drawn at 1×.")
                wanted = 1
            }
        case let .sourceTimes(n):
            wanted = n
            if n < 1 { notes.append("The multiple \(n) was raised to 1."); wanted = 1; target = .sourceTimes(1) }
        }
        var m = wanted
        while m > 1, !ClipPlan.fits(width: Self.even(sceneSize.width * m), height: Self.even(sceneSize.height * m)) { m -= 1 }
        if m != wanted {
            notes.append("Source × \(wanted) is beyond what H.264 takes here; source × \(m) was used.")
            if case .sourceTimes = target { target = .sourceTimes(m) }
        }
        self.target = target
        var isBox = false
        if case .box = target { isBox = true }
        self.fillsBox = fillsBox && isBox
        if fillsBox, !isBox { notes.append("Filling the box needs a box target; the movie is the picture's shape.") }
        multiple = m

        let picture = PixelSize(width: sceneSize.width * m, height: sceneSize.height * m)
        pictureSize = picture
        var mw = picture.width, mh = picture.height
        if self.fillsBox, case let .box(bw, bh) = target { mw = max(mw, bw); mh = max(mh, bh) }
        movieSize = PixelSize(width: Self.even(mw), height: Self.even(mh))
        pictureX = ((movieSize.width - picture.width) / 2) & ~1
        pictureY = ((movieSize.height - picture.height) / 2) & ~1

        frameCount = max(1, Int((length * Double(rate)).rounded()))
        bitsPerSecond = ClipPlan.bitRate(movie: movieSize, fps: rate)
        adjustments = notes
    }

    /// The bit rate: about 0.2 bits a pixel a frame at 30 fps and 0.15 at 60 (more frames, more alike),
    /// rounded to half a megabit, never under 8 Mbit/s nor over 80. Pixel art at a whole multiple is
    /// mostly flat areas and hard edges: cheap to code exactly, and ugly the moment an encoder starves
    /// (ringing on every edge, colour bleeding across a block). So the rate sits ABOVE the usual upload
    /// guidance for camera video of the same size (YouTube asks 8 Mbit/s for 1080p30, 12 for 1080p60,
    /// 35–45 for 2160p30) where the picture is small, and at it where the picture is large — the floor
    /// keeps a small movie spotless, the ceiling keeps an hour of 4K a file a feed still takes.
    public static func bitRate(movie: PixelSize, fps: Int) -> Int {
        let bitsPerPixel = fps > 45 ? 0.15 : 0.2
        let raw = Double(movie.count) * Double(fps) * bitsPerPixel
        let halfMegabits = (raw / 500_000).rounded()
        return Int(min(max(halfMegabits * 500_000, 8_000_000), 80_000_000))
    }

    /// Whether H.264 takes a frame this size here (`largestMacroblocks`, `largestSide`).
    public static func fits(width: Int, height: Int) -> Bool {
        guard width >= 1, height >= 1, width <= largestSide, height <= largestSide else { return false }
        return ((width + 15) / 16) * ((height + 15) / 16) <= largestMacroblocks
    }

    static func even(_ n: Int) -> Int { n + (n & 1) }

    static func text(_ d: Double) -> String {
        guard d.isFinite else { return d.isNaN ? "NaN" : (d > 0 ? "∞" : "−∞") }
        return String(format: "%g", d)
    }
}
