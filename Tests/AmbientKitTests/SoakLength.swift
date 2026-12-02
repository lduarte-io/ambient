import Foundation

/// How long the long simulations run (VX-1003): ONE rule, in one place.
///
/// **Release** (`swift test -c release`) is the loop — the documented one, the one every closeout runs —
/// and the only run that proves the bars. There every call here returns what it is given, unchanged, so a
/// test says its release length once (`SoakLength.count(240)`: 240 samples five seconds apart, twenty
/// simulated minutes) and runs exactly that: the twenty-minute burn-in, every seed, every size.
///
/// **Debug** (`swift test`) is a quick machinery check: the same tests through the same code, compiled
/// without optimisation, at a fraction of the length:
/// - a length — simulated seconds, frames, samples, steps — runs `debugShare` of itself (never under the
///   floor it names, never under one);
/// - a list of seeds, sizes, hours or seasons runs its first `debugEntries` entries only;
/// - a bar that depends on the length (a burn-in share over twenty minutes, "the whole year turned",
///   "a bird comes within five minutes") is NOT asserted at the shortened length. The test wraps that
///   one `#expect` in `if SoakLength.provesBars { … }`, so the debug run proves only that the machinery
///   runs: nothing traps, the number is computed (and printed where the test prints it). No bar is ever
///   loosened to fit the shorter run — a loosened bar would pretend to be the real one.
///
/// Assertions that hold at any length (determinism, bounds, palettes, "every list stays capped") stay
/// asserted in both builds. One more rule lives here for the same reason, `patience`: a wall-clock
/// guard on a helper process, longer in debug.
enum SoakLength {
    #if DEBUG
    static let isShort = true
    #else
    static let isShort = false
    #endif

    /// Whether this run proves the bars that depend on a simulation's length: true in release only.
    static var provesBars: Bool { !isShort }

    /// The share of its length a long simulation runs in debug: a twentieth (the twenty-minute burn-in
    /// runs one minute, an hour three minutes).
    static let debugShare = 0.05
    /// How many entries of a list of seeds, sizes, hours or seasons a debug run takes.
    static let debugEntries = 1

    /// A count of frames, samples or steps: `n` in release; in debug `debugShare` of it, at least `floor`.
    static func count(_ n: Int, floor: Int = 1) -> Int {
        guard isShort else { return n }
        return min(n, max(floor, 1, Int((Double(n) * debugShare).rounded())))
    }

    /// Simulated seconds: `s` in release; in debug `debugShare` of it, at least `floor`.
    static func seconds(_ s: Double, floor: Double = 0) -> Double {
        guard isShort else { return s }
        return min(s, max(floor, s * debugShare))
    }

    /// A wall-clock guard against a hang — how long a test waits for a helper process it started: as
    /// given in release; ten times that in debug, where the long simulations keep every core busy for
    /// minutes and a helper's output is read at utility QoS, which waits behind them (on main before
    /// VX-1003, `ClipHelperRunTests.thePanelsRoadSavesAClip` heard nothing from its helper within 60 s in
    /// a debug run, and passes alone in half a second). A guard only: no test asserts a speed with it.
    static func patience(_ seconds: Double) -> Double {
        isShort ? seconds * 10 : seconds
    }

    /// Seeds, sizes, hours or seasons to run over: all of them in release; the first `debugEntries` in
    /// debug.
    static func some<T>(_ all: [T]) -> [T] {
        guard isShort else { return all }
        return Array(all.prefix(debugEntries))
    }
}
