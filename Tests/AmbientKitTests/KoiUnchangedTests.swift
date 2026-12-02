import Foundation
import Testing
@testable import AmbientKit

// VX-997 — the frozen `koi` scene (R-997-3: "the current koi scene saved"). A frame-hash pin taken from
// the seed commit (454d224), before any other scene existed: for a fixed seed and size, the dithered
// 1-bit frame at several moments must hash to exactly what it did then. The scene is driven directly
// (its own `update` / `draw` and the canvas's dither), never through the Director, so engine work on
// the Director cannot move the pin — only a change to what `koi` itself paints can.
//
// If this fails, `koi` no longer renders byte-identically. Do not re-pin: find what changed under
// `Scenes/Koi/` (or in `Canvas` / `Noise`, which it draws with) and undo it.

@Suite struct KoiUnchangedTests {
    /// FNV-1a, 64-bit, over the frame's bytes (0 / 255 per pixel).
    static func hash(_ frame: UnsafeMutableBufferPointer<UInt8>) -> UInt64 {
        var h: UInt64 = 0xCBF2_9CE4_8422_2325
        for b in frame {
            h ^= UInt64(b)
            h = h &* 0x0000_0100_0000_01B3
        }
        return h
    }

    /// The scene stepped at 1/15 s (the Director's largest step) and hashed at each of `times` seconds.
    static func hashes(seed: UInt64, size: PixelSize, times: [Int]) -> [UInt64] {
        let pond = KoiPond(size: size, seed: seed)
        let canvas = Canvas(size: size)
        let frame = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { frame.deallocate() }
        var out: [UInt64] = []
        var steps = 0
        for t in times {
            while steps < t * 15 {
                pond.update(dt: 1.0 / 15)
                steps += 1
            }
            canvas.clear()
            pond.draw(into: canvas)
            canvas.dither(into: frame)
            out.append(hash(frame))
        }
        return out
    }

    /// Seconds into the scene: the first frame, the first moments, and deep enough (ten minutes) that
    /// leaves have fallen, koi have surfaced and every mode has run.
    static let times = [0, 1, 5, 30, 120, 600]

    /// The optimizer rounds one floating-point expression differently from the unoptimized build, and
    /// by ten minutes that last bit has grown into a different frame at this seed and size (measured on
    /// the seed commit itself: the two builds agree on every other pinned frame). Each build is pinned
    /// to its own seed-commit value; the release one is the frame the app shows.
    #if DEBUG
    static let proAtTenMinutes: UInt64 = 0xA787_032D_F0F9_53A0
    #else
    static let proAtTenMinutes: UInt64 = 0x85B3_1C04_3583_76F5
    #endif

    static func spell(_ hashes: [UInt64]) -> String {
        hashes.map { String(format: "0x%016llX", $0) }.joined(separator: ", ")
    }

    @Test func thePinnedFramesAtTheProSize() {
        let got = Self.hashes(seed: 1, size: PixelSize(width: 576, height: 373), times: Self.times)
        #expect(got == [0x3A6B_C001_CB0D_37D8, 0x46C9_8CF1_DF49_F1CD, 0xBCCD_DD0E_9106_7EBF,
                        0xD57D_D229_0B82_1718, 0x2985_F402_7866_494C, Self.proAtTenMinutes],
                "koi moved: \(Self.spell(got))")
    }

    @Test func thePinnedFramesAtTheAirSize() {
        let got = Self.hashes(seed: 42, size: PixelSize(width: 490, height: 319), times: Self.times)
        #expect(got == [0x4245_7319_779D_E466, 0xE7AF_F2F8_8E77_335F, 0xF798_7D32_8B55_C400,
                        0x153D_45A5_1EE2_277D, 0xA727_3BC8_0CD4_03F2, 0xDB2B_ED01_5DC1_E3A0],
                "koi moved: \(Self.spell(got))")
    }
}
