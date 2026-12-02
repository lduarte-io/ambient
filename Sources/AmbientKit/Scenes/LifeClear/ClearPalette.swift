import Foundation

// life-clear's inks: a small deliberate palette. The age ramp is the scene's whole language — a birth
// flashes warm, a cell that survives cools generation by generation (gold → green → teal → blue →
// violet), so a glance tells what is new and what has stood a long time — and the embers say where
// something just died. Everything the field paints is one of these inks (three strengths of each: full,
// and two dimmer for the soft border where travellers leave).

enum ClearInk {
    // The ground.
    static let gap = RGB(hex: 0x07090E)
    static let tile = RGB(hex: 0x0D1119)

    /// The age ramp. 0 is the flash of a birth; the last two are the same old violet, breathing.
    static let ramp: [RGB] = [
        RGB(hex: 0xFFF4C8), // 0  the flash
        RGB(hex: 0xFFD75A), // 1  bright gold
        RGB(hex: 0xF2B430), // 2  gold
        RGB(hex: 0xC6D03C), // 3  yellow-green
        RGB(hex: 0x7CCB4A), // 4  green
        RGB(hex: 0x3FC47A), // 5  green-teal
        RGB(hex: 0x22B5A0), // 6  teal
        RGB(hex: 0x2890C0), // 7  cyan-blue
        RGB(hex: 0x3A78D2), // 8  blue
        RGB(hex: 0x5264D0), // 9  blue-violet
        RGB(hex: 0x6A56C4), // 10 violet
        RGB(hex: 0x5A49AE), // 11 old violet
        RGB(hex: 0x51419F), // 12 old violet, on the out-breath
    ]
    static let flash = 0
    static let oldest = 11

    /// Generations lived → the ramp's ink. A glider's cells never get past the golds and greens; a
    /// still life is violet within a quarter of a minute.
    static let inkForAge: [UInt8] = {
        var t = [UInt8](repeating: UInt8(oldest), count: 64)
        for age in 0..<64 {
            let ink: Int
            switch age {
            case 0: ink = 1
            case 1: ink = 2
            case 2: ink = 3
            case 3...4: ink = 4
            case 5...7: ink = 5
            case 8...11: ink = 6
            case 12...17: ink = 7
            case 18...27: ink = 8
            case 28...41: ink = 9
            case 42...63: ink = 10
            default: ink = oldest
            }
            t[age] = UInt8(ink)
        }
        return t
    }()

    /// Embers, hottest first: what a death leaves on the ground for a few seconds.
    static let embers: [RGB] = [
        RGB(hex: 0x6E2A1B),
        RGB(hex: 0x4E1F18),
        RGB(hex: 0x381A18),
        RGB(hex: 0x261619),
        RGB(hex: 0x18121A),
    ]
    /// A cell on its way out: whatever its age, it shrinks into its ember in this one hot ink, so a
    /// death never reads as a birth run backwards.
    static let dying = RGB(hex: 0xE0602A)
    /// Seconds each ember ink lasts, hottest first (about seven seconds in all).
    static let emberSeconds: [Double] = [0.9, 1.2, 1.5, 1.7, 1.9]

    // The lens (the rule made visible at the pointer).
    static let lensFrame = RGB(hex: 0x8C9CC0)
    static let lensCounted = RGB(hex: 0xF4F6FF)
    static let fateBorn = RGB(hex: 0xFFD75A)
    static let fateSurvives = RGB(hex: 0x5FE0B0)
    static let fateDies = RGB(hex: 0xFF5A48)
    static let fateNothing = RGB(hex: 0x7C89A8)
    static let ring = RGB(hex: 0xE8ECFF)

    /// The clearing wave's front: a faint cool light passing over the tiles, brightest at the front.
    static let sheen = [RGB(hex: 0x1E2840), RGB(hex: 0x151C2C)]

    /// How strongly the field paints in its outermost rings of cells: the soft border.
    static let borderStrength: [Float] = [0.30, 0.62, 1]
}

/// The inks as frame pixels, at each border strength: `table[level * stride + ink]`.
struct ClearInkTable {
    static let rampCount = ClearInk.ramp.count
    static let emberBase = rampCount
    static let dying = rampCount + ClearInk.embers.count
    static let stride = dying + 1
    let packed: [UInt32]

    init() {
        var p: [UInt32] = []
        for strength in ClearInk.borderStrength {
            for c in ClearInk.ramp { p.append(ClearInk.tile.mixed(c, strength).packed) }
            for c in ClearInk.embers { p.append(ClearInk.tile.mixed(c, strength).packed) }
            p.append(ClearInk.tile.mixed(ClearInk.dying, strength).packed)
        }
        packed = p
    }
}

/// The count at the lens: digits 0…8 as 3 × 5 pixels, a row per entry, the high bit on the left.
enum ClearDigits {
    static let rows: [[UInt8]] = [
        [0b111, 0b101, 0b101, 0b101, 0b111],
        [0b010, 0b110, 0b010, 0b010, 0b111],
        [0b111, 0b001, 0b111, 0b100, 0b111],
        [0b111, 0b001, 0b111, 0b001, 0b111],
        [0b101, 0b101, 0b111, 0b001, 0b001],
        [0b111, 0b100, 0b111, 0b001, 0b111],
        [0b111, 0b100, 0b111, 0b101, 0b111],
        [0b111, 0b001, 0b001, 0b001, 0b001],
        [0b111, 0b101, 0b111, 0b101, 0b111],
    ]
}
