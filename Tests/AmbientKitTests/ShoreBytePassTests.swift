import Testing
@testable import AmbientKit

/// The shore's three byte passes — the foam's fade, the sand drying, the glassy moment running down —
/// work sixteen bytes at a time (VX-1044). Each byte must come out exactly as the plain loop they
/// replaced made it: every byte value, in every lane of a sixteen-byte block and in the one-by-one tail,
/// for the amounts the scene asks.
@Suite struct ShoreBytePassTests {
    /// Every byte value in every lane: block `k` of 256 is the values shifted by `k`, over sixteen
    /// blocks, and a ragged tail of seven.
    static let input: [UInt8] = (0..<(16 * 256 + 7)).map { UInt8(truncatingIfNeeded: $0 + $0 / 256) }

    static func run(_ pass: (UnsafeMutablePointer<UInt8>, Int) -> Void) -> [UInt8] {
        var bytes = input
        bytes.withUnsafeMutableBufferPointer { pass($0.baseAddress!, $0.count) }
        return bytes
    }

    @Test func theFoamFadesAsItsTableSaid() {
        // The table the scene used to look the fade up in, built as it was built.
        var table = [UInt8](repeating: 0, count: 5 * 256)
        for n in 0..<5 {
            for f in 0..<256 {
                var v = f
                for _ in 0..<n { v = max(0, v - (v >> 6) - 1) }
                table[n * 256 + f] = UInt8(v)
            }
        }
        for steps in 0..<5 {
            let old = Self.input.map { table[steps * 256 + Int($0)] }
            let new = Self.run { ShoreSea.fadeFoam($0, count: $1, steps: steps) }
            #expect(new == old, "the fade over \(steps) steps")
        }
    }

    @Test func theSandDriesAsItsLoopDid() {
        for k: UInt8 in [1, 2, 3, 4, 5, 9, 50, 199, 200] {
            for extra: UInt8 in [0, 1, 2, 5, 16, 17] {
                let kg = UInt8(min(200, Int(k) + Int(extra)))
                let old = Self.run { p, n in
                    for i in 0..<n {
                        let f = p[i]
                        let d = f > 238 ? kg : k
                        p[i] = f > d ? f &- d : 0
                    }
                }
                let new = Self.run { ShoreSea.drySand($0, count: $1, by: k, glassyBy: kg) }
                #expect(new == old, "drying by \(k), glassy by \(kg)")
            }
        }
    }

    @Test func theGlassyMomentRunsDownAsItsLoopDid() {
        for kg: UInt8 in Array(0...17) + [200] {
            let old = Self.run { p, n in
                for i in 0..<n where p[i] > 238 { p[i] &-= kg }
            }
            let new = Self.run { ShoreSea.dimGlass($0, count: $1, by: kg) }
            #expect(new == old, "the glassy moment by \(kg)")
        }
    }
}
