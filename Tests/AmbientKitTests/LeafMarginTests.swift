import Foundation
import Testing
@testable import AmbientKit

/// The sand garden's fallen leaf is drawn from `SandGarden.leafMargin`, which now takes its lobes'
/// directions from a table worked out once and skips the taper's `pow` where a bound proves the lobe
/// cannot win (VX-1044). Every answer — the margin, the lobe, the offset across it — must be the one the
/// old margin gave, bit for bit: the old body is kept here, word for word, as the oracle.
@Suite struct LeafMarginTests {
    /// `leafMargin` as it was before VX-1044.
    static func oldMargin(_ along: Double, _ across: Double, _ r: Double) -> (margin: Double, lobe: Int, b: Double) {
        let rr = (along * along + across * across).squareRoot()
        var best = 0.36 * r - rr, lobe = -1, bOut = 0.0
        for (k, l) in SandGarden.lobes.enumerated() {
            let ca = cos(l.dir), sa = sin(l.dir)
            let a = along * ca + across * sa, b = -along * sa + across * ca
            let len = l.length * r
            guard a > 0, a < len else { continue }
            let u = a / len
            let hw = l.width * r * min(1, 0.6 + 1.4 * u) * pow(1 - u, 0.75)
            let m = min(hw - abs(b), (len - a) * 0.6)
            if m > best { best = m; lobe = k; bOut = b }
        }
        return (best, lobe, bOut)
    }

    /// The radii a leaf has on the sand (40 to 46 design pixels long, at three pane sizes) and a falling
    /// one's (half as large again), over its whole box and a margin round it, a little off the pixel grid.
    @Test(arguments: [10.9, 15.2, 20.0, 21.5, 23.0, 30.7, 34.5])
    func everyAnswerIsTheOldOne(r: Double) {
        var differ = 0, asked = 0, lobed = 0
        let reach = 1.3 * r
        var along = -reach + 0.013
        while along <= reach {
            var across = -reach + 0.029
            while across <= reach {
                let new = SandGarden.leafMargin(along, across, r), old = Self.oldMargin(along, across, r)
                asked += 1
                if new.lobe >= 0 { lobed += 1 }
                if new.margin.bitPattern != old.margin.bitPattern || new.lobe != old.lobe || new.b.bitPattern != old.b.bitPattern {
                    differ += 1
                }
                across += 0.173
            }
            along += 0.211
        }
        #expect(differ == 0, "\(differ) of \(asked) answers differ at r \(r)")
        #expect(lobed > asked / 10, "the grid should reach the lobes (\(lobed) of \(asked))")
    }
}
