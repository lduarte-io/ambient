import Foundation

// A scripted pointer for the offscreen renders (`AmbientRender --pointer wander`), so an interactive
// scene can be watched without a screen or a hand: it roams the scene, clicks every few seconds, comes
// to rest (and, once it has been still long enough, has left), and now and then goes off the edge and
// comes back. Deterministic for a seed.

public enum PointerEvent: Sendable, Equatable {
    case moved(x: Double, y: Double)
    case clicked(x: Double, y: Double)
    case left
}

public struct WanderPointer {
    public let size: PixelSize
    /// Where the pointer is, in scene pixels (meaningless while it is away).
    public private(set) var position: Vec2

    private enum Phase { case roaming, resting, away }
    private var rng: SplitMix64
    private var phase = Phase.roaming
    private var phaseLeft: Double
    private var velocity = Vec2.zero
    private var target: Vec2
    private var speed: Double
    private var untilClick: Double
    private var still = 0.0
    private var saidLeft = false
    private var visits = 0

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        rng = SplitMix64(seed: seed ^ 0x9E37_79B9_7F4A_7C15)
        position = .zero
        target = .zero
        speed = 0
        phaseLeft = 0
        untilClick = 0
        position = somewhere()
        beginRoaming()
    }

    /// Advance the script by `dt` seconds, reporting what the pointer did, in order.
    public mutating func advance(dt rawDT: Double, _ emit: (PointerEvent) -> Void) {
        var left = clamp(rawDT.isFinite ? rawDT : 0, 0, 0.5)
        while left > 1e-9 {
            let h = min(left, 1.0 / 30)
            left -= h
            tick(h, emit)
        }
    }

    /// Advance the script and hand what it did to a Director. Call it before `director.step`.
    public mutating func drive(_ director: Director, dt: Double) {
        advance(dt: dt) { event in
            switch event {
            case let .moved(x, y): director.pointerMoved(x: x, y: y)
            case let .clicked(x, y): director.pointerClicked(x: x, y: y)
            case .left: director.pointerLeft()
            }
        }
    }

    private mutating func tick(_ h: Double, _ emit: (PointerEvent) -> Void) {
        phaseLeft -= h
        switch phase {
        case .roaming:
            let toTarget = target - position
            if toTarget.length < 6 { target = somewhere() }
            velocity += ((target - position).normalized * speed - velocity) * approach(h, 0.45)
            position += velocity * h
            position = Vec2(clamp(position.x, 0, Double(size.width) - 1), clamp(position.y, 0, Double(size.height) - 1))
            emit(.moved(x: position.x, y: position.y))
            untilClick -= h
            if untilClick <= 0 {
                emit(.clicked(x: position.x, y: position.y))
                untilClick = 2.5 + rng.unit() * 3
            }
            guard phaseLeft <= 0 else { return }
            visits += 1
            if visits % 3 == 0 {
                // Off the edge: it has left at once.
                phase = .away
                phaseLeft = 3 + rng.unit() * 3
                emit(.left)
            } else {
                // It comes to rest where it is; once still for long enough it has left.
                phase = .resting
                phaseLeft = Director.pointerRestSeconds + 2 + rng.unit() * 4
                still = 0
                saidLeft = false
            }
        case .resting:
            still += h
            if !saidLeft, still >= Director.pointerRestSeconds {
                saidLeft = true
                emit(.left)
            }
            if phaseLeft <= 0 { beginRoaming() }
        case .away:
            guard phaseLeft <= 0 else { return }
            position = onAnEdge()
            beginRoaming()
        }
    }

    private mutating func beginRoaming() {
        phase = .roaming
        phaseLeft = 5 + rng.unit() * 5
        target = somewhere()
        velocity = .zero
        // A stroll to a brisk sweep, in scene widths a second.
        speed = Double(size.width) * (0.10 + rng.unit() * 0.22)
        untilClick = 1.5 + rng.unit() * 2.5
    }

    /// A point inside the scene, a margin in from the edges.
    private mutating func somewhere() -> Vec2 {
        let w = Double(size.width), h = Double(size.height)
        return Vec2(w * (0.08 + rng.unit() * 0.84), h * (0.08 + rng.unit() * 0.84))
    }

    private mutating func onAnEdge() -> Vec2 {
        let w = Double(size.width) - 1, h = Double(size.height) - 1
        switch Int(rng.unit() * 4) {
        case 0: return Vec2(0, rng.unit() * h)
        case 1: return Vec2(w, rng.unit() * h)
        case 2: return Vec2(rng.unit() * w, 0)
        default: return Vec2(rng.unit() * w, h)
        }
    }
}
