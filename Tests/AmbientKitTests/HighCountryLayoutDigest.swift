import Foundation
@testable import AmbientKit

// A digest of everything the high country's layout places (VX-1100 U2): the land's nine byte layers (the
// bare land, what each pixel is, where and as what snow lies on it, the drifts, the leaves over it and when),
// the creek's and the pond's cells, the crowns' spots, the perches, the crown's box, the near spruce's tiers,
// the fence posts; the range, the ridge, the hills and the meadow column by column; the geometry's numbers
// and its functions sampled (the creek's line and width, the fence, the meadow's depth); the sky's stars,
// its Milky Way and its cloud sprites' size, where clouds sit, the sun's and the moon's arcs, the hawk's
// circle; the meadow's tufts, blades and litter; the creatures' first places. FNV-1a over their bytes. It
// reads only what `main` (0d81378) already had, so the same file in `main`'s tree gives the digests the
// wide-frame pin holds this tree to.

enum HighCountryLayoutDigest {
    static func of(_ s: HighCountry) -> UInt64 {
        var h: UInt64 = 0xCBF2_9CE4_8422_2325
        func byte(_ b: UInt8) { h = (h ^ UInt64(b)) &* 0x0100_0000_01B3 }
        func word(_ v: UInt64) { for k in 0..<8 { byte(UInt8(truncatingIfNeeded: v >> (8 * UInt64(k)))) } }
        func int(_ v: Int) { word(UInt64(bitPattern: Int64(v))) }
        func dbl(_ v: Double) { word(v.bitPattern) }
        func vec(_ v: Vec2) { dbl(v.x); dbl(v.y) }
        let g = s.geo, l = s.land, n = g.width * g.height
        for i in 0..<n {
            byte(l.base[i]); byte(l.kind[i]); byte(l.snowAt[i]); byte(l.snowInk[i]); byte(l.drift[i])
            byte(l.overAt[i]); byte(l.overInk[i]); byte(l.overGroup[i])
        }
        int(l.creekCells.count); for c in l.creekCells { int(Int(c.index)); word(UInt64(c.along.bitPattern)); word(UInt64(c.across.bitPattern)); byte(c.seed) }
        int(l.pondCells.count); for c in l.pondCells { int(Int(c.index)); word(UInt64(c.out.bitPattern)); byte(c.seed) }
        int(l.crownSpots.count); for c in l.crownSpots { int(Int(c.x)); int(Int(c.y)); byte(c.group) }
        int(l.perches.count); for p in l.perches { vec(p) }
        vec(l.crownMin); vec(l.crownMax)
        int(l.spruceTiers.count); for t in l.spruceTiers { dbl(t.x); dbl(t.y); dbl(t.half) }
        int(l.fencePosts.count); for p in l.fencePosts { vec(p) }
        vec(l.chimneyTop); vec(l.windowSpot)
        // The geometry.
        int(g.width); int(g.height); dbl(g.unit); dbl(g.meadowLine); dbl(g.creekPhase)
        for p in g.peaks { dbl(p.x); dbl(p.y); dbl(p.sl); dbl(p.sr) }
        for x in 0..<g.width { int(g.peakTop[x]); int(g.peakOwner[x]); int(g.ridgeTop[x]); int(g.hillTop[x]); int(g.meadowTop[x]) }
        vec(g.pondCenter); dbl(g.pondRX); dbl(g.pondRY); vec(g.treeBase); dbl(g.treeHeight); vec(g.rock); vec(g.cabin)
        for k in 0...40 {
            let t = Double(k) / 40
            dbl(g.creekX(t)); dbl(g.creekHalf(t)); dbl(g.fenceY(t * Double(g.width))); dbl(g.meadowDepth(t * Double(g.height)))
        }
        // The sky.
        int(s.sky.stars.count); for st in s.sky.stars { int(Int(st.x)); int(Int(st.y)); word(UInt64(st.mag.bitPattern)); word(UInt64(st.phase.bitPattern)) }
        int(s.sky.milky.count); for d in s.sky.milky { int(Int(d.index)); word(UInt64(d.need.bitPattern)); byte(d.bright ? 1 : 0) }
        int(s.sky.spriteW); int(s.sky.spriteH)
        for k in 0...10 { dbl(s.sky.baseRow(Double(k) / 10)) }
        for k in 0...20 { let u = Double(k) / 20; vec(s.sunPosition(u)); vec(s.moonPosition(u)) }
        let phase = s.life.hawkPhase
        for k in 0..<16 { s.life.hawkPhase = Double(k) * 0.9; vec(s.life.hawkSpot(g)) }
        s.life.hawkPhase = phase
        // The meadow.
        int(s.meadow.tufts.count); for t in s.meadow.tufts { int(Int(t.x)); int(Int(t.y)); word(UInt64(t.depth.bitPattern)); byte(t.kind) }
        int(s.meadow.blades.count); for b in s.meadow.blades { dbl(b.x); dbl(b.base); dbl(b.height) }
        int(s.meadow.litter.count); for p in s.meadow.litter { int(Int(p.x)); int(Int(p.y)); byte(p.gold ? 1 : 0) }
        // The creatures' first places.
        for p in s.life.perches { vec(p) }
        for r in s.life.robins { vec(r.p) }
        vec(s.life.hummer); vec(s.life.blue)
        return h
    }

    /// The wide frames the pin holds to `main`: the design's size, the thumbnail's, a phone held sideways,
    /// a square (the last frame that is not tall) and the Pro's largest, each with its own seed; the year
    /// placed in high summer.
    static let wide: [(PixelSize, UInt64)] = [(PixelSize(width: 576, height: 373), 1), (PixelSize(width: 288, height: 187), 2),
                                              (PixelSize(width: 282, height: 130), 3), (PixelSize(width: 300, height: 300), 4),
                                              (PixelSize(width: 864, height: 559), 5)]
}
