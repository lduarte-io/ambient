import Foundation

// Where everything in the town stands, worked out once from the size and the seed, in proportions: the
// far skyline's base, the row of palazzi with the church among them, the low ivy wall and the ruins at
// the right, and the piazza's furniture. Every range is guarded, so any size from tiny to large lays out.

struct RomeBuilding {
    var x = 0, w = 0, roofY = 0, floors = 0, bays = 0
    var wall: UInt32 = 0, trim: UInt32 = 0, shutter: UInt32 = 0, roofInk: UInt32 = 0
    /// 0 pitched tiles, 1 a terrace of pots, 2 a terrace with a pergola.
    var roof = 0
    /// 0 a door, 1 the café, 2 the trattoria, 3 the fruit stall, 4 an archway, 5 the church.
    var shop = 0
    /// 0 stands forward, 1 set back: the forward one shades its neighbour.
    var depth = 0
    var seed: UInt32 = 0
    /// The top of the ground floor.
    var firstY = 0
}

struct RomeWindow {
    var x = 0, y = 0, w = 0, h = 0
    var building = 0
    var seed: UInt32 = 0
    var box = false
}

struct RomeLamp {
    var x = 0, y = 0
    var post = false
    /// The ground under it (where its pool of light falls).
    var footY = 0
}

struct RomeLayout {
    let W: Int, H: Int
    let u: Double
    let groundY: Int, skyBase: Int, floorH: Int, groundFloorH: Int, bayW: Int
    let winW: Int, winH: Int
    var front: [RomeBuilding] = []
    var back: [RomeBuilding] = []
    var windows: [RomeWindow] = []
    var lamps: [RomeLamp] = []
    var church = 0, cafe = -1, trattoria = -1, fruit = -1
    /// Where the palazzi end and the ivy wall and the ruins begin.
    var ruinsX = 0
    var wallTopY = 0
    let seed: UInt32
    // The piazza.
    var fountainX = 0, fountainY = 0, fountainRX = 0, fountainRY = 0
    var nasoneX = 0, nasoneY = 0
    var benchX = 0, benchY = 0
    var kioskX = 0, kioskY = 0
    var laneY = 0
    var columnX = 0, columnY = 0
    var clockX = 0, clockY = 0, clockR = 0
    var bellX = 0, bellY = 0
    var tables: [(x: Int, y: Int)] = []
    /// The trattoria's tables, carried out at dusk.
    var trattoriaTables: [(x: Int, y: Int)] = []
    /// The laundry lines: from one window to another.
    var lines: [(x0: Int, y0: Int, x1: Int, y1: Int, seed: UInt32)] = []
    /// The great dome, far off (the moon and the sun pass it).
    var domeX = 0, domeY = 0, domeR = 0

    var groundH: Int { H - groundY }

    init(size: PixelSize, rng: inout SplitMix64) {
        W = max(40, size.width)
        H = max(40, size.height)
        u = max(0.4, Double(H) / 373)
        seed = UInt32(truncatingIfNeeded: rng.next())
        groundY = Int(Double(H) * 0.72)
        skyBase = Int(Double(H) * 0.335)
        floorH = clamp(Int(Double(H) * 0.058), 11, 26)
        groundFloorH = floorH + max(2, floorH / 5)
        bayW = floorH * 3 / 4 + 2
        winW = max(3, floorH * 2 / 7)
        winH = max(5, floorH / 2)
        laneY = groundY + Int(Double(H - groundY) * 0.84)

        let limit = Int(Double(W) * 0.80)
        let minW = bayW * 2 + 6
        let maxFloors = max(1, min(4, (groundY - groundFloorH - Int(Double(H) * 0.40)) / floorH))
        let churchW = max(36, floorH * 9 / 2)
        var churchX = Int(Double(W) * 0.50)
        if churchX + churchW > limit { churchX = max(0, limit - churchW) }
        let churchEnd = churchX + churchW
        ruinsX = limit - churchEnd < minW ? churchEnd : limit
        ruinsX = min(ruinsX, W - 1)

        var walls = RomeInk.walls
        var wallAt = rng.int(0, walls.count - 1)
        func nextWall(_ rng: inout SplitMix64) -> UInt32 {
            wallAt = (wallAt + rng.int(1, 3)) % walls.count
            return walls[wallAt]
        }
        walls.swapAt(0, rng.int(0, walls.count - 1))

        let bw = bayW
        func fill(from a: Int, to b: Int, into row: inout [RomeBuilding], _ rng: inout SplitMix64) {
            var x = a
            let first = row.count
            while x < b {
                let remaining = b - x
                if remaining < minW {
                    if row.count > first {
                        row[row.count - 1].w += remaining
                        row[row.count - 1].bays = max(1, (row[row.count - 1].w - 4) / bw)
                    } else {
                        var n = RomeBuilding()
                        n.x = x; n.w = remaining; n.bays = max(0, (remaining - 4) / bw)
                        n.floors = maxFloors
                        row.append(n)
                    }
                    break
                }
                var n = RomeBuilding()
                n.bays = min(rng.int(2, 4), max(2, (remaining - 6) / bw))
                n.x = x
                n.w = n.bays * bw + 6
                n.floors = rng.int(max(1, maxFloors - 2), maxFloors)
                row.append(n)
                x += n.w
            }
        }
        fill(from: -rng.int(0, 5), to: churchX, into: &front, &rng)
        church = front.count
        var ch = RomeBuilding()
        ch.x = churchX; ch.w = churchW; ch.shop = 5; ch.floors = maxFloors; ch.bays = 0
        front.append(ch)
        if ruinsX > churchEnd { fill(from: churchEnd, to: ruinsX, into: &front, &rng) }

        var lastFloors = -1
        for i in front.indices {
            var b = front[i]
            b.seed = UInt32(truncatingIfNeeded: rng.next())
            if i != church {
                if b.floors == lastFloors, maxFloors > 1 { b.floors = b.floors > 1 ? b.floors - 1 : b.floors + 1 }
                lastFloors = b.floors
                b.wall = nextWall(&rng)
                b.roof = rng.chance(0.42) ? rng.int(1, 2) : 0
                b.depth = i & 1
            } else {
                b.wall = 0xDCC090
                b.depth = 0
            }
            b.trim = RomeInk.stone
            b.shutter = RomeInk.shutters[rng.int(0, RomeInk.shutters.count - 1)]
            b.roofInk = RomeInk.roofs[rng.int(0, RomeInk.roofs.count - 1)]
            b.roofY = groundY - groundFloorH - b.floors * floorH - (i == church ? floorH / 2 : 0)
            b.firstY = groundY - groundFloorH
            front[i] = b
        }
        // The shops: the café nearest the middle-left, the trattoria at the far left, fruit between.
        let shopped = front.indices.filter { $0 != church && front[$0].bays >= 2 }
        if let c = shopped.min(by: { abs(front[$0].x + front[$0].w / 2 - W * 34 / 100) < abs(front[$1].x + front[$1].w / 2 - W * 34 / 100) }) {
            cafe = c
            front[c].shop = 1
        }
        if let t = shopped.first(where: { $0 != cafe }) {
            trattoria = t
            front[t].shop = 2
        }
        if let f = shopped.first(where: { $0 != cafe && $0 != trattoria }) {
            fruit = f
            front[f].shop = 3
        }
        for i in shopped where front[i].shop == 0 && rng.chance(0.4) { front[i].shop = 4 }

        // The row behind: only its upper floors and roofs show.
        var x = -rng.int(4, 14)
        var k = 0
        while x < W {
            var n = RomeBuilding()
            n.x = x
            n.w = max(14, Int(rng.range(26, 58) * u))
            n.roofY = Int(Double(H) * (rng.chance(0.22) ? rng.range(0.44, 0.48) : rng.range(0.345, 0.43)))
            n.wall = nextWall(&rng)
            n.roofInk = RomeInk.roofs[rng.int(0, RomeInk.roofs.count - 1)]
            n.shutter = RomeInk.shutters[rng.int(0, RomeInk.shutters.count - 1)]
            n.roof = rng.chance(0.35) ? 1 : 0
            n.seed = UInt32(truncatingIfNeeded: rng.next())
            n.depth = k & 1
            back.append(n)
            x += n.w
            k += 1
        }

        // The windows of the front row.
        for (i, b) in front.enumerated() where i != church && b.bays > 0 {
            let margin = (b.w - b.bays * bayW) / 2
            for f in 0..<b.floors {
                for bay in 0..<b.bays {
                    var w = RomeWindow()
                    w.w = winW; w.h = winH
                    w.x = b.x + margin + bay * bayW + (bayW - winW) / 2
                    w.y = b.roofY + 3 + f * floorH + (floorH - winH) / 2
                    w.building = i
                    w.seed = UInt32(truncatingIfNeeded: rng.next())
                    w.box = rng.chance(0.3)
                    if w.x >= 1, w.x + w.w < W - 1 { windows.append(w) }
                }
            }
        }
        // Laundry between neighbours' windows, where two of them face across a seam.
        for i in windows.indices {
            guard lines.count < 5, rng.chance(0.5) else { continue }
            let a = windows[i]
            if let j = windows.indices.first(where: {
                windows[$0].building == a.building + 1 && abs(windows[$0].y - a.y) < floorH && windows[$0].x - a.x < bayW * 3 && windows[$0].x - a.x > a.w + 12
            }), !lines.contains(where: { abs($0.y0 - a.y) < floorH * 2 && abs($0.x0 - a.x) < bayW * 4 }) {
                let b = windows[j]
                lines.append((a.x + a.w + 2, a.y + a.h, b.x - 2, b.y + b.h, a.seed))
            }
        }

        // The church's clock and its bell.
        let cb = front[church]
        clockR = max(3, floorH / 4)
        clockX = cb.x + cb.w / 2
        clockY = cb.roofY + floorH / 2 + clockR + 2
        bellX = cb.x + cb.w / 2
        bellY = cb.roofY - max(8, floorH * 2 / 3)

        // The ivy wall and the ruins.
        wallTopY = groundY - max(14, Int(Double(floorH) * 1.5))
        columnX = min(W - 8, ruinsX + max(10, (W - ruinsX) * 2 / 5))
        columnY = groundY + max(10, groundH * 2 / 5)

        // The piazza.
        let g = Double(groundH)
        fountainRX = clamp(Int(42 * u), 16, 56)
        fountainRY = max(4, fountainRX / 4)
        fountainX = clamp(cb.x + cb.w / 2 + Int(6 * u), fountainRX + 2, W - fountainRX - 2)
        fountainY = groundY + Int(g * 0.46)
        nasoneX = clamp(ruinsX - Int(10 * u), 4, W - 6)
        nasoneY = groundY + max(7, Int(g * 0.14))
        benchX = clamp(Int(Double(W) * 0.40), 2, max(2, fountainX - fountainRX - 22))
        benchY = groundY + Int(g * 0.40)
        kioskX = clamp(Int(Double(W) * 0.07), 2, W - 22)
        kioskY = groundY + Int(g * 0.52)
        if cafe >= 0 {
            let b = front[cafe]
            let n = max(2, min(4, (b.w + 14) / 20))
            for t in 0..<n {
                let tx = b.x + 4 + t * max(18, (b.w + 10) / n)
                if tx + 12 < churchX + 4 { tables.append((tx, groundY + 9 + (t & 1) * max(3, Int(g * 0.07)))) }
            }
        }

        if trattoria >= 0 {
            let b = front[trattoria]
            var tx = max(3, b.x + 3), k = 0
            while tx + 12 < min(W - 2, b.x + b.w + 2), k < 3 {
                trattoriaTables.append((tx, groundY + 8 + (k & 1) * 2))
                tx += 17; k += 1
            }
        }

        // Lamps: wall lanterns along the row, two posts in the piazza.
        for (i, b) in front.enumerated() where i != church && i % 2 == 0 && b.x > 2 && b.x + 4 < W {
            lamps.append(RomeLamp(x: b.x + 1, y: b.firstY - 3, post: false, footY: groundY + 3))
        }
        lamps.append(RomeLamp(x: clamp(fountainX - fountainRX - Int(16 * u), 4, W - 4), y: fountainY - 24, post: true, footY: fountainY + 6))
        lamps.append(RomeLamp(x: clamp(fountainX + fountainRX + Int(18 * u), 4, W - 4), y: groundY + Int(g * 0.22) - 24, post: true,
                              footY: groundY + Int(g * 0.22) + 6))
        lamps.append(RomeLamp(x: clamp(Int(Double(W) * 0.22), 4, W - 4), y: groundY + Int(g * 0.62) - 24, post: true,
                              footY: groundY + Int(g * 0.62) + 6))

        // The great dome, a little apart, where the low wall leaves the sky open.
        domeR = max(8, Int(Double(H) * 0.082))
        domeX = clamp(ruinsX + (W - ruinsX) * 11 / 20, domeR + 2, W - domeR / 2)
        domeY = skyBase - Int(4 * u)
    }

    /// The front building that stands at this x, if one does.
    func building(atX x: Int) -> Int? {
        front.firstIndex { x >= $0.x && x < $0.x + $0.w }
    }
}
