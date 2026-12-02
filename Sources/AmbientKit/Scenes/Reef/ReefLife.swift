import Foundation

// The order things happen and are drawn in, back to front, and who frightens whom.

extension ReefScene {
    func updateLife(_ dt: Double) {
        updateSwimmers(dt)
        updateRovers(dt)
        updateDwellers(dt)
        updateClam(dt)
    }

    /// What the small fish flee, besides a fast pointer: the shark most of all, a turtle a little.
    func gatherLifeThreats() {
        if let s = shark {
            threats.append(ReefThreat(p: s.p + Vec2(s.right ? 14 : -14, 0), radius: 56 * u, force: 640))
        }
        for t in turtles { threats.append(ReefThreat(p: t.p, radius: 20 * u, force: 240)) }
    }

    /// A click, after its food has dropped: whoever is near takes fright.
    func clicked(_ at: Vec2) {
        if at.distance(to: octopus.p) < 44 * u { startleOctopus(from: at) }
        for i in crabs.indices where at.distance(to: Vec2(crabs[i].x, crabs[i].y)) < 40 * u {
            if crabs[i].hermit { crabs[i].tucked = 3 } else {
                crabs[i].alarm = 1.5
                crabs[i].goal = clamp(crabs[i].x + (crabs[i].x > at.x ? 60 : -60) * u, 10, bounds.x - 10)
            }
        }
        if at.distance(to: Vec2(set.clam.x, set.clam.y)) < 40 * u, clam.shutFor <= 0 { clam.untilSnap = 0 }
        if at.distance(to: Vec2(set.eelHole.x, set.eelHole.y)) < 40 * u, eel.mode != .lurk { eel.mode = .retreat }
        for i in gardenEels.indices where abs(gardenEels[i].x - at.x) < 50 * u { gardenEels[i].shy = 3 }
    }

    /// Far off in the blue: drawn before the caustic net, through the far table.
    func drawFar(_ p: ReefPen, _ inks: ReefTables) {
        for s in schools where s.far { s.draw(p, base: inks.base, lit: inks.shaft, far: inks.far) }
        drawFarVisitors(p, inks)
    }

    func drawLife(_ p: ReefPen, _ inks: ReefTables) {
        drawFans(p)
        drawWhips(p)
        // A clownfish in hiding is behind the tentacles.
        for r in rovers where r.kind == .clown && r.busy > 0 { drawRover(p, r) }
        for a in set.anemones { drawAnemone(p, a) }
        drawClam(p)
        drawEel(p)
        drawShrimp(p)
        drawLobster(p)
        drawStarfish(p)
        drawSeahorse(p)
        drawOctopus(p, inks)
        drawGrass(p)
        drawGardenEels(p)
        for c in crabs { drawCrab(p, c) }
        let glow = dark > 0.6
        for j in jellies { drawJelly(p, j, glow: glow) }
        for t in turtles { drawTurtle(p, t) }
        for r in rovers where !(r.kind == .clown && r.busy > 0) { drawRover(p, r) }
        for s in schools where !s.far { s.draw(p, base: inks.base, lit: inks.shaft, far: inks.far) }
        drawShark(p)
    }

    /// The near layer: the rocks and heads at the picture's lower corners and the kelp, in front of
    /// everything.
    func drawNear(_ p: ReefPen, _ inks: ReefTables) {
        set.nearAt.withUnsafeBufferPointer { at in
            set.nearInk.withUnsafeBufferPointer { ink in
                for i in 0..<at.count { p.px[Int(at[i])] = inks.base[Int(ink[i])] }
            }
        }
        drawKelp(p)
    }
}
