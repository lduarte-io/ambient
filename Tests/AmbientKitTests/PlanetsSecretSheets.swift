import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import AmbientKit

// The secret clicks' contact sheets (VX-1100): a dev aid, off unless AMBIENT_PLANETS_SHEETS names a folder.
//
//   AMBIENT_PLANETS_SHEETS=/abs/dir [AMBIENT_PLANETS_BEFORE=/abs/dir] swift test -c release --filter planetsSecretSheets
//
// Each sheet is the scene (seed 7) driven by scripted clicks, frames through time side by side (wrapping
// at about 1800 px), scaled up by whole numbers only; beside each, `<name>.txt`, one line saying what each
// frame is. AMBIENT_PLANETS_BEFORE names the folder of an earlier run's sheets: the tall frame's figure is
// then also set beside its earlier self (sheet 7).

@Suite struct PlanetsSecretSheets {
    typealias Frame = [UInt32]

    /// A scene, its clock, and its clicks: run on to `t` (seconds), clicking where the script says.
    final class Script {
        let s: PlanetsScene
        let size: PixelSize
        let c: ColorCanvas
        var t = 0.0
        var clicks: [(t: Double, p: Vec2)] = []
        init(size: PixelSize, seed: UInt64 = 7) {
            self.size = size
            s = PlanetsScene(size: size, seed: seed)
            c = ColorCanvas(size: size)
            s.nextFigure = 1e9 // the sky's own timed figures held off, so the sheets show only the summoned
        }
        /// `n` clicks round `p` (a finger's wander), from `t0`, `gap` apart; the time of the last.
        @discardableResult
        func tap(_ p: Vec2, times n: Int, at t0: Double, gap: Double = 0.25) -> Double {
            for k in 0..<n { clicks.append((t0 + Double(k) * gap, p + Vec2(PlanetsTests.wander[k % 10].0, PlanetsTests.wander[k % 10].1))) }
            clicks.sort { $0.t < $1.t }
            return t0 + Double(n - 1) * gap
        }
        func frame(at time: Double) -> Frame {
            let dt = 1.0 / 12
            while t + 1e-9 < time {
                while let first = clicks.first, first.t <= t + 1e-9 {
                    s.pointerClicked(x: first.p.x, y: first.p.y)
                    clicks.removeFirst()
                }
                s.update(dt: dt)
                t += dt
            }
            c.clear(.black)
            s.draw(into: c)
            return Array(c.pixels)
        }
    }

    /// A region of a frame.
    static func crop(_ f: Frame, _ size: PixelSize, x: Int, y: Int, w: Int, h: Int) -> (Frame, PixelSize) {
        var out = Frame(repeating: 0xFF00_0000, count: w * h)
        for yy in 0..<h {
            for xx in 0..<w {
                let sx = x + xx, sy = y + yy
                if sx >= 0, sy >= 0, sx < size.width, sy < size.height { out[yy * w + xx] = f[sy * size.width + sx] }
            }
        }
        return (out, PixelSize(width: w, height: h))
    }

    /// Frames side by side, `scale` × each, a 6 px grey gap, wrapping into rows under `maxWidth` (or of
    /// `columns`, when given).
    static func sheet(_ frames: [Frame], _ size: PixelSize, scale: Int, maxWidth: Int = 1800, columns: Int? = nil) -> (Frame, PixelSize) {
        let gap = 6, fw = size.width * scale, fh = size.height * scale
        let perRow = max(1, min(frames.count, columns ?? (maxWidth + gap) / (fw + gap)))
        let rows = (frames.count + perRow - 1) / perRow
        let W = perRow * fw + (perRow - 1) * gap, H = rows * fh + (rows - 1) * gap
        var out = Frame(repeating: 0xFF3A_3A3A, count: W * H)
        for (i, f) in frames.enumerated() {
            let ox = (i % perRow) * (fw + gap), oy = (i / perRow) * (fh + gap)
            for y in 0..<fh {
                for x in 0..<fw { out[(oy + y) * W + ox + x] = f[(y / scale) * size.width + x / scale] }
            }
        }
        return (out, PixelSize(width: W, height: H))
    }

    /// A PNG read back into frame pixels (an earlier sheet), packed as the canvases pack them.
    static func read(_ url: URL) -> (Frame, PixelSize)? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        let w = img.width, h = img.height
        var px = Frame(repeating: 0, count: w * h)
        let ok = px.withUnsafeMutableBytes { buf -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
            else { return false }
            ctx.interpolationQuality = .none
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? (px.map { $0 | 0xFF00_0000 }, PixelSize(width: w, height: h)) : nil
    }

    static func write(_ img: (Frame, PixelSize), to url: URL) {
        var px = img.0
        let cg = px.withUnsafeMutableBufferPointer { FrameImage.rgb($0, size: img.1) }
        guard let cg, let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(d, cg, nil)
        CGImageDestinationFinalize(d)
    }

    @Test func planetsSecretSheets() throws {
        guard let path = ProcessInfo.processInfo.environment["AMBIENT_PLANETS_SHEETS"] else { return }
        let dir = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func save(_ name: String, _ img: (Frame, PixelSize), _ caption: String) throws {
            Self.write(img, to: dir.appendingPathComponent("\(name).png"))
            try (caption + "\n").write(to: dir.appendingPathComponent("\(name).txt"), atomically: true, encoding: .utf8)
            print("sheet \(name): \(img.1.width)x\(img.1.height)")
        }
        let wide = PixelSize(width: 576, height: 373), tall = PlanetsTests.phone

        /// Five clicks at `p`; the frames: half a second before the fifth, then by the summoned figure's own
        /// phases (gathering, drawing, drawn, fading, gone); and, with `zoom`, its drawing and its fade up close.
        func five(_ name: String, _ size: PixelSize, seed: UInt64, at p: Vec2, zoom: Int?, _ what: String) throws {
            let k = Script(size: size, seed: seed)
            let t5 = k.tap(p, times: 5, at: 1)
            var frames = [k.frame(at: t5 - 0.5), k.frame(at: t5 + 0.1)]
            let g = try #require(k.s.figures.summoned.first)
            let draw = g.drawing.total / (PlanetsConstellations.drawSpeed * k.s.figures.summonUnit)
            let hold = PlanetsConstellations.summonHold, fade = PlanetsConstellations.summonFade
            let st = PlanetsTests.screenStars(k.s, g)
            let box = (st.map(\.x).min()! - 10, st.map(\.y).min()! - 10, st.map(\.x).max()! + 10, st.map(\.y).max()! + 10)
            let zt = [0.2, 0.4, 0.6, 0.8].map { t5 + $0 * draw } + [t5 + draw + 1]
            // Its fade, at each step of its lines' inks (R-U1-3): starMid, starMid, starDim, gone.
            let zf = [0.15, 0.45, 0.7, 0.9].map { t5 + draw + hold + $0 * fade }
            let times = [t5 + draw * 0.5, t5 + draw + 1.5, t5 + draw + hold + fade * 0.5, t5 + draw + hold + fade + 0.5]
            var zoomed: [Frame] = [frames[1]]
            for t in Array(Set(zt + zf + times)).sorted() where t > t5 + 0.1 {
                let f = k.frame(at: t)
                if zt.contains(t) || zf.contains(t) { zoomed.append(f) }
                if times.contains(t) { frames.append(f) }
            }
            let c = PlanetsTests.boxCentre(st)
            let fig = ["the koi", "the heart", "the rocket", "the cat", "the dipper", "the W", "the swan", "the ringed planet", "the crown"][g.figure]
            try save(name, Self.sheet(frames, size, scale: 1),
                     "\(what) Seed \(seed); the sky's own timed figures held off so only the summoned one shows. Frames in reading order: 0.5 s before the fifth click (four clicks in: only their own shooting stars, sparks, the pointer's star) · 0.1 s after the fifth (\(fig)'s first star flares, the rest gather faint) · " +
                     String(format: "%.1f s (drawing itself, line by line) · %.1f s (drawn, holding; it holds %g s) · %.1f s (half-way through its %g s fade) · %.1f s (gone, its stars too)", draw * 0.5, draw + 1.5, hold, draw + hold + fade * 0.5, fade, draw + hold + fade + 0.5) +
                     ". Its box is centred at (\(Int(c.x)), \(Int(c.y))), the clicks' middle at (\(Int(p.x)), \(Int(p.y)))")
            if let zoom {
                let w = box.2 - box.0 + 1, h = box.3 - box.1 + 1
                let crops = zoomed.map { Self.crop($0, size, x: box.0, y: box.1, w: w, h: h).0 }
                try save(name + "-zoom", Self.sheet(crops, PixelSize(width: w, height: h), scale: zoom),
                         "The same figure up close (×\(zoom), the \(w) × \(h) px round it): " +
                         ([0.1] + zt.map { $0 - t5 }).map { String(format: "%.1f s", $0) }.joined(separator: " · ") +
                         " after the fifth click — the lines draw star to star, each star flaring as its line reaches it, in starMid (one step brighter than the sky's own figures' starDim); then its fade, " +
                         zip(zf.map { $0 - t5 }, ["lines starMid, the sky's own are starMid here too", "lines starMid (the sky's starDim)", "lines starDim (the sky's starFaint)", "lines gone, its stars dimming"]).map { String(format: "%.1f s (%@)", $0.0, $0.1) }.joined(separator: " · ") + ".")
            }
        }

        // 1. Five on open sky, wide.
        try five("1-five-open-sky-576x373", wide, seed: 7, at: Vec2(69.5, 75.5), zoom: 3,
                 "Five clicks on open sky at (69, 75), a finger's wander apart, 0.25 s apart.")

        // 2. On the giant's face, and on its rings, wide.
        do {
            var frames: [Frame] = []
            var lines: [String] = []
            for (kind, seed) in [("face", UInt64(7)), ("rings", 3)] {
                let k = Script(size: wide, seed: seed)
                let want: (UInt8) -> Bool = kind == "face"
                    ? { $0 & (PlanetsPixel.disc | PlanetsPixel.anyRing) == PlanetsPixel.disc }
                    : { $0 & PlanetsPixel.ring != 0 && $0 & PlanetsPixel.disc == 0 }
                let at = try #require(PlanetsTests.giantPixel(k.s, want))
                let p = Vec2(Double(at.x) + 0.5, Double(at.y) + 0.5)
                let t5 = k.tap(p, times: 5, at: 1)
                frames.append(k.frame(at: t5 - 0.05))
                frames.append(k.frame(at: t5 + 0.6))
                let g = try #require(k.s.figures.summoned.first)
                let draw = g.drawing.total / (PlanetsConstellations.drawSpeed * k.s.figures.summonUnit)
                frames.append(k.frame(at: t5 + draw + 1.5))
                let c = PlanetsTests.boxCentre(PlanetsTests.screenStars(k.s, g))
                lines.append("\(kind) (seed \(seed)): clicks at (\(at.x), \(at.y)) — just before the fifth (the clicks' own \(kind == "face" ? "lightning in the clouds" : "light running round the ringlet")) · 0.6 s after the fifth (the figure gathering in the nearest clear sky, its box centred at (\(Int(c.x)), \(Int(c.y))), \(Int(c.distance(to: p))) px away) · " + String(format: "%.1f s after (drawn, holding)", draw + 1.5))
            }
            try save("2-five-on-the-giant-576x373", Self.sheet(frames, wide, scale: 1),
                     "Five clicks on the giant, where a figure would be hidden; the sky's own timed figures held off. Top row " + lines[0] + "; bottom row " + lines[1] + ".")
        }

        // 3. Near a corner: wide (top right), and the tall frame (bottom left).
        for (size, seed, p, corner) in [(wide, UInt64(2), Vec2(573.5, 2.5), "the top right corner (573, 2)"),
                                        (tall, 5, Vec2(2.5, 630.5), "the bottom left corner (2, 630) of a phone's tall frame")] {
            let k = Script(size: size, seed: seed)
            let t5 = k.tap(p, times: 5, at: 1)
            var frames = [k.frame(at: t5 + 0.3)]
            let g = try #require(k.s.figures.summoned.first)
            let draw = g.drawing.total / (PlanetsConstellations.drawSpeed * k.s.figures.summonUnit)
            let hold = PlanetsConstellations.summonHold
            frames.append(k.frame(at: t5 + draw + 1.5))
            frames.append(k.frame(at: t5 + draw + hold - 0.5))
            let st = PlanetsTests.screenStars(k.s, g)
            try save("3-five-at-a-corner-\(size.width)x\(size.height)", Self.sheet(frames, size, scale: 1),
                     "Five clicks at \(corner), seed \(seed); the sky's own timed figures held off: 0.3 s after the fifth · " +
                     String(format: "%.1f s (drawn: as near the corner as its margins allow, whole) · %.1f s (the end of its hold: a few pixels further left, the sky's drift, still whole — its stars span x %d…%d, y %d…%d of %d × %d)", draw + 1.5, draw + hold - 0.5, st.map(\.x).min()!, st.map(\.x).max()!, st.map(\.y).min()!, st.map(\.y).max()!, size.width, size.height) + ".")
        }

        // 4. The tall frame: five on its sky, and up close at four device pixels a scene pixel (the phone's).
        try five("4-five-tall-293x633", tall, seed: 9, at: Vec2(146.5, 88.5), zoom: 4,
                 "A phone's tall frame (293 × 633), five clicks at (146, 88).")

        // 5. Ten, wide and tall: from the tenth click until the rocket has gone.
        for (size, seed) in [(wide, UInt64(7)), (tall, 4)] {
            let k = Script(size: size, seed: seed)
            k.s.nextRocket = 1e9
            let p = Vec2((Double(size.width) * 0.3).rounded(.down) + 0.5, (Double(size.height) * 0.2).rounded(.down) + 0.5)
            let t10 = k.tap(p, times: 10, at: 1)
            let after = [0.1, 0.6, 1.5, 3, 5, 8]
            let frames = after.map { k.frame(at: t10 + $0) }
            try save("5-ten-\(size.width)x\(size.height)", Self.sheet(frames, size, scale: 1),
                     "Ten clicks at (\(Int(p.x)), \(Int(p.y))), 0.25 s apart (the figure formed at the fifth), seed \(seed), the passing rocket held off; after the tenth: " +
                     after.map { String(format: "%g s", $0) }.joined(separator: " · ") +
                     " — the rocket (its own drawing, twice the passing one's length) lifts off from the place in a puff of stardust, gathers speed (to \(Int((k.s.visitors.unit * 58).rounded())) px/s or so, the passing rocket's is \(Int((k.s.visitors.unit * 20).rounded()))), its trail of exhaust behind it, and is gone off the far side by the last frame (at 7.5 s its nose can still be at the edge: the drawing is twice the passing one's length).")
        }

        // 6. The two rockets up close, ×4 unsmoothed (R-U1-5): the passing rocket's drawing and the summoned
        //    rocket's, alone on the night sky through their flames' four frames; then both in flight in the
        //    same sky, the same moments side by side.
        do {
            let cw = 72, ch = 36
            func alone(passing: Bool, flick: Int) -> Frame {
                let v = PlanetsVisitors(size: PixelSize(width: cw, height: ch), unit: 1)
                let r = PlanetsRocket(x: Double(cw) / 2 + 4, y: Double(ch) / 2, dir: 1, speed: 0, bob: 0)
                if passing { v.rocket = r } else { v.liftOffs = [PlanetsVisitors.LiftOff(rocket: r, v: 0)] }
                let c = PlanetsCanvas(width: cw, height: ch)
                v.drawNear(into: c, time: Double(flick) / 14 + 0.01)
                return (0..<(cw * ch)).map { PlanetsInk.packed[Int(c.px[$0])] }
            }
            var frames = (0..<4).map { alone(passing: true, flick: $0) } + (0..<4).map { alone(passing: false, flick: $0) }
            let k = Script(size: wide, seed: 7)
            k.s.nextRocket = 1e9
            var d = PlanetsDice(seed: 3)
            k.s.visitors.launchRocket(dice: &d)
            let p = Vec2(160.5, 60.5)
            let t10 = k.tap(p, times: 10, at: 5)
            let after = [0.2, 1.0, 2.0, 3.0]
            func around(_ f: Frame, _ r: PlanetsRocket) -> Frame {
                let x = Int(r.x.rounded(.down)), y = Int((r.y + k.s.visitors.rocketBob(r)).rounded(.down))
                return Self.crop(f, wide, x: r.dir > 0 ? x - 44 : x - 27, y: y - ch / 2, w: cw, h: ch).0
            }
            for t in after {
                let f = k.frame(at: t10 + t)
                let passing = try #require(k.s.visitors.rocket), mine = try #require(k.s.visitors.liftOffs.first)
                frames += [around(f, passing), around(f, mine.rocket)]
            }
            try save("6-the-rockets-up-close", Self.sheet(frames, PixelSize(width: cw, height: ch), scale: 4, columns: 4),
                     "The two rockets at ×4, unsmoothed, the same scale (R-U1-5). Top row: the passing rocket's drawing (14 × 9 px, unchanged), alone, through its flame's four frames; second row: the summoned rocket's own drawing (29 × 17 px), the same. Then both in flight in one sky (seed 7, wide, ten clicks at (160, 60)), each pair the passing rocket then the summoned one at the same moment: " +
                     after.map { String(format: "%g s", $0) }.joined(separator: " · ") + " after the tenth click (the summoned one in its puff, gathering speed, at speed with its trail).")
        }

        // 7. The tall frame's figure before and after (R-U1-2, R-U1-3): sheet 4's moment (drawn, holding),
        //    the earlier run's frame beside this one's, the same region, at ×1 and at the phone's ×4.
        if let before = ProcessInfo.processInfo.environment["AMBIENT_PLANETS_BEFORE"],
           let old = Self.read(URL(fileURLWithPath: before).appendingPathComponent("4-five-tall-293x633.png")) {
            let k = Script(size: tall, seed: 9)
            let t5 = k.tap(Vec2(146.5, 88.5), times: 5, at: 1)
            _ = k.frame(at: t5 + 0.1)
            let g = try #require(k.s.figures.summoned.first)
            let draw = g.drawing.total / (PlanetsConstellations.drawSpeed * k.s.figures.summonUnit)
            let now = k.frame(at: t5 + draw + 1.5)
            // The earlier sheet's fourth frame (drawn, holding), at the same moment of the same clicks and seed.
            let was = Self.crop(old.0, old.1, x: 3 * (tall.width + 6), y: 0, w: tall.width, h: tall.height).0
            try save("7-tall-before-after-293x633", Self.sheet([was, now], tall, scale: 1),
                     String(format: "A phone's tall frame (293 × 633), seed 9, five clicks at (146, 88), %.1f s after the fifth (drawn, holding): left, as first built (the scene's own scale, lines starDim — the earlier run's sheet 4); right, now (sized by the short side, 1.54×; lines starMid).", draw + 1.5))
            let st = PlanetsTests.screenStars(k.s, g)
            let (x0, y0) = (st.map(\.x).min()! - 14, st.map(\.y).min()! - 14)
            let (w, h) = (st.map(\.x).max()! + 15 - x0, st.map(\.y).max()! + 15 - y0)
            try save("7-tall-before-after-293x633-zoom", Self.sheet([Self.crop(was, tall, x: x0, y: y0, w: w, h: h).0, Self.crop(now, tall, x: x0, y: y0, w: w, h: h).0],
                                                                    PixelSize(width: w, height: h), scale: 4),
                     "The same two frames up close, the same \(w) × \(h) px region, ×4 (the phone's own four device pixels a scene pixel): left as first built, right now.")
        }
    }
}
