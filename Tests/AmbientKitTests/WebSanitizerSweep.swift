import Foundation
import Testing
@testable import AmbientKit

// VX-1100, R-U4-3 — every scene the web carries, through the glue's `WebShow` (so the Director's scene changes
// are in play), as the page drives it: 30 steps a second (the site's fps), a moving, clicking pointer, bursts
// of clicks in one place, a season turned, a restart, `go` the moment a dissolve lands, and a show remade at a
// new size mid-dissolve. Built for AddressSanitizer, which stops the process at the first bad memory access
// with its stack: the city's short-height fault was a raw-pointer write past the canvas that nothing else saw
// (her note 5's other road). Off unless AMBIENT_ASAN_SWEEP names its parts ("all", or any of
// scenes,changes,rain,rebuild,boxes,canary; "boxes" is the city with the page's title box where its billboard
// stands at the picture's top, ladder round 1's R-RV-1):
//
//   AMBIENT_ASAN_SWEEP=all swift test -c release --sanitize=address --scratch-path <dir> \
//       --filter webScenesUnderTheSanitizer
//
// It asserts that every case runs to its end (and that rain → the sand garden settles); it prints each case as
// it starts, so a stop names it. The body runs on a thread of its own: on Swift Testing's pool threads (made
// by the kernel's work queue, not pthread_create) the sanitizer knows no thread and prints no stack.
// The canary part is the city where U4's fault was (64 … 67 rows, high summer at 1 PM): clean on the fixed
// code, and with the shimmer's band let run past the picture again it stops under the sanitizer — the proof
// that this build sees that class of fault.

@Suite struct WebSanitizerSweep {
    static let parts: Set<String>? = ProcessInfo.processInfo.environment["AMBIENT_ASAN_SWEEP"].map {
        $0 == "all" ? ["scenes", "changes", "rain", "rebuild", "boxes", "canary"] : Set($0.split(separator: ",").map(String.init))
    }
    /// The page's order (the site's `src/data/playground.json`).
    static let pageOrder = ["planets", "koi-color", "koi-ripple", "jellyfish", "reef", "tea-garden", "bonsai", "valley",
                            "high-country", "city", "starlings", "fireflies", "night-sky", "rain", "sand-garden"]
    /// The page's rate (`playground.json`'s fps), and a second of it.
    static let fps = 30.0, second = 30
    static let dt = 1.0 / fps
    static let unix = 1_795_825_800.0, utcOffset = -28_800

    /// A driven show: the clock moved by the steps (as the comparison harness moves it), the harness's
    /// scripted pointer, bursts of clicks in one place, a season turned at `seekAt`.
    final class Driver {
        let engine = WebEngine()
        var show: WebShow
        var k = 0
        let unix: Double, utcOffset: Int
        let runs = [WebHarness.Spec.Run(step: 400, x: 330, y: 400, count: 12, every: 1),
                    WebHarness.Spec.Run(step: 1000, x: 700, y: 300, count: 12, every: 3)]
        init?(scene: String, size: PixelSize, seed: UInt64, unix: Double = WebSanitizerSweep.unix,
              utcOffset: Int = WebSanitizerSweep.utcOffset, keepClear: SceneBox? = nil) {
            self.unix = unix
            self.utcOffset = utcOffset
            engine.setClock(unixSeconds: unix, utcOffsetSeconds: utcOffset, follows: false)
            engine.twelveHour = true
            guard let s = WebShow(scene: scene, size: size, seed: seed, fps: WebSanitizerSweep.fps, keepClear: keepClear,
                                  engine: engine) else { return nil }
            show = s
        }
        func step(_ n: Int = 1, seekAt: Int? = nil, phase: Double = 0.82) {
            for _ in 0..<n {
                k += 1
                engine.setClock(unixSeconds: unix + Double(k - 1) * WebSanitizerSweep.dt, utcOffsetSeconds: utcOffset, follows: false)
                let w = show.size.width, h = show.size.height
                for e in WebHarness.pointerEvents(step: k, width: w, height: h) + WebHarness.runClicks(step: k % 1200, width: w, height: h, runs: runs) {
                    switch e {
                    case let .moved(x, y): show.pointerMoved(x: x, y: y)
                    case let .clicked(x, y): show.pointerClicked(x: x, y: y)
                    case .left: show.pointerLeft()
                    }
                }
                if k == seekAt { show.seekYear(phase) }
                show.step(dt: WebSanitizerSweep.dt)
            }
        }
        /// Steps until the dissolve has landed (at most `limit`); how many it took.
        @discardableResult func untilLanded(limit: Int = 20 * WebSanitizerSweep.second) -> Int {
            var n = 0
            while show.dissolving, n < limit { step(); n += 1 }
            return n
        }
        /// The page's rebuild at a new size: the new show made on the scene on screen and stepped once while
        /// the old still stands, then the old let go.
        func rebuild(_ size: PixelSize, seed: UInt64) {
            guard let fresh = WebShow(scene: show.sceneName, size: size, seed: seed, fps: WebSanitizerSweep.fps, engine: engine) else { return }
            fresh.step(dt: WebSanitizerSweep.dt)
            show = fresh
        }
    }

    /// Each case as it starts; also appended to AMBIENT_ASAN_LOG when it names a file (a debug build's test
    /// output can be held back until the run ends).
    static func log(_ s: String) {
        print("asan-sweep: \(s)")
        fflush(stdout)
        if let path = ProcessInfo.processInfo.environment["AMBIENT_ASAN_LOG"], let f = FileHandle(forWritingAtPath: path) {
            f.seekToEndOfFile()
            f.write(Data("asan-sweep: \(s)\n".utf8))
            try? f.close()
        }
    }

    /// The sweep itself: the cases run, and what went wrong (recorded by the test once it is back).
    static func sweep(_ parts: Set<String>) -> (cases: Int, problems: [String]) {
        let S = WebSanitizerSweep.second
        var cases = 0, problems: [String] = []
        if parts.contains("scenes") {
            // Every scene, five sizes (laptop, a smaller laptop, two phones upright, one sideways), seeds 1 … 3,
            // two simulated minutes: the pointer, the bursts, a season turned at one minute, a restart at 92 s.
            let sizes = [PixelSize(width: 576, height: 373), PixelSize(width: 480, height: 300), PixelSize(width: 293, height: 633),
                         PixelSize(width: 250, height: 445), PixelSize(width: 282, height: 130)]
            for scene in WebScenes.all.map(\.name) {
                for size in sizes {
                    for seed in UInt64(1)...3 {
                        log("scenes \(scene) \(size.width)x\(size.height) seed \(seed)")
                        guard let d = Driver(scene: scene, size: size, seed: seed) else { problems.append("refused \(scene)"); continue }
                        let phase = [0.12, 0.30, 0.60, 0.82][Int(seed) % 4]
                        d.step(92 * S, seekAt: 60 * S, phase: phase)
                        d.show.restart()
                        d.step(28 * S)
                        cases += 1
                    }
                }
            }
        }
        if parts.contains("changes") {
            // Every scene into the next in the page's order, by `go`, the next `go` the moment the dissolve
            // lands; twice round, at a laptop's and a phone's size, seeds 1 … 3.
            for size in [PixelSize(width: 576, height: 373), PixelSize(width: 293, height: 633)] {
                for seed in UInt64(1)...3 {
                    log("changes \(size.width)x\(size.height) seed \(seed)")
                    guard let d = Driver(scene: "planets", size: size, seed: seed) else { continue }
                    d.step(2 * S)
                    for name in WebSanitizerSweep.pageOrder.dropFirst() + WebSanitizerSweep.pageOrder {
                        d.show.go(name)
                        d.step()
                        d.untilLanded()
                    }
                    d.step(10 * S)
                    if d.show.sceneName != "sand-garden" { problems.append("changes \(size.width)x\(size.height) seed \(seed): on \(d.show.sceneName)") }
                    cases += 1
                }
            }
        }
        if parts.contains("rain") {
            // Rain to the sand garden fifty times, the second `go` at varied moments: in the same frame, in
            // rain's first frames, mid-dissolve (90 frames), just as it lands, after it; now and then a third.
            var r = SplitMix64(seed: 1100)
            let gaps = [0, 1, 2, 3, 5, 8, 12, 18, 30, 45, 60, 75, 88, 89, 90, 91, 100, 150, 240]
            for i in 0..<50 {
                let size = i % 2 == 0 ? PixelSize(width: 576, height: 373) : PixelSize(width: 293, height: 633)
                guard let d = Driver(scene: "night-sky", size: size, seed: UInt64(i + 1)) else { continue }
                let gap = i < gaps.count ? gaps[i] : r.int(0, 240)
                log("rain→sand-garden \(i) \(size.width)x\(size.height) gap \(gap)")
                d.step(r.int(1, 60))
                d.show.go("rain")
                if gap > 0 { d.step(gap) }
                d.show.go("sand-garden")
                if i % 5 == 4 { d.step(r.int(0, 3)); d.show.go("sand-garden") }
                d.step()
                d.untilLanded()
                d.step(6 * S)
                if !(d.show.sceneName == "sand-garden" && !d.show.dissolving) { problems.append("rain→sand-garden \(i): not settled (\(d.show.sceneName))") }
                cases += 1
            }
        }
        if parts.contains("rebuild") {
            // A show remade at a new size mid-dissolve, as a resize does: each scene into the next, remade
            // part-way through the dissolve at another size, the old let go after the new stands.
            let sizes = [PixelSize(width: 576, height: 373), PixelSize(width: 480, height: 300), PixelSize(width: 293, height: 633),
                         PixelSize(width: 282, height: 130), PixelSize(width: 250, height: 445)]
            for seed in UInt64(1)...3 {
                log("rebuild seed \(seed)")
                guard let d = Driver(scene: "planets", size: sizes[0], seed: seed) else { continue }
                d.step(2 * S)
                for (i, name) in WebSanitizerSweep.pageOrder.dropFirst().enumerated() {
                    d.show.go(name)
                    d.step(Int(seed) * 20)
                    d.rebuild(sizes[(i + Int(seed)) % sizes.count], seed: seed &* 31 &+ UInt64(i))
                    d.untilLanded()
                    d.step(2 * S)
                }
                cases += 1
            }
        }
        if parts.contains("boxes") {
            // Ladder round 1 (R-RV-1): the city with the page's own title box where its billboard stands above
            // the title at the picture's top — a phone held sideways (844 × 390 at 3×, the frame's top cutting
            // the board; 667 × 375 at 2×, no room over it) and short windows (1024 × 500 and 600 × 430 at 2×) —
            // seeds 1 … 6, through the seasons by seeks (each one builds the city afresh with the box), bursts of
            // clicks on the billboard's part in the picture, the harness's pointer, a restart.
            // Ladder round 2 (R-RV-4) adds two where the frame's top cuts more than round 1's ten rows: 1280 × 300 at 2×
            // (427 × 100, by 16), and a box at the frame's top (made: the page never hands one) where no row of the
            // board shows at all, at 282 × 130.
            var windows: [(String, Int, Int, SceneBox)] = []
            for (vw, vh, dpr) in [(844.0, 390.0, 3.0), (667, 375, 2), (1024, 500, 2), (600, 430, 2), (1280, 300, 2)] {
                let (w, h, box) = CityTests.pageWindow(vw, vh, dpr: dpr)
                windows.append(("\(Int(vw)) × \(Int(vh)) @\(Int(dpr))", w, h, box))
            }
            windows.append(("a box at the frame's top", 282, 130, SceneBox(x: 47.94, y: 2, width: 186.12, height: 52)))
            for (window, w, h, box) in windows {
                for seed in UInt64(1)...6 {
                    log("boxes city \(w)x\(h) (\(window)) seed \(seed)")
                    guard let d = Driver(scene: "city", size: PixelSize(width: w, height: h), seed: seed, keepClear: box) else {
                        problems.append("refused city \(w)x\(h)"); continue
                    }
                    let seen = CityTests.visible(CityTests.layout(w, h, seed: seed, show: true, keepClear: box).billboard, w, h)
                    for (i, phase) in [0.09, 0.30, 0.60, 0.86].enumerated() {
                        d.step(10 * S, seekAt: d.k + 1, phase: phase)
                        for k in 0..<12 {
                            d.show.pointerClicked(x: Double(seen.x + (k * 17 + i * 5) % max(1, seen.w)), y: Double(seen.y + (k * 7) % max(1, seen.h)))
                            d.step()
                        }
                    }
                    d.show.restart()
                    d.step(20 * S)
                    cases += 1
                }
            }
        }
        if parts.contains("canary") {
            // The city at its shortest heights in high summer at 1 PM (UTC−7), where its shimmer ran past the
            // canvas before U4's fix: seeds 1 … 12 (the weather must be clear and dry for the shimmer).
            for size in [PixelSize(width: 240, height: 64), PixelSize(width: 240, height: 65), PixelSize(width: 320, height: 64),
                         PixelSize(width: 96, height: 64), PixelSize(width: 240, height: 67)] {
                for seed in UInt64(1)...12 {
                    log("canary city \(size.width)x\(size.height) seed \(seed)")
                    guard let d = Driver(scene: "city", size: size, seed: seed, unix: 1_795_809_600, utcOffset: -25_200) else { continue }
                    d.show.seekYear(0.38)
                    d.step(8 * S)
                    cases += 1
                }
            }
        }
        return (cases, problems)
    }

    @Test(.enabled(if: WebSanitizerSweep.parts != nil), .sharedEnvironment)
    func webScenesUnderTheSanitizer() {
        let parts = WebSanitizerSweep.parts ?? []
        let t0 = Date()
        let done = DispatchSemaphore(value: 0)
        nonisolated(unsafe) var result: (cases: Int, problems: [String]) = (0, [])
        let thread = Thread {
            result = WebSanitizerSweep.sweep(parts)
            done.signal()
        }
        thread.stackSize = 64 << 20
        thread.start()
        done.wait()
        for p in result.problems { Issue.record(Comment(rawValue: p)) }
        WebSanitizerSweep.log("done: \(result.cases) cases, \(result.problems.count) problems, in \(Int(Date().timeIntervalSince(t0))) s")
    }
}
