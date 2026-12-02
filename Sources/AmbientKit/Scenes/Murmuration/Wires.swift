import Foundation

// Three power lines slung across the view between poles that stand off-canvas to either side. Each hangs
// in a shallow arc, swings in the wind, sags a little more under a row of starlings, and springs when
// they all leave at once. The swing is the burn-in rail: a line never rests on one row of pixels.

struct Wires {
    static let count = 3

    let width: Int
    /// 1 at mid-span, 0 at the (off-canvas) poles; per column.
    let shape: [Double]
    private let centre: Double, halfSpan: Double
    private let anchor: [Double]
    private let sag: [Double]
    private let swingPhase: [Double]
    private let swingAmp: Double
    private let unit: Double
    private let seed: UInt64

    /// How many starlings sit on each line.
    var perched = [Int](repeating: 0, count: Wires.count)
    private var load = [Double](repeating: 0, count: Wires.count)
    private var bounce = [Double](repeating: 0, count: Wires.count)
    private var bounceV = [Double](repeating: 0, count: Wires.count)
    /// The line's current drop at mid-span below its anchors.
    private(set) var drop = [Double](repeating: 0, count: Wires.count)

    init(width: Int, height: Double, unit: Double, seed: UInt64) {
        var rng = SplitMix64(seed: seed)
        self.width = width
        self.unit = unit
        self.seed = rng.next()
        centre = Double(width) / 2
        halfSpan = Double(width) * 0.75
        var s: [Double] = []
        s.reserveCapacity(width)
        for x in 0..<width {
            let u = (Double(x) + 0.5 - centre) / halfSpan
            s.append(1 - u * u)
        }
        shape = s
        var a: [Double] = [], g: [Double] = [], ph: [Double] = []
        let p0 = rng.range(0, 2 * .pi)
        for i in 0..<Wires.count {
            let mid = height * (0.752 + 0.037 * Double(i))
            let hang = (15 + 1.5 * Double(i)) * unit
            a.append(mid - hang)
            g.append(hang)
            ph.append(p0 + 0.55 * Double(i))
        }
        anchor = a
        sag = g
        swingPhase = ph
        // At least a few whole pixels, however small the canvas, so the line always travels.
        swingAmp = max(4.6 * unit, 4.2)
        update(dt: 0, time: 0)
    }

    /// The highest row any line reaches, with room for a perched bird.
    var top: Double { anchor[0] + (sag[0] - swingAmp) * 0.55 - 6 }
    var bottom: Double { anchor[Wires.count - 1] + sag[Wires.count - 1] + swingAmp + 3 * unit }

    mutating func update(dt: Double, time t: Double) {
        for i in 0..<Wires.count {
            let target = Double(perched[i]) * 0.011 * unit
            load[i] += (target - load[i]) * approach(dt, 0.3)
            let acc = -70 * bounce[i] - 2.4 * bounceV[i]
            bounceV[i] += acc * dt
            bounce[i] += bounceV[i] * dt
            let ph = swingPhase[i]
            let swing = 0.52 * sin(2 * .pi * t / 10.7 + ph) + 0.4 * sin(2 * .pi * t / 16.9 + 1.7 * ph + 1)
                + 0.3 * Noise.wander(t * 0.05 + Double(i) * 0.6, seed: seed)
            drop[i] = sag[i] + swingAmp * swing + load[i] + bounce[i]
        }
    }

    /// A bird left (`-1`) or landed (`+1`): the line gets a small kick.
    mutating func kick(_ wire: Int, _ direction: Double) {
        bounceV[wire] += direction * 0.2 * unit
        bounceV[wire] = clamp(bounceV[wire], -40 * unit, 40 * unit)
    }

    @inline(__always)
    func y(_ wire: Int, at x: Double) -> Double {
        let u = (x - centre) / halfSpan
        return anchor[wire] + drop[wire] * (1 - u * u)
    }

    /// `y = base + slope · shape(x)` for one line, for loops that would rather not index arrays.
    @inline(__always)
    func line(_ wire: Int) -> (base: Double, slope: Double) { (anchor[wire], drop[wire]) }

    @inline(__always)
    func shapeAt(_ x: Double) -> Double {
        let u = (x - centre) / halfSpan
        return 1 - u * u
    }

    /// The lines in light (`rim` false), or the dark rim either side of where they will go.
    func draw(into canvas: Canvas, rim: Bool) {
        guard canvas.width == width else { return }
        for i in 0..<Wires.count {
            let a = anchor[i], d = drop[i]
            for x in 0..<width {
                let y = ifloor(a + d * shape[x])
                if rim {
                    canvas.plot(x, y - 1, 0)
                    canvas.plot(x, y + 1, 0)
                } else {
                    canvas.plot(x, y, 1)
                }
            }
        }
    }
}
