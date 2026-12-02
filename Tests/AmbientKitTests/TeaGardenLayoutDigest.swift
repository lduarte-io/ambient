import Foundation
@testable import AmbientKit

// A digest of everything the tea garden's layout places (VX-1100 U2): the backdrop's five byte layers, the
// pond's rows, the rake's lines, the panes, the lantern's window and cap, the bridge's pixels, every crown's
// cells, the fruit, the flowers, the cherry's whips, the click boxes, the koi and the pads, the creatures'
// places, and the geometry's numbers. FNV-1a over their bytes. It reads only what `main` (0d81378) already
// had, so the same file in `main`'s tree gives the digests the wide-frame pin holds this tree to.

enum TeaGardenLayoutDigest {
    static func of(_ s: TeaGarden) -> UInt64 {
        var h: UInt64 = 0xCBF2_9CE4_8422_2325
        func byte(_ b: UInt8) { h = (h ^ UInt64(b)) &* 0x0100_0000_01B3 }
        func word(_ v: UInt64) { for k in 0..<8 { byte(UInt8(truncatingIfNeeded: v >> (8 * UInt64(k)))) } }
        func int(_ v: Int) { word(UInt64(bitPattern: Int64(v))) }
        func dbl(_ v: Double) { word(v.bitPattern) }
        func vec(_ v: Vec2) { dbl(v.x); dbl(v.y) }
        let g = s.garden, geo = s.geo, n = geo.W * geo.H
        for i in 0..<n { byte(g.base.ink[i]); byte(g.kind[i]); byte(g.snowAt[i]); byte(g.rim[i]); byte(g.snowShade[i]) }
        int(g.pondSpans.count); for p in g.pondSpans { int(Int(p.y)); int(Int(p.x0)); int(Int(p.x1)) }
        int(g.rakeLines.count); for l in g.rakeLines { int(Int(l.i)); byte(l.h) }
        int(g.panes.count); for p in g.panes { int(Int(p)) }
        int(g.lanternWindow.count); for p in g.lanternWindow { int(Int(p)) }
        int(g.lanternCap.cx); int(g.lanternCap.bottom); int(g.lanternCap.halfW); int(g.lanternCap.h)
        int(g.bridge.count); for b in g.bridge { int(Int(b.x)); int(Int(b.y)); byte(b.ink); byte(b.top) }
        let p = s.plants
        for cells in [p.maple, p.cherry, p.plum, p.persimmon, p.azalea] {
            int(cells.count)
            for c in cells { int(Int(c.i)); byte(c.shade); byte(c.jit); byte(c.order) }
        }
        for v in p.fruit + p.camellias + p.hydrangeas { vec(v) }
        for st in p.strands { dbl(st.x); dbl(st.top); dbl(st.end); dbl(st.side) }
        vec(p.mapleBox.min); vec(p.mapleBox.max); vec(p.cherryBox.min); vec(p.cherryBox.max)
        for k in s.water.koi { vec(k.p); dbl(k.heading); dbl(k.speed); dbl(k.len) }
        for pad in s.water.pads { vec(pad.p); dbl(pad.r) }
        let c = s.creatures
        vec(c.egretSpot); vec(c.frogSpot); vec(c.frogWater)
        for v in c.perches { vec(v) }
        for l in c.lanes { dbl(l.x); dbl(l.y); dbl(l.reach) }
        int(geo.W); int(geo.H); dbl(geo.u)
        for v in [geo.wallTop, geo.wallRoofBottom, geo.wallBottom, geo.wallRight, geo.mirrorY, geo.eaveY, geo.verandaY, geo.teaPostX, geo.roofLeft] { int(v) }
        for v in [geo.pondC, geo.pondR, geo.isletC, geo.isletR, geo.gravelC, geo.gravelR, geo.lantern, geo.spout, geo.paperLantern, geo.chime] { vec(v) }
        for v in [geo.bridgeX0, geo.bridgeX1, geo.bridgeFootY, geo.bridgeRise] { dbl(v) }
        return h
    }

    /// The wide frames the pin holds to `main`: the design's size, the thumbnail's, a phone held sideways,
    /// and a square (the last frame that is not tall), each with its own seed.
    static let wide: [(PixelSize, UInt64)] = [(PixelSize(width: 576, height: 373), 1), (PixelSize(width: 288, height: 187), 2),
                                              (PixelSize(width: 282, height: 130), 3), (PixelSize(width: 300, height: 300), 4),
                                              (PixelSize(width: 864, height: 559), 5)]
}
