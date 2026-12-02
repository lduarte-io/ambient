import Foundation

// life-clear's stage manager: it runs one act at a time. It sets the act's exhibits down as their
// generations come, watches the field for the moment the act is over — it has been shown long enough and
// nothing new is happening, or it has run its limit, or the field has gone to noise — then clears the
// field in a wave and, after a breath, begins the next act. It ticks once per GENERATION.

struct ClearStage {
    enum Phase: Equatable {
        case playing
        /// The clearing wave, this many generations in.
        case clearing(Int)
        /// The empty field, this many generations in.
        case resting(Int)
    }

    private(set) var phase = Phase.playing
    private(set) var act: ClearAct
    /// Generations since the act began.
    private(set) var actGeneration = 0
    private(set) var actsPlayed = 0
    /// Generations in a row with no birth on new ground.
    private(set) var quiet = 0
    /// Generations in a row with the field crowded.
    private(set) var crowded = 0
    private var nextExhibit = 0
    private var composer: ClearComposer
    private var rng: SplitMix64
    private var bag: [ClearActKind] = []
    /// The wave: where it starts from (in cells) and how it is measured.
    private var waveOrigin = Vec2.zero
    /// How far the wave travels, in cells.
    private(set) var waveReach = 1.0
    private var waveKind = 0
    /// The scene's clock when the wave's front left its origin (nil while no wave is under way): the
    /// picture draws the front from it, exactly where the wave is ending cells.
    private(set) var waveStartedAt: Double?

    /// How long the wave takes to cross, and how long the field then lies empty.
    static let waveGenerations = 20
    static let restGenerations = 10
    /// An act that has been shown its `hold` ends once nothing new has happened for this long.
    static let quietToEnd = 96
    /// The field is crowded above this share of its cells; crowded for `crowdedToEnd` generations, or
    /// ever above `floodShare`, the act is over (a field gone to noise is cleared).
    static let crowdedShare = 0.15
    static let crowdedToEnd = 72
    static let floodShare = 0.30

    init(cols: Int, rows: Int, seed: UInt64) {
        composer = ClearComposer(cols: cols, rows: rows)
        rng = SplitMix64(seed: seed ^ 0xC1EA_4F1E_1D00)
        act = ClearAct(kind: .clockwork, exhibits: [], hold: 0, limit: 0)
        act = drawAct()
    }

    /// The next act: the repertoire dealt like a deck, so every act comes round before any repeats, and
    /// never the same one twice running.
    private mutating func drawAct() -> ClearAct {
        if bag.isEmpty {
            bag = composer.repertoire
            for i in bag.indices.reversed() where i > 0 {
                bag.swapAt(i, Int(rng.next() % UInt64(i + 1)))
            }
            if actsPlayed > 0, bag.count > 1, bag.last == act.kind { bag.swapAt(0, bag.count - 1) }
        }
        let kind = bag.removeLast()
        return composer.compose(kind, rng: &rng)
    }

    /// Begin a given act now, on a field already empty (the tests' door; the scene's is `stageAct`).
    mutating func begin(_ kind: ClearActKind) {
        act = composer.compose(kind, rng: &rng)
        phase = .playing
        waveStartedAt = nil
        actGeneration = 0
        nextExhibit = 0
        quiet = 0
        crowded = 0
    }

    /// One generation has just been stepped at `time`; `period` is a generation's length in seconds.
    mutating func tick(_ field: ClearField, at time: Double, period: Double) {
        switch phase {
        case .playing:
            setDown(field, at: time)
            actGeneration += 1
            quiet = field.novelBirths == 0 ? quiet + 1 : 0
            let share = Double(field.population) / Double(field.viewCols * field.viewRows)
            crowded = share > ClearStage.crowdedShare ? crowded + 1 : 0
            let allDown = nextExhibit >= act.exhibits.count
            let over = actGeneration >= act.limit
                || (allDown && actGeneration >= act.hold && quiet >= ClearStage.quietToEnd)
                || crowded >= ClearStage.crowdedToEnd
                || share > ClearStage.floodShare
            if over { beginWave(field) }
        case let .clearing(g):
            if g == 0 { waveStartedAt = time }
            sweep(field, generation: g, at: time, period: period)
            if g + 1 >= ClearStage.waveGenerations {
                phase = .resting(0)
            } else {
                phase = .clearing(g + 1)
            }
        case let .resting(g):
            if g + 1 >= ClearStage.restGenerations {
                // Whatever the hand set down in the meantime makes way for the new arrangement.
                field.emptyView(at: time)
                field.emptyMargin(at: time)
                actsPlayed += 1
                act = drawAct()
                phase = .playing
                waveStartedAt = nil
                actGeneration = 0
                nextExhibit = 0
                quiet = 0
                crowded = 0
                setDown(field, at: time)
            } else {
                phase = .resting(g + 1)
            }
        }
    }

    /// The curtain: set down what the first act begins with, before any generation has run.
    mutating func open(_ field: ClearField, at time: Double) {
        setDown(field, at: time)
    }

    /// Set down every exhibit whose generation has come. One that would land on something alive (the
    /// hand has been drawing there) waits a little, then is let go.
    private mutating func setDown(_ field: ClearField, at time: Double) {
        while nextExhibit < act.exhibits.count, act.exhibits[nextExhibit].at <= actGeneration {
            let e = act.exhibits[nextExhibit]
            let late = actGeneration - e.at
            if field.isClear(x: e.x, y: e.y, w: e.pattern.width, h: e.pattern.height, pad: 1) {
                field.place(e.pattern, atX: e.x, y: e.y, time: time)
            } else if late < 40 {
                return
            }
            nextExhibit += 1
        }
    }

    // MARK: The clearing wave

    /// End the act now (the tests' door): the wave begins at the next generation.
    mutating func endAct(_ field: ClearField) {
        if phase == .playing { beginWave(field) }
    }

    private mutating func beginWave(_ field: ClearField) {
        let w = Double(field.viewCols), h = Double(field.viewRows)
        waveKind = Int(rng.next() % 3)
        switch waveKind {
        case 0: // from a corner
            waveOrigin = Vec2(rng.chance(0.5) ? 0 : w, rng.chance(0.5) ? 0 : h)
            waveReach = (w * w + h * h).squareRoot()
        case 1: // from the middle, outward
            waveOrigin = Vec2(w / 2, h / 2)
            waveReach = (w * w + h * h).squareRoot() / 2
        default: // a curtain from one side
            waveOrigin = Vec2(rng.chance(0.5) ? 0 : w, 0)
            waveReach = w
        }
        phase = .clearing(0)
    }

    /// How far the wave's front has come at `clock`, on the same 0 … 1 measure as `waveDistance`; nil while
    /// no wave is under way. A cell dies the moment the front reaches it.
    func waveFront(at clock: Double, period: Double) -> Double? {
        guard let t0 = waveStartedAt else { return nil }
        return (clock - t0) / (Double(ClearStage.waveGenerations) * period)
    }

    /// How far along the wave's path the visible cell (x, y) lies, 0 … 1.
    func waveDistance(_ x: Int, _ y: Int) -> Double {
        let dx = Double(x) + 0.5 - waveOrigin.x, dy = Double(y) + 0.5 - waveOrigin.y
        if waveKind == 2 { return abs(dx) / waveReach }
        return (dx * dx + dy * dy).squareRoot() / waveReach
    }

    /// The wave's front moves on by one generation's stride; every cell it passes dies, each at its own
    /// moment inside the generation so the front reads as a sweep, and nothing lives behind it.
    private func sweep(_ field: ClearField, generation g: Int, at time: Double, period: Double) {
        let n = Double(ClearStage.waveGenerations)
        let from = Double(g) / n, to = Double(g + 1) / n
        let last = g + 1 >= ClearStage.waveGenerations
        for y in 0..<field.viewRows {
            for x in 0..<field.viewCols where field.isAlive(x, y) {
                let d = waveDistance(x, y)
                if d < from || last {
                    field.kill(x, y, at: time)
                } else if d < to {
                    field.kill(x, y, at: time + (d - from) / (to - from) * period)
                }
            }
        }
        if last { field.emptyMargin(at: time) }
    }
}
