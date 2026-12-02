import Foundation

// The flock's line of flight. A murmuration is not a ball that slides about: it is a long body following
// its own front, so that when the front turns back the body folds over itself and pours through the
// turn. The guide is that front — an unseen point flying runs across the sky at a starling's pace
// (Murmuration.flyGuide steers it) — together with the last several seconds of where it has been. Each
// bird owns a place in the body: so many seconds behind the front, and a spot in the body's cross-section
// there. The cross-section is a flat sheet, banked over in a turn and rolled over every few seconds, so
// the ribbon shows its thin edge in one stretch and its broad face in the next.
//
// The birds are not ON their places — they fly toward them with a bird's limited acceleration, keep
// their elbow room, and take fright — but the places are why the flock is one body.

final class Guide {
    /// Seconds between remembered samples, and how many are kept (16 s of flight).
    static let step = 0.05
    static let capacity = 320
    private static let fields = 12

    var x = 0.0, y = 0.0, z = 0.0
    /// Heading in the horizontal plane (x across the picture, z into it).
    var yaw = 0.0
    /// Yaw rate (rad/s), climb (px/s, y down so a climb is negative), and how far the body is banked
    /// over (rad).
    var turn = 0.0
    var climb = 0.0
    var bank = 0.0
    let speed: Double

    /// position · across-axis · thickness-axis · velocity, per remembered sample, newest at `head`.
    private let ring: UnsafeMutablePointer<Double>
    private var head = 0
    private var pending = 0.0

    init(speed: Double) {
        self.speed = speed
        ring = .allocate(capacity: Guide.capacity * Guide.fields)
        ring.initialize(repeating: 0, count: Guide.capacity * Guide.fields)
    }

    deinit { ring.deallocate() }

    /// Flies on for `dt`: turning toward `wantTurn`, climbing or diving toward `wantClimb` (px/s, y
    /// down), rolling the body's cross-section by the bank of the turn plus `roll`.
    func advance(dt: Double, wantTurn: Double, wantClimb: Double, roll: Double) {
        turn += (wantTurn - turn) * approach(dt, 0.3)
        yaw += turn * dt
        if yaw > .pi { yaw -= 2 * .pi } else if yaw < -.pi { yaw += 2 * .pi }
        climb += (clamp(wantClimb, -0.8 * speed, 0.8 * speed) - climb) * approach(dt, 0.55)
        let level = (speed * speed - climb * climb).squareRoot()
        x += cos(yaw) * level * dt
        z += sin(yaw) * level * dt
        y += climb * dt
        bank += (clamp(turn * 0.72, -1.2, 1.2) + roll - bank) * approach(dt, 0.45)
        pending += dt
        while pending >= Guide.step {
            pending -= Guide.step
            push()
        }
    }

    private func push() {
        head = (head + 1) % Guide.capacity
        write(head, x: x, y: y, z: z)
    }

    private func write(_ index: Int, x: Double, y: Double, z: Double) {
        let p = ring + index * Guide.fields
        let c = cos(yaw), s = sin(yaw), cb = cos(bank), sb = sin(bank)
        let sp = -climb / speed, cp = (1 - sp * sp).squareRoot()
        p[0] = x; p[1] = y; p[2] = z
        // Across the body: the level normal to the heading, rolled so the inside of a turn drops.
        p[3] = -s * cb + c * sp * sb; p[4] = cp * sb; p[5] = c * cb + s * sp * sb
        // Through the body's thickness: square to the flight and to the across axis.
        p[6] = c * sp * cb + s * sb; p[7] = cp * cb; p[8] = s * sp * cb - c * sb
        p[9] = c * cp * speed; p[10] = climb; p[11] = s * cp * speed
    }

    /// Puts the guide somewhere new, flying level along `yaw`, with a straight history behind it — as
    /// if it had flown in along that line.
    func place(x: Double, y: Double, z: Double, yaw: Double) {
        self.x = x; self.y = y; self.z = z
        self.yaw = yaw
        turn = 0; climb = 0; bank = 0
        pending = 0
        let dx = cos(yaw) * speed * Guide.step, dz = sin(yaw) * speed * Guide.step
        for k in 0..<Guide.capacity {
            let i = ((head - k) % Guide.capacity + Guide.capacity) % Guide.capacity
            write(i, x: x - dx * Double(k), y: y, z: z - dz * Double(k))
        }
    }

    /// The two remembered samples either side of `lag` seconds ago, and how far between them.
    @inline(__always)
    func sample(lag: Double) -> (a: UnsafeMutablePointer<Double>, b: UnsafeMutablePointer<Double>, t: Double) {
        let q = min(Double(Guide.capacity - 2), max(0, (lag - pending) / Guide.step))
        let i = Int(q)
        var ia = head - i
        if ia < 0 { ia += Guide.capacity }
        var ib = ia - 1
        if ib < 0 { ib += Guide.capacity }
        return (ring + ia * Guide.fields, ring + ib * Guide.fields, q - Double(i))
    }
}
