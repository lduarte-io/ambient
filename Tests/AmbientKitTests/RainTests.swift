import Foundation
import Testing
@testable import AmbientKit

/// One rain scene's frame as the Director would show it: drawn, then ordered-dithered to 0 / 255.
private func rendered(_ scene: RainWindow, _ canvas: Canvas, _ frame: UnsafeMutableBufferPointer<UInt8>) {
    canvas.clear()
    scene.draw(into: canvas)
    canvas.dither(into: frame)
}

@Suite struct RainTests {
    let size = PixelSize(width: 576, height: 373)

    @Test func theSameSeedRainsTheSameRain() {
        let small = PixelSize(width: 288, height: 187)
        let a = RainWindow(size: small, seed: 42), b = RainWindow(size: small, seed: 42)
        let other = RainWindow(size: small, seed: 43)
        let canvas = Canvas(size: small)
        let fa = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: small.count)
        let fb = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: small.count)
        defer { fa.deallocate(); fb.deallocate() }
        for step in 0..<SoakLength.count(12 * 40, floor: 120) {
            a.update(dt: 1.0 / 12)
            b.update(dt: 1.0 / 12)
            other.update(dt: 1.0 / 12)
            if step == 100 {
                // The pointer is part of the determinism: the same strokes and taps, the same pane.
                for s in [a, b] {
                    s.pointerMoved(x: 40, y: 60)
                    s.pointerMoved(x: 90, y: 75)
                    s.pointerClicked(x: 150, y: 90)
                }
            }
            guard step % 60 == 59 else { continue }
            rendered(a, canvas, fa)
            rendered(b, canvas, fb)
            #expect(Array(fa) == Array(fb))
        }
        #expect(a.beads.count == b.beads.count)
        rendered(other, canvas, fb)
        #expect(Array(fa) != Array(fb))
    }

    @Test func itRunsThroughTheDirectorAsOneBit() {
        let d = Director(size: PixelSize(width: 240, height: 156), config: AmbientConfig(), seed: 7, start: "rain", stay: true)
        #expect(d.currentName == "rain")
        var pointer = WanderPointer(size: d.size, seed: 7)
        for _ in 0..<(12 * 20) {
            pointer.drive(d, dt: 1.0 / 12)
            d.step(dt: 1.0 / 12)
        }
        #expect(d.frame32.allSatisfy { $0 == 0xFF00_0000 || $0 == 0xFFFF_FFFF })
        #expect(d.frame32.contains(0xFFFF_FFFF))
    }

    /// The scene writes hard black and white itself (its own grain), so the Director's dither changes
    /// nothing.
    @Test func everyPixelIsExactlyBlackOrWhite() {
        let scene = RainWindow(size: PixelSize(width: 240, height: 156), seed: 5)
        let canvas = Canvas(size: scene.size)
        scene.pointerMoved(x: 30, y: 30)
        scene.pointerMoved(x: 80, y: 60)
        scene.pointerClicked(x: 120, y: 80)
        for _ in 0..<24 { scene.update(dt: 1.0 / 12) }
        canvas.clear()
        scene.draw(into: canvas)
        #expect(canvas.pixels.allSatisfy { $0 == 0 || $0 == 1 })
    }

    /// Rail 8 on the scene itself (before the host's orbit): sampled every 5 s for 20 minutes, no pixel is
    /// lit in nearly every sample.
    @Test func nothingBrightStaysStill() {
        let size = PixelSize(width: 288, height: 187)
        let scene = RainWindow(size: size, seed: 3)
        let canvas = Canvas(size: size)
        let frame = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: size.count)
        defer { frame.deallocate() }
        var lit = [Int](repeating: 0, count: size.count)
        let samples = SoakLength.count(240)
        for _ in 0..<samples {
            for _ in 0..<60 { scene.update(dt: 1.0 / 12) }
            rendered(scene, canvas, frame)
            for i in 0..<lit.count where frame[i] == 255 { lit[i] += 1 }
        }
        let worst = Double(lit.max() ?? 0) / Double(samples)
        print("rain nothingBrightStaysStill: worst pixel lit in \(Int(worst * 100))% of samples")
        if SoakLength.provesBars { #expect(worst < 0.5, "a pixel was lit in \(Int(worst * 100))% of samples") }
    }

    @Test func theFingertipWipesTheMistAndItMistsOverAgain() {
        let scene = RainWindow(size: size, seed: 9)
        let w = size.width
        // A stroke across the upper pane, in small steps as a hand would make it.
        let y = 70.0
        func clarityAlongTheStroke() -> Float {
            var sum: Float = 0
            for x in stride(from: 120, through: 320, by: 4) { sum += min(1, scene.clarity[Int(y) * w + x]) }
            return sum / 51
        }
        let before = clarityAlongTheStroke()
        #expect(before < 0.5)
        for x in stride(from: 100.0, through: 340, by: 6) { scene.pointerMoved(x: x, y: y) }
        #expect(clarityAlongTheStroke() > 0.99)
        // Off the stroke the mist is untouched by it.
        #expect(scene.clarity[(Int(y) + 30) * w + 60] <= 1.4)

        // The stand-in: a fingertip's print at the pointer while it moves, gone once it has left.
        let canvas = Canvas(size: size)
        func ringPixels() -> Int {
            canvas.clear()
            scene.draw(into: canvas)
            var n = 0
            for dy in -8...8 { for dx in -8...8 where canvas.value(340 + dx, Int(y) + dy) == 1 { n += 1 } }
            return n
        }
        let withFinger = ringPixels()
        scene.pointerLeft()
        #expect(withFinger > ringPixels() + 10)

        // Clear glass shows the night, not the mist: far fewer lit grains along the stroke than beside it.
        // And it mists over again: within three minutes the stroke is as it was.
        for _ in 0..<(12 * 20) { scene.update(dt: 1.0 / 12) }
        #expect(clarityAlongTheStroke() > 0.6)
        for _ in 0..<SoakLength.count(12 * 160) { scene.update(dt: 1.0 / 12) }
        if SoakLength.provesBars { #expect(clarityAlongTheStroke() < before + 0.35) } // within three minutes: release's
    }

    @Test func aWipeGathersWaterThatDrips() {
        let scene = RainWindow(size: size, seed: 21)
        let ready = scene.beads.filter { $0.wake.isFinite }.count
        for x in stride(from: 60.0, through: 500, by: 5) { scene.pointerMoved(x: x, y: 120) }
        #expect(scene.beads.filter { $0.wake.isFinite }.count > ready + 5)
    }

    @Test func aTapShakesTheBeadsAroundItLoose() {
        let tapped = RainWindow(size: size, seed: 15), quiet = RainWindow(size: size, seed: 15)
        tapped.pointerClicked(x: 280, y: 150)
        #expect(tapped.taps.count == 1)
        let loosened = tapped.beads.filter { $0.loose }
        #expect(loosened.count > 5)
        for b in loosened { #expect(hypot(Double(b.x) - 280, Double(b.y) - 150) < 85 * tapped.unit + 1) }
        var most = 0, mostQuiet = 0
        for _ in 0..<(12 * 2) {
            tapped.update(dt: 1.0 / 12)
            quiet.update(dt: 1.0 / 12)
            most = max(most, tapped.runners.count)
            mostQuiet = max(mostQuiet, quiet.runners.count)
        }
        #expect(most >= mostQuiet + 2)
        #expect(tapped.taps.isEmpty)
    }

    @Test func nonsenseFromThePointerIsHarmless() {
        let scene = RainWindow(size: PixelSize(width: 200, height: 130), seed: 2)
        scene.pointerMoved(x: .nan, y: 3)
        scene.pointerMoved(x: -5000, y: 9000)
        scene.pointerMoved(x: 1e12, y: -1e12)
        scene.pointerClicked(x: .infinity, y: 0)
        scene.pointerClicked(x: -40, y: 400)
        scene.pointerLeft()
        scene.update(dt: 1.0 / 12)
        let canvas = Canvas(size: scene.size)
        scene.draw(into: canvas)
        #expect(scene.clarity.allSatisfy { $0.isFinite })
    }

    @Test func showersComeAndGoAndThePaneStaysWithinItsBounds() {
        let scene = RainWindow(size: size, seed: 11)
        var heaviest = 0.0, lightest = 1.0, mostRunners = 0, sawCar = false, sawFlicker = false, flashes = 0
        for _ in 0..<SoakLength.count(12 * 1800) {
            scene.update(dt: 1.0 / 12)
            heaviest = max(heaviest, scene.intensity)
            lightest = min(lightest, scene.intensity)
            mostRunners = max(mostRunners, scene.runners.count)
            sawCar = sawCar || scene.car != nil
            sawFlicker = sawFlicker || scene.gain < 1
            if scene.sinceFlash == 0 { flashes += 1 }
            #expect(scene.beads.count <= RainWindow.beadCap)
            #expect(scene.runners.count <= RainWindow.runnerCap)
        }
        if SoakLength.provesBars { // what half an hour brings: release's
            #expect(heaviest > 0.6)
            #expect(lightest < 0.3)
            #expect(mostRunners > 8)
            #expect(sawCar)
            #expect(sawFlicker)
        }
        // Sheet lightning is rare: only the heaviest showers bring it, a few flashes at most in each.
        #expect(flashes < 40)
        for b in scene.beads { #expect(b.x.isFinite && b.y.isFinite && b.r > 0 && b.r < 10) }
        for r in scene.runners { #expect(r.x.isFinite && r.y.isFinite && r.r > 0 && r.r < 10) }
        #expect(!scene.beads.isEmpty)
    }

    @Test(arguments: [PixelSize(width: 480, height: 310), PixelSize(width: 490, height: 319), PixelSize(width: 600, height: 400)])
    func itFitsEveryScreen(size: PixelSize) {
        let scene = RainWindow(size: size, seed: 4)
        let canvas = Canvas(size: size)
        for _ in 0..<SoakLength.count(12 * 30) { scene.update(dt: 1.0 / 12) }
        scene.draw(into: canvas)
        let lit = canvas.pixels.reduce(0) { $0 + ($1 == 1 ? 1 : 0) }
        // A night scene: mostly dark, never empty.
        #expect(lit > size.count / 50)
        #expect(lit < size.count / 2)
        // The lamp is in the picture wherever the view has drifted.
        let lamp = scene.lampInScene
        #expect(lamp.x > 0 && lamp.x < Double(size.width) && lamp.y > 0 && lamp.y < Double(size.height))
    }

    /// A running drop leaves a bright line down the middle of its trail; as it dries it breaks into beads
    /// (some of it unlit while some is still lit), and then it is gone.
    @Test func aRunningDropLeavesAWetLineThatBreaksIntoBeadsAndDries() {
        let scene = RainWindow(size: size, seed: 31)
        scene.beads.removeAll()
        scene.runners.removeAll()
        scene.film.update(repeating: 0)
        scene.runners.append(RainRunner(x: 300, y: 40, r: 5, vy: 40, seed: 3, noiseT: 0, stopR: 2.9, nextBead: 99, loose: false))
        var travelled = 0.0
        for _ in 0..<(12 * 3) {
            let before = scene.runners.first?.y ?? 0
            scene.update(dt: 1.0 / 12)
            travelled += (scene.runners.first?.y ?? before) - before
        }
        #expect(travelled > 20)
        // The line behind the drop (the drop itself, and a little above it, is drawn over its line).
        let head = scene.runners.first.map { Int($0.y - $0.tail - $0.r) - 3 } ?? size.height
        let wet = (0..<size.count).filter { scene.film[$0] > 0.5 && $0 / size.width < head }
        #expect(wet.count > 15)
        // Fresh, the line is one clean thread: its wet pixels drawn bright (but where a new drop lands).
        let canvas = Canvas(size: size)
        func litOnTheLine(_ cells: [Int]) -> Int {
            canvas.clear()
            scene.draw(into: canvas)
            return cells.filter { canvas.pixels[$0] == 1 }.count
        }
        #expect(litOnTheLine(wet) * 10 >= wet.count * 9)
        // A few seconds on it has broken: some of it lit, some not.
        for _ in 0..<(12 * 7) { scene.update(dt: 1.0 / 12) }
        let broken = litOnTheLine(wet)
        #expect(broken > 0 && broken < wet.count)
        // And it dries away.
        for _ in 0..<(12 * Int(RainWindow.filmSeconds)) { scene.update(dt: 1.0 / 12) }
        #expect(wet.filter { scene.film[$0] > 0 }.count * 20 < wet.count)
    }

    /// Through wiped glass the night is sharp: wiping over the lamp shows its bulb as a hard point and
    /// takes away the mist's halo around it.
    @Test func theWipedGlassShowsTheNightSharp() {
        let scene = RainWindow(size: size, seed: 12)
        scene.beads.removeAll()
        scene.runners.removeAll()
        let canvas = Canvas(size: size)
        let lamp = scene.lampInScene
        // Lit pixels in a ring around the bulb.
        func haloLit(_ inner: Double, _ outer: Double) -> Int {
            canvas.clear()
            scene.draw(into: canvas)
            var n = 0
            let reach = Int(outer) + 1
            for dy in -reach...reach {
                for dx in -reach...reach {
                    let d = (Double(dx * dx + dy * dy)).squareRoot()
                    if d > inner, d < outer, canvas.value(ifloor(lamp.x) + dx, ifloor(lamp.y) + dy) == 1 { n += 1 }
                }
            }
            return n
        }
        let mistedNear = haloLit(5, 12), mistedFar = haloLit(12, 26)
        // Three passes, the last through the lamp itself (the water each gathers hangs below it).
        for k in 0...40 { scene.pointerMoved(x: lamp.x - 40 + Double(k) * 2, y: lamp.y - 12) }
        for k in 0...40 { scene.pointerMoved(x: lamp.x + 40 - Double(k) * 2, y: lamp.y + 12) }
        for k in 0...40 { scene.pointerMoved(x: lamp.x - 40 + Double(k) * 2, y: lamp.y) }
        scene.pointerLeft()
        let wipedNear = haloLit(5, 12), wipedFar = haloLit(12, 26)
        #expect(wipedNear * 3 < mistedNear * 2, "near the bulb: \(mistedNear) misted, \(wipedNear) wiped")
        #expect(wipedFar * 5 < mistedFar * 4, "further out: \(mistedFar) misted, \(wipedFar) wiped")
        #expect(canvas.value(ifloor(lamp.x), ifloor(lamp.y)) == 1)
    }

    /// A fingertip pushes the mist aside: a stroke leaves fine droplets along both its edges, and none in it.
    @Test func aStrokeLeavesDropletsAlongBothEdges() {
        let scene = RainWindow(size: size, seed: 8)
        scene.beads.removeAll()
        scene.runners.removeAll()
        for x in stride(from: 100.0, through: 400, by: 4) { scene.pointerMoved(x: x, y: 200) }
        let R = scene.fingerRadius
        let along = scene.beads.filter { $0.x > 130 && $0.x < 370 }
        let above = along.filter { Double($0.y) < 200 - R + 0.4 && Double($0.y) > 200 - R - 2 }
        let below = along.filter { Double($0.y) > 200 + R - 0.4 && Double($0.y) < 200 + R + 2 }
        #expect(above.count > 25)
        #expect(below.count > 25)
        #expect(!along.contains { abs(Double($0.y) - 200) < R - 1 })
    }

    /// Sheet lightning lights the sky: the pane is far brighter for a moment, and then it is as it was.
    @Test func lightningLightsTheSkyForAMoment() {
        let scene = RainWindow(size: size, seed: 6)
        let canvas = Canvas(size: size)
        func lit() -> Int {
            canvas.clear()
            scene.draw(into: canvas)
            return canvas.pixels.reduce(0) { $0 + ($1 == 1 ? 1 : 0) }
        }
        let calm = lit()
        scene.sinceFlash = 0
        let flashed = lit()
        #expect(flashed > calm + size.count / 20)
        scene.sinceFlash = 2
        #expect(abs(lit() - calm) < size.count / 100)
    }

    /// A large bead reads as water: a crisp rim, a dark belly, a bright highlight on its upper side toward
    /// the lamp, and the lamp itself tiny and upside down — a glint on the side away from the lamp.
    @Test func aLargeBeadReadsAsWater() {
        let scene = RainWindow(size: size, seed: 17)
        scene.beads.removeAll()
        scene.runners.removeAll()
        scene.film.update(repeating: 0)
        let lamp = scene.lampInScene
        // Down and to one side of the lamp, out of its glow.
        let bx = (lamp.x > Double(size.width) / 2 ? lamp.x - 150 : lamp.x + 150).rounded() + 0.3
        let by = (lamp.y + 120).rounded() + 0.3
        scene.beads.append(RainBead(x: Float(bx), y: Float(by), r: 4.5, crit: 9, age: 5, wake: .infinity,
                                    shine: 0.5, loose: false))
        let canvas = Canvas(size: size)
        canvas.clear()
        scene.draw(into: canvas)
        let cx = ifloor(bx), cy = ifloor(by)
        var art = ""
        for dy in -6...6 {
            for dx in -6...6 { art += canvas.value(cx + dx, cy + dy) == 1 ? "#" : "." }
            art += "\n"
        }
        print("rain aLargeBeadReadsAsWater (lamp \(lamp.x > bx ? "right" : "left")):\n" + art)
        // The rim: lit all round; the black margin outside it.
        #expect(canvas.value(cx, cy - 4) == 1 && canvas.value(cx - 4, cy) == 1 && canvas.value(cx + 4, cy) == 1)
        #expect(canvas.value(cx, cy - 6) == 0)
        // The belly's middle is dark.
        #expect(canvas.value(cx, cy) == 0)
        // A highlight in the upper half, on the lamp's side; a glint in the lower half on the other side.
        let toward = lamp.x > bx ? 1 : -1
        var high = 0, glint = 0
        for dy in -3...(-1) { for dx in 0...3 where canvas.value(cx + toward * dx, cy + dy) == 1 { high += 1 } }
        for dy in -2...2 { for dx in 1...3 where canvas.value(cx - toward * dx, cy + dy) == 1 { glint += 1 } }
        #expect(high >= 1)
        #expect(glint >= 1)
    }

    /// Plan §5's click storm: 400 taps scattered over 20 simulated seconds leave the pane working — every
    /// list within its cap — and, after a settle, one more tap still answers: its ring shows, and the beads
    /// nearest it are shaken loose and run, where the same pane untapped has none running there.
    @Test func aClickStormLeavesTheGlassAnswering() {
        let small = PixelSize(width: 288, height: 187)
        let tapped = RainWindow(size: small, seed: 23), quiet = RainWindow(size: small, seed: 23)
        var pick = SplitMix64(seed: 99)
        for k in 0..<400 {
            let x = pick.range(0, Double(small.width)), y = pick.range(0, Double(small.height))
            for s in [tapped, quiet] { s.pointerClicked(x: x, y: y) }
            if k % 2 == 1 { for s in [tapped, quiet] { s.update(dt: 0.1) } }
            for s in [tapped, quiet] {
                #expect(s.beads.count <= RainWindow.beadCap)
                #expect(s.runners.count <= RainWindow.runnerCap)
                #expect(s.taps.count <= RainWindow.tapCap)
                #expect(s.nearest.count <= RainWindow.tapLoosens)
            }
        }
        // A settle: the rain goes on, beads gather again.
        for _ in 0..<(12 * 15) { for s in [tapped, quiet] { s.update(dt: 1.0 / 12) } }
        // Fill the runners to the brim, so the last tap must make its own room.
        while tapped.runners.count < RainWindow.runnerCap {
            let r = RainRunner(x: 10, y: 20, r: 2.0, vy: 0, seed: 1, noiseT: 0, stopR: 0.1, nextBead: 99, loose: false)
            for s in [tapped, quiet] { s.runners.append(r) }
        }
        let at = Vec2(150, 90)
        // Beads to be shaken: a few set down round the spot (the storm may have left it bare).
        for k in 0..<5 {
            let a = Double(k) * 1.3
            let b = RainBead(x: Float(at.x + cos(a) * 16), y: Float(at.y + sin(a) * 16), r: 2.0, crit: 9, age: 5,
                             wake: .infinity, shine: 0.5, loose: false)
            for s in [tapped, quiet] { s.beads.append(b) }
        }
        tapped.pointerClicked(x: at.x, y: at.y)
        #expect(tapped.taps.count == 1)
        func runningNear(_ s: RainWindow) -> Int {
            s.runners.filter { $0.loose && abs($0.x - at.x) < 30 && $0.y > at.y - 30 && $0.y < at.y + 60 }.count
        }
        var most = 0, mostQuiet = 0
        let canvas = Canvas(size: small)
        let fa = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: small.count)
        let fb = UnsafeMutableBufferPointer<UInt8>.allocate(capacity: small.count)
        defer { fa.deallocate(); fb.deallocate() }
        var differed = false
        for _ in 0..<12 {
            for s in [tapped, quiet] { s.update(dt: 1.0 / 12) }
            most = max(most, runningNear(tapped))
            mostQuiet = max(mostQuiet, runningNear(quiet))
            rendered(tapped, canvas, fa)
            rendered(quiet, canvas, fb)
            differed = differed || Array(fa) != Array(fb)
            #expect(tapped.runners.count <= RainWindow.runnerCap)
        }
        #expect(differed)
        #expect(most >= 3, "the last tap set \(most) beads running")
        #expect(mostQuiet == 0)
    }
}
