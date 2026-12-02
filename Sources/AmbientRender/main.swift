import AmbientKit
import AppKit
import ImageIO
import QuartzCore
import UniformTypeIdentifiers

// AmbientRender — the offscreen dev aids: render colour GIFs and PNG stills, benchmark a scene, list the
// scenes and the play order, make one scene's thumbnail, draw the koi gallery. It never opens a window,
// and its own name keeps it apart from the window app (the name the wrapper and the coordinator's pre-GO
// check look for).
//
//   --render-gif out.gif | --frames dir/ | --bench | --list | --order | --thumb NAME out.png | --gallery koi.png
//   --render-movie [OUT.mp4 | DIR/]   a clip, H.264 (MovieRun.swift): needs --scene; --seconds (default
//                        15), --speed, --movie-fps 30|60 (default 30), --target 1080|2160|x1…x6|small…4k (default x4:
//                        the largest whole multiple up to ×4 that H.264 takes); OUT replaces a file there,
//                        DIR/ (or none: ~/Movies/Ambient) gets a free name; FRAME n/N and SAVED path on stdout
//   --scene NAME  --stay  --seed N  --size WxH  --scale N  --seconds S  --skip S  --every N
//   --speed N            the scenes' own time at N× (the app's rule: the minutes and the dissolve stay
//                        real time, and the scenes' wall clock runs at N× — ShowClock)
//   --config FILE        the default config (the repo's ambient.json); none = the built-in defaults
//   --user-config [FILE] layer the user's config (or FILE) over it, as the app does (never read otherwise)
//   --parent PID         (a clip) stop, leaving nothing, once PID is no longer this process's parent
//   --pointer wander     a scripted pointer roams, clicks every few seconds, rests and leaves
//   --clock HH:MM        start the scenes' wall clock at this time today (it then runs with the render)
//   --temperature TEXT   what the host would know of the weather, e.g. "54°F"

struct Options {
    var config: URL?
    var userConfig = false
    /// `--user-config FILE`: that file instead of hers.
    var userConfigFile: URL?
    var pointer = false
    var clock: Date?
    var temperature: String?
    var scene: String?
    var stay = false
    var seed: UInt64 = 1
    /// Whether `--seed` was given (a thumbnail's own default is ThumbnailPlan's).
    var seedGiven = false
    var renderGIF: URL?
    var framesDir: URL?
    var gallery: URL?
    var bench = false
    var list = false
    var order = false
    var thumb: (name: String, url: URL)?
    var speed: Double?
    var seconds = 20.0
    /// Whether `--seconds` was given (a movie's own default length is 15 s, ClipPlan's).
    var secondsGiven = false
    // A clip (MovieRun.swift).
    var renderMovie = false
    /// The movie's file, or the folder it gets a free name in; nil = ~/Movies/Ambient.
    var movieOut: URL?
    var movieFPS: Int?
    var target: ClipPlan.Target?
    var parent: Int32?
    var skip = 0.0
    var every = 1
    var size: PixelSize?
    var scale = 2

    /// The longest `--seconds` or `--skip`: a day. Beyond it a render is a mistake, and an unbounded one
    /// traps (the frame count overflows) or never ends (`--skip inf`).
    static let longestSeconds = 86_400.0

    static func parse(_ args: [String]) -> Options {
        var o = Options()
        var i = 1
        func value() -> String {
            i += 1
            guard i < args.count else { fail("\(args[i - 1]) needs a value") }
            return args[i]
        }
        /// A value that may be left out: the next argument, unless there is none or it is a flag.
        func optionalValue() -> String? {
            guard i + 1 < args.count, !args[i + 1].hasPrefix("--") else { return nil }
            i += 1
            return args[i]
        }
        /// `--seconds` and `--skip`: finite, not negative, at most a day, else the one refusal.
        func seconds() -> Double {
            let flag = args[i]
            guard let s = Double(value()), s.isFinite, s >= 0, s <= longestSeconds else {
                fail("\(flag) wants a number of seconds, from 0 to 86400 (a day)")
            }
            return s
        }
        while i < args.count {
            switch args[i] {
            case "--config": o.config = URL(fileURLWithPath: value())
            case "--user-config":
                o.userConfig = true
                o.userConfigFile = optionalValue().map { URL(fileURLWithPath: $0) }
            case "--render-movie":
                o.renderMovie = true
                o.movieOut = optionalValue().map { URL(fileURLWithPath: $0) }
            case "--movie-fps":
                guard let n = Int(value()), ClipPlan.frameRates.contains(n) else { fail("--movie-fps wants 30 or 60") }
                o.movieFPS = n
            case "--target":
                guard let t = ClipTarget.parse(value()) else { fail("--target wants 1080, 2160, x1 to x6 (a whole multiple of the scene), or small, medium, large or 4k") }
                o.target = t
            case "--parent":
                guard let p = Int32(value()), p > 0 else { fail("--parent wants a process id") }
                o.parent = p
            case "--pointer":
                guard value() == "wander" else { fail("--pointer wants: wander") }
                o.pointer = true
            case "--clock":
                let p = value().split(separator: ":").compactMap { Int($0) }
                guard p.count == 2, (0..<24).contains(p[0]), (0..<60).contains(p[1]),
                      let at = Calendar.current.date(bySettingHour: p[0], minute: p[1], second: 0, of: Date())
                else { fail("--clock wants HH:MM") }
                o.clock = at
            case "--temperature": o.temperature = value()
            case "--scene": o.scene = value()
            case "--stay": o.stay = true
            case "--seed":
                o.seed = UInt64(value()) ?? 1
                o.seedGiven = true
            case "--render-gif": o.renderGIF = URL(fileURLWithPath: value())
            case "--frames": o.framesDir = URL(fileURLWithPath: value(), isDirectory: true)
            case "--gallery": o.gallery = URL(fileURLWithPath: value())
            case "--bench": o.bench = true
            case "--list": o.list = true
            case "--order": o.order = true
            case "--thumb":
                let name = value()
                o.thumb = (name, URL(fileURLWithPath: value()))
            case "--speed":
                guard let v = Double(value()), v.isFinite, v > 0 else { fail("--speed wants a number above 0 (it is clamped to 0.25…32)") }
                o.speed = v
            case "--seconds":
                o.seconds = seconds()
                o.secondsGiven = true
            case "--skip": o.skip = seconds()
            case "--every": o.every = max(1, Int(value()) ?? 1)
            case "--gif-scale", "--scale": o.scale = max(1, Int(value()) ?? 2)
            case "--size":
                let p = value().split(separator: "x").compactMap { Int($0) }
                guard p.count == 2, p[0] >= 1, p[1] >= 1 else { fail("--size wants WxH") }
                o.size = PixelSize(width: p[0], height: p[1])
            default: fail("unknown argument \(args[i])")
            }
            i += 1
        }
        return o
    }
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("AmbientRender: \(message)\n".utf8))
    exit(2)
}

func writePNG(_ img: CGImage, to url: URL) {
    guard let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(d, img, nil)
    CGImageDestinationFinalize(d)
}

/// This Mac's built-in screen, in points (the first screen when none is built in; the Pro's when there is
/// no screen at all).
@MainActor
func builtInScreenSize() -> CGSize {
    let builtIn = NSScreen.screens.first { s in
        guard let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
        return CGDisplayIsBuiltin(CGDirectDisplayID(n.uint32Value)) != 0
    }
    return (builtIn ?? NSScreen.screens.first)?.frame.size ?? CGSize(width: 1728, height: 1117)
}

/// The size the window app would use on this Mac's built-in screen (the app's own rule, ShowGeometry).
@MainActor
func defaultSceneSize(_ config: AmbientConfig) -> PixelSize {
    let screen = builtInScreenSize()
    return ShowGeometry.sceneSize(screenWidth: screen.width, screenHeight: screen.height, pixelScale: config.pixelScale)
}

let o = Options.parse(CommandLine.arguments)
var config: AmbientConfig
if o.userConfig {
    let loaded = AmbientConfig.load(default: o.config, user: o.userConfigFile ?? AmbientConfig.userConfigURL)
    config = loaded.config
    for problem in loaded.problems { FileHandle.standardError.write(Data("AmbientRender: \(problem)\n".utf8)) }
} else {
    let (loaded, problem) = AmbientConfig.load(o.config)
    config = loaded
    if let problem { FileHandle.standardError.write(Data("AmbientRender: \(problem)\n".utf8)) }
}

if let speed = o.speed { config.speed = AmbientConfig.clampedSpeed(speed) }

/// "10 min", "2.5 min", "stays".
func minutesText(_ m: Double) -> String {
    m > 0 ? String(format: "%g min", m) : "stays"
}

if o.list {
    for (type, entry) in zip(SceneRegistry.all, config.roster) {
        let kind = type.isColor ? "colour" : "1-bit"
        let weight = entry.weight > 0 ? String(format: "weight %g", entry.weight) : "off"
        print("\(type.name)\t\(kind)\t\(weight)\t\(minutesText(config.minutes(for: type.name)))\t\(type.summary)")
    }
    exit(0)
}

// The play order as the show resolves it: position, name, group, on or off, title.
if o.order {
    let on = Set(config.playable.map(\.name))
    for (i, name) in config.playOrder.enumerated() {
        guard let type = SceneRegistry.type(named: name) else { continue }
        print("\(i + 1)\t\(name)\t\(type.group.title)\t\(on.contains(name) ? "on" : "off")\t\(type.title)")
    }
    exit(0)
}

let size = o.size ?? defaultSceneSize(config)
AmbientEnvironment.shared.temperatureText = o.temperature

// One scene's thumbnail, exactly as the browser makes it (Thumbnail.render, ThumbnailPlan): by default at
// the browser's own size on this screen (the largest pixel size's picture), its seed and its forty
// seconds; --size, --seed and --seconds say otherwise. Drawn once.
if let thumb = o.thumb {
    guard let type = SceneRegistry.type(named: thumb.name) else { fail("--thumb: no scene named \(thumb.name) (see --list)") }
    if let at = o.clock { AmbientEnvironment.shared.now = at }
    let screen = builtInScreenSize()
    let thumbSize = o.size ?? ThumbnailPlan.size(screenWidth: screen.width, screenHeight: screen.height)
    let seed = o.seedGiven ? o.seed : ThumbnailPlan.seed
    let seconds = o.secondsGiven ? o.seconds : ThumbnailPlan.seconds
    var pixels = Thumbnail.render(type: type, size: thumbSize, seed: seed, seconds: seconds)
    let img = pixels.withUnsafeMutableBufferPointer { FrameImage.rgb($0, size: thumbSize, scale: o.scale) }
    guard let img else { fail("--thumb: could not make the image") }
    writePNG(img, to: thumb.url)
    print("wrote \(thumb.url.path) scene=\(thumb.name) size=\(thumbSize.width)x\(thumbSize.height) seed=\(seed) seconds=\(String(format: "%g", seconds))")
    exit(0)
}

if let url = o.gallery {
    let canvas = Canvas(size: size)
    KoiPond.gallery(into: canvas)
    let frame = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
    canvas.dither(into: frame)
    if let img = FrameImage.gray(frame, size: size, scale: o.scale) { writePNG(img, to: url) }
    frame.deallocate()
    print("wrote \(url.path)")
    exit(0)
}

guard o.bench || o.renderGIF != nil || o.framesDir != nil || o.renderMovie else {
    fail("nothing to do: --render-movie [PATH], --render-gif PATH, --frames DIR, --bench, --gallery PATH, --thumb NAME PATH, --order or --list")
}

// A clip: its plan, and its Director at the clip's speed with the frame rate at the movie's, so one movie
// frame is one ordinary step of the show's own rule (ClipHelper.config). It stays on its scene.
let moviePlan = o.renderMovie ? MovieRun.plan(o, size: size, speed: config.speed) : nil
if let moviePlan { config = ClipHelper.config(config, for: moviePlan) }

let director = Director(size: size, config: config, seed: o.seed, start: o.scene, stay: o.stay || moviePlan != nil)
let dt = 1 / config.fps
var wander = o.pointer ? WanderPointer(size: size, seed: o.seed) : nil
// The true time runs with the render's own time, from now or from --clock; the scenes' wall clock runs
// beside it by the app's rule at --speed (ShowClock; at 1× they are the same).
var clock = o.clock ?? Date()
var showClock = ShowClock()

@MainActor func advance(_ h: Double) {
    AmbientEnvironment.shared.realNow = clock
    AmbientEnvironment.shared.now = showClock.now(real: clock)
    clock += h
    showClock.advance(realSeconds: h, speed: director.speed, fps: director.config.fps)
    wander?.drive(director, dt: h)
    director.step(dt: h)
}

// Skipped as the show would have played it: a frame at a time.
var skipped = 0.0
while skipped < o.skip {
    let h = min(dt, o.skip - skipped)
    advance(h)
    skipped += h
}

if let moviePlan {
    MovieRun.render(moviePlan, o, director: director, advance: advance)
}

let frames = Int(o.seconds * config.fps)

if o.bench {
    let t0 = CACurrentMediaTime()
    for _ in 0..<frames { advance(dt) }
    let per = (CACurrentMediaTime() - t0) / Double(max(1, frames))
    print(String(format: "bench: scene=%@ size=%dx%d frames=%d speed=%g  %.3f ms/frame  ≈ %.2f%% of one core at %.0f fps (a tight loop on a fast core; on screen the same work runs slower-clocked)",
                 director.currentName, size.width, size.height, frames, director.speed, per * 1000, per * config.fps * 100, config.fps))
    // The simulation alone (plan §5, "Speed"): the same scene, seed and pointer, built apart, skipped
    // the same way, then `update` timed by itself in the Director's largest slice, 1/15 s — the call a
    // sped-up show makes many times a frame.
    if let type = SceneRegistry.type(named: director.currentName) {
        let scene = type.init(size: size, seed: o.seed)
        var hand = o.pointer ? WanderPointer(size: size, seed: o.seed) : nil
        let slice = 1.0 / 15
        func drive(_ h: Double) {
            hand?.advance(dt: h) { event in
                switch event {
                case let .moved(x, y): scene.pointerMoved(x: x, y: y)
                case let .clicked(x, y): scene.pointerClicked(x: x, y: y)
                case .left: scene.pointerLeft()
                }
            }
        }
        var warm = 0.0
        while warm < o.skip {
            let h = min(slice, o.skip - warm)
            drive(h)
            scene.update(dt: h)
            warm += h
        }
        let calls = max(1, Int(o.seconds / slice))
        var spent = 0.0
        for _ in 0..<calls {
            drive(slice)
            let u0 = CACurrentMediaTime()
            scene.update(dt: slice)
            spent += CACurrentMediaTime() - u0
        }
        print(String(format: "bench: scene=%@ update alone: calls=%d  %.4f ms/update (1/15 s a call; at %g× the show makes about %.0f a frame)",
                     director.currentName, calls, spent / Double(calls) * 1000, director.speed,
                     (director.simulatedSeconds(forRealSeconds: dt) / slice).rounded(.up)))
    }
    exit(0)
}

var gif: CGImageDestination?
let kept = (frames + o.every - 1) / o.every
if let url = o.renderGIF {
    gif = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, kept, nil)
    if let gif {
        CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    }
}
if let dir = o.framesDir { try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) }
let delay = Double(o.every) / config.fps
for f in 0..<frames {
    advance(dt)
    guard f % o.every == 0, let img = FrameImage.rgb(director.frame32, size: size, scale: o.scale) else { continue }
    if let gif {
        CGImageDestinationAddImage(gif, img, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
    }
    if let dir = o.framesDir { writePNG(img, to: dir.appendingPathComponent(String(format: "frame-%05d.png", f))) }
}
if let gif, !CGImageDestinationFinalize(gif) { fail("could not write the GIF") }
print("rendered scene=\(director.currentName) size=\(size.width)x\(size.height) frames=\(kept) seed=\(o.seed)\(o.pointer ? " pointer=wander" : "")")
