import Foundation
import Testing
@testable import AmbientKit

// The comparison harness's Mac side (VX-1099): the SAME spec as `Web/tools/harness.mjs` runs through the
// WebAssembly module, here through the same glue compiled for the Mac. A dev aid, off unless
// AMBIENT_WEB_DUMP names a spec:
//
//   AMBIENT_WEB_DUMP=spec.json AMBIENT_WEB_OUT=dir swift test -c release --filter webHarnessDump
//
// It writes, per case, `<case>.hashes` (one line per step: the step and the frame's FNV-1a hash over its
// RGBA words) and `<case>-s<step>.rgba` at each checkpoint step — byte for byte what the Node side writes,
// so `Web/tools/compare.mjs` can set the two side by side.

enum WebHarness {
    struct Spec: Decodable {
        /// A case may give its show a box to keep clear, and turn its year at a step (VX-1100).
        struct Box: Decodable { let x: Double; let y: Double; let width: Double; let height: Double }
        struct Seek: Decodable { let step: Int; let phase: Double }
        struct Case: Decodable {
            let scene: String; let seed: UInt64; let width: Int; let height: Int
            let keepClear: Box?
            let seek: Seek?
        }
        let unix: Double
        let utcOffset: Int
        let twelveHour: Bool
        let dt: Double
        let steps: Int
        let checkpoints: [Int]
        let pointer: Bool
        let cases: [Case]
        /// Runs of clicks in one place (VX-1100), on top of the scripted pointer; none in the older specs.
        struct Run: Decodable { let step: Int; let x: Int; let y: Int; let count: Int; let every: Int }
        let runs: [Run]?
    }

    enum Event: Equatable { case moved(Double, Double), clicked(Double, Double), left }

    /// The scripted pointer, integer arithmetic only (harness.mjs's `pointerEvents`, the same function).
    static func pointerEvents(step k: Int, width w: Int, height h: Int) -> [Event] {
        let phase = k % 240
        if phase > 180 { return [] }
        if phase == 180 { return [.left] }
        func tri(_ v: Int, _ n: Int) -> Int { let a = v % (2 * n); return a < n ? a : 2 * n - 1 - a }
        let x = Double(tri(k * 7, w)) + 0.5, y = Double(tri(k * 5 + 3, h)) + 0.5
        return k % 36 == 0 ? [.clicked(x, y)] : [.moved(x, y)]
    }

    /// A finger's wander round one spot, whole pixels (harness.mjs's `FINGER_X`, `FINGER_Y`).
    static let fingerX = [0, 2, -1, 1, -2, 0, 2, -1, 1, -2], fingerY = [0, -1, 2, 1, -1, 2, 0, -2, -1, 1]

    /// The runs' clicks at step `k` (harness.mjs's `runClicks`, the same function): a run is `count` clicks,
    /// `every` steps apart from `step`, round the point `x`, `y` thousandths of the way across and down the
    /// picture, each a finger's wander from it. Integer arithmetic only.
    static func runClicks(step k: Int, width w: Int, height h: Int, runs: [Spec.Run]) -> [Event] {
        var out: [Event] = []
        for r in runs where k >= r.step && (k - r.step) % r.every == 0 && (k - r.step) / r.every < r.count {
            let i = (k - r.step) / r.every
            let x = min(w - 1, max(0, w * r.x / 1000 + fingerX[i % 10]))
            let y = min(h - 1, max(0, h * r.y / 1000 + fingerY[i % 10]))
            out.append(.clicked(Double(x) + 0.5, Double(y) + 0.5))
        }
        return out
    }

    /// FNV-1a over the frame's 32-bit words (harness.mjs's `fnv`).
    static func fnv(_ bytes: UnsafeMutableBufferPointer<UInt8>) -> UInt32 {
        var h: UInt32 = 0x811C_9DC5
        bytes.withMemoryRebound(to: UInt32.self) { w in
            for v in w { h ^= v; h = h &* 0x0100_0193 }
        }
        return h
    }

    static func caseName(_ c: Spec.Case) -> String { "\(c.scene)-\(c.seed)-\(c.width)x\(c.height)" }

    /// A spec two of whose cases would write the same files (VX-1100, ladder round 3, H3): a case's files are
    /// named by its scene, seed and size alone, so two cases that differ only in their box or their seek would
    /// write over each other. Each pair is the first case of a name and a later one, positions counted from 1
    /// (harness.mjs's `sameNamedCases` and its refusal, the same words).
    struct SameNamedCases: Error, CustomStringConvertible {
        let pairs: [(first: Int, second: Int, name: String)]
        var description: String {
            pairs.map { "cases \($0.first) and \($0.second) would both write \($0.name).hashes (a case's files are named by its scene, seed and size; its keepClear and seek do not enter the name): give one of them another seed or size" }
                .joined(separator: "; ")
        }
    }

    static func sameNamedCases(_ cases: [Spec.Case]) -> [(first: Int, second: Int, name: String)] {
        var first: [String: Int] = [:], pairs: [(first: Int, second: Int, name: String)] = []
        for (i, c) in cases.enumerated() {
            let name = caseName(c)
            if let f = first[name] { pairs.append((f + 1, i + 1, name)) } else { first[name] = i }
        }
        return pairs
    }

    static func run(_ spec: Spec, into out: URL) throws {
        // refused before anything runs or is written: two cases of one name would write over each other
        let clashes = sameNamedCases(spec.cases)
        guard clashes.isEmpty else { throw SameNamedCases(pairs: clashes) }
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let engine = WebEngine()
        engine.seekBudgetMilliseconds = 1e9
        engine.twelveHour = spec.twelveHour
        let checkpoints = Set(spec.checkpoints)
        for c in spec.cases {
            engine.setClock(unixSeconds: spec.unix, utcOffsetSeconds: spec.utcOffset, follows: false)
            let box = c.keepClear.flatMap { SceneBox.valid(x: $0.x, y: $0.y, width: $0.width, height: $0.height) }
            guard let show = WebShow(scene: c.scene, size: PixelSize(width: c.width, height: c.height), seed: c.seed,
                                     keepClear: box, engine: engine) else { continue }
            var lines: [String] = []
            for k in 1...spec.steps {
                engine.setClock(unixSeconds: spec.unix + Double(k - 1) * spec.dt, utcOffsetSeconds: spec.utcOffset, follows: false)
                if spec.pointer {
                    let events = pointerEvents(step: k, width: c.width, height: c.height)
                        + runClicks(step: k, width: c.width, height: c.height, runs: spec.runs ?? [])
                    for e in events {
                        switch e {
                        case let .moved(x, y): show.pointerMoved(x: x, y: y)
                        case let .clicked(x, y): show.pointerClicked(x: x, y: y)
                        case .left: show.pointerLeft()
                        }
                    }
                }
                if let seek = c.seek, seek.step == k { show.seekYear(seek.phase) }
                show.step(dt: spec.dt)
                let hex = String(fnv(show.rgba), radix: 16)
                lines.append("\(k) " + String(repeating: "0", count: 8 - hex.count) + hex)
                if checkpoints.contains(k) {
                    try Data(buffer: show.rgba).write(to: out.appendingPathComponent("\(caseName(c))-s\(k).rgba"))
                }
            }
            try (lines.joined(separator: "\n") + "\n").write(to: out.appendingPathComponent("\(caseName(c)).hashes"),
                                                             atomically: false, encoding: .utf8)
        }
    }
}

@Suite struct WebHarnessTests {
    @Test(.sharedEnvironment) func webHarnessDump() throws {
        let env = ProcessInfo.processInfo.environment
        guard let specPath = env["AMBIENT_WEB_DUMP"], let outPath = env["AMBIENT_WEB_OUT"] else { return }
        let spec = try JSONDecoder().decode(WebHarness.Spec.self, from: Data(contentsOf: URL(fileURLWithPath: specPath)))
        try WebHarness.run(spec, into: URL(fileURLWithPath: outPath))
    }

    /// The scripted pointer is the same function as harness.mjs's: a few of its values, pinned on both
    /// sides (Web/test/harness.test.mjs pins the same ones).
    @Test func scriptedPointerIsPinned() {
        #expect(WebHarness.pointerEvents(step: 1, width: 576, height: 373) == [.moved(7.5, 8.5)])
        #expect(WebHarness.pointerEvents(step: 36, width: 576, height: 373) == [.clicked(252.5, 183.5)])
        #expect(WebHarness.pointerEvents(step: 100, width: 288, height: 187) == [.moved(124.5, 129.5)])
        #expect(WebHarness.pointerEvents(step: 180, width: 288, height: 187) == [.left])
        #expect(WebHarness.pointerEvents(step: 200, width: 288, height: 187) == [])
    }

    /// The runs of clicks in one place (VX-1100) are the same function as harness.mjs's: a few values,
    /// pinned on both sides (Web/test/harness.test.mjs pins the same ones).
    @Test func scriptedRunsArePinned() {
        let runs = [WebHarness.Spec.Run(step: 40, x: 180, y: 200, count: 5, every: 4)]
        #expect(WebHarness.runClicks(step: 39, width: 576, height: 373, runs: runs) == [])
        #expect(WebHarness.runClicks(step: 40, width: 576, height: 373, runs: runs) == [.clicked(103.5, 74.5)])
        #expect(WebHarness.runClicks(step: 41, width: 576, height: 373, runs: runs) == [])
        #expect(WebHarness.runClicks(step: 48, width: 195, height: 422, runs: runs) == [.clicked(34.5, 86.5)])
        #expect(WebHarness.runClicks(step: 56, width: 576, height: 373, runs: runs) == [.clicked(101.5, 73.5)])
        #expect(WebHarness.runClicks(step: 60, width: 576, height: 373, runs: runs) == [])
        let corner = [WebHarness.Spec.Run(step: 1, x: 1000, y: 0, count: 3, every: 1)]
        #expect(WebHarness.runClicks(step: 2, width: 64, height: 64, runs: corner) == [.clicked(63.5, 0.5)])
    }

    /// Ladder round 3, H3 (VX-1100): a spec with two cases that differ only in their box ran, the second case's
    /// files over the first's, and the comparison counted one case where the spec had two. It is refused now,
    /// before anything runs or is written, naming both cases (harness.mjs refuses it the same way:
    /// Web/test/harness.test.mjs).
    @Test func aSpecWithTwoCasesOfOneNameIsRefusedNamingBoth() throws {
        let json = """
        {"unix": 1795825800, "utcOffset": -28800, "twelveHour": true, "dt": 0.08333333333333333, "steps": 2,
         "checkpoints": [2], "pointer": false, "cases": [
           {"scene": "city", "seed": 1, "width": 282, "height": 130},
           {"scene": "city", "seed": 1, "width": 282, "height": 130,
            "keepClear": {"x": 47.9, "y": 38.5, "width": 185.6, "height": 32.2}}]}
        """
        let spec = try JSONDecoder().decode(WebHarness.Spec.self, from: Data(json.utf8))
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("harness-h3-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: out) }
        var refusal: String?
        do { try WebHarness.run(spec, into: out) } catch { refusal = "\(error)" }
        #expect(refusal?.contains("cases 1 and 2 would both write city-1-282x130.hashes") == true, "refused, naming both: \(refusal ?? "it ran")")
        #expect(!FileManager.default.fileExists(atPath: out.path), "nothing written")
        let pairs = WebHarness.sameNamedCases(spec.cases)
        #expect(pairs.count == 1 && pairs[0].first == 1 && pairs[0].second == 2 && pairs[0].name == "city-1-282x130")
    }

    /// Every spec in Web/harness passes the check (ladder round 3, H3): no two of its cases share a name.
    @Test func everyHarnessSpecHasOneCaseToAName() throws {
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Web/harness")
        let specs = try FileManager.default.contentsOfDirectory(atPath: dir.path)
            .filter { $0.hasPrefix("spec-") && $0.hasSuffix(".json") }.sorted()
        #expect(specs == ["spec-city-keepclear.json", "spec-drift.json", "spec-full.json", "spec-planets-secret.json",
                          "spec-planets.json", "spec-quick.json", "spec-tall-frame.json"])
        for f in specs {
            let spec = try JSONDecoder().decode(WebHarness.Spec.self, from: Data(contentsOf: dir.appendingPathComponent(f)))
            let pairs = WebHarness.sameNamedCases(spec.cases)
            #expect(pairs.isEmpty, "\(f): \(pairs)")
        }
    }
}
