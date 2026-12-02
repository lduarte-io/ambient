import Foundation

// The still city, worked out once from the seed and the canvas size: the street's lines, a row of near
// buildings (their windows, shops and signs, the cat's low roof and the billboard's), the elevated line
// behind them, a far skyline, the lamps, trees and street furniture. `paintBackdrop` paints all of it,
// unlit, through one light into a cached layer the scene copies every frame; it is repainted only when
// the light moves a notch. What changes (lit windows, neon, the billboard's face) is drawn per frame over
// it, at the places recorded here.

struct CityRect: Equatable {
    var x: Int, y: Int, w: Int, h: Int
    @inline(__always) func contains(_ px: Int, _ py: Int) -> Bool { px >= x && py >= y && px < x + w && py < y + h }
    var maxX: Int { x + w }
    var maxY: Int { y + h }
    /// Whether the two share a pixel.
    func overlaps(_ o: CityRect) -> Bool { x < o.maxX && o.x < maxX && y < o.maxY && o.y < maxY }
    /// How many pixels the two share.
    func overlap(_ o: CityRect) -> Int { max(0, min(maxX, o.maxX) - max(x, o.x)) * max(0, min(maxY, o.maxY) - max(y, o.y)) }
}

struct CityBuilding {
    enum Role { case plain, tower, catRoof, billboard, hotel }
    enum Texture { case brick, stucco, panel, stone }
    enum Roof { case flat, waterTower, antenna, acUnits, garden, bulkhead, billboard, chimney }

    var role: Role
    var x: Int, w: Int, top: Int
    var texture: Texture
    var wall: RGB, mortar: RGB, trim: RGB
    var roof: Roof
    var cornice: Bool
    var fireEscape: Bool
    /// The window grid.
    var cols = 0, rows = 0, winW = 5, winH = 7, pitchX = 10, pitchY = 13, gridX = 0, gridY = 0
    /// A hotel's blade sign hangs over this column of windows (-1: none).
    var bladeCol = -1
    /// Index into `CityLayout.shops`.
    var shop: Int
}

struct CityWindow {
    var x: Int16, y: Int16
    var w: UInt8, h: UInt8
    /// Its building and its floor (0 = the top floor).
    var building: UInt8, row: UInt8
    /// What a lit window shows (0 plain … 7 a cat on the sill).
    var kind: UInt8
    var office: Bool
    /// Its own schedule: lit for `duty × share` of every `period` seconds, from `phase`.
    var period: Float, duty: Float, phase: Float
    var seed: UInt32
}

struct CitySign {
    enum Style { case blade, board }
    var style: Style
    var x: Int, y: Int
    var text: String
    var neon: RGB
    /// A neon sign lights at night; a painted one never does.
    var isNeon: Bool
    var phase: Float
    var period: Float
}

struct CityShop {
    var name: String
    var awningA: UInt32, awningB: UInt32
    /// What sits in the shop window (0 shelves, 1 books, 2 flowers, 3 loaves, 4 cups, 5 records, 6 fruit, 7 chairs).
    var goods: Int
    var neon: Bool
    var neonColor: UInt32
    var barberPole = false
    /// Open late (a bar, a diner …) rather than shop hours.
    var late: Bool { CityShop.lateNames.contains(name) }
    static let lateNames: Set<String> = ["BAR", "DINER", "LAUNDRY", "PIZZA", "RAMEN"]
}

/// Where the pair the eye rests on stands (`CityLayout.placePair`): the left of the pair, which of the two
/// is on the left, and the height of the billboard's building.
struct CityPairPlacement: Equatable {
    var start: Int
    var boardFirst: Bool
    var boardHeight: Int
}

/// Which of `placePair`'s roads the pair took: as drawn (no box, or clear of it; moved in whole from the
/// picture's edge if it had to be), lower, aside, lower still, or above the box (with room over it in the
/// picture; without that room; or with the frame's top cutting the board, however many of its rows — all of
/// them where the box reaches the frame's top). While a box is given there is no other road (VX-1100, R-RV-4).
enum CityPairRoad: Equatable {
    case asDrawn, lower, aside, lowerStill, above, aboveWithoutRoom, aboveCut

    /// One of the three roads that raise the billboard above the box.
    var isAbove: Bool { self == .above || self == .aboveWithoutRoom || self == .aboveCut }
}

struct CityLayout {
    let W: Int, H: Int
    let groundY: Int
    var curbY: Int { groundY + 17 }
    var roadTop: Int { groundY + 19 }
    /// The bottom row of each lane's wheels: 0 the far lane (traffic to the left), 1 the near (to the right).
    var farLaneY: Int { groundY + 36 }
    var nearLaneY: Int { groundY + 51 }
    var centreLineY: Int { groundY + 39 }
    var frontCurbY: Int { groundY + 53 }
    /// The elevated line's rail.
    let trackY: Int
    /// Where the sky's bands end (the far skyline covers everything below).
    let skyBottom: Int
    var buildings: [CityBuilding] = []
    var windows: [CityWindow] = []
    var signs: [CitySign] = []
    var lamps: [Int] = []
    var lampHeadY: Int { groundY - 24 }
    var trees: [CityTree] = []
    var hydrantX = 0, mailboxX = 0, busStopX = 0
    var festiveX = 0
    /// A roof's washing line (its poles, the line's height, the roof under it), and a cornice with a nest
    /// on it and the tree its sparrows fly to.
    var washLine: (x0: Int, x1: Int, y: Int, roof: Int)?
    var nest: (x: Int, y: Int, treeX: Int, treeY: Int)?
    /// Hollows where rain water stands; `sign` is the neon sign each one mirrors (-1: none).
    var puddles: [(x: Int, y: Int, w: Int, h: Int, sign: Int)] = []
    var farA: [CityRect] = [], farB: [CityRect] = []
    var farDots: [(x: Int16, y: Int16, seed: UInt32)] = []
    var spire: (x: Int, top: Int) = (0, 0)
    /// Per column, the first row of the far skyline and of the near buildings (anything behind draws above).
    var farTop: [Int16] = []
    var nearTop: [Int16] = []
    /// Per column, the first row anything stands in front of the sky.
    var skyTop: [Int16] = []
    /// Per column, how much a street lamp lights the sidewalk there (0 … 1).
    var lampGlow: [Float] = []
    /// Per column, the first row of whatever snow can settle on along the roofline (roofs, the billboard,
    /// water towers, the roof door, chimneys, roof plant), and how the snow lumps there (0 … 1).
    var snowTop: [Int16] = []
    var snowLump: [Float] = []
    /// A fixed grain, 16 rows by W, that the pavement's snow, slush and litter fill in by (0 … 255).
    var paveGrain: [UInt8] = []
    /// The same, drawn out along the street (each row its own long smooth streaks, a little grit on
    /// top): what snow lying on the road and on the trodden path fills in by, so it lies in tracks.
    var streakGrain: [UInt8] = []
    var catBuilding = 0
    var billboardBuilding = 0
    var billboard = CityRect(x: 0, y: 0, w: 98, h: 40)
    var face: CityRect { CityRect(x: billboard.x + 3, y: billboard.y + 3, w: billboard.w - 6, h: billboard.h - 6) }
    /// The cat's ledge: the y its paws stand on and the span it walks.
    var ledgeY = 0, ledgeMin = 0, ledgeMax = 0
    /// The roof door's lamp on the cat's roof.
    var bulkhead = CityRect(x: 0, y: 0, w: 0, h: 0)
    /// A warm vent on the cat's roof (its pipe's left column and its cap's row): steam in the cold, and
    /// where the cat curls up in winter.
    var vent = (x: 0, y: 0)
    /// Each rooftop garden's beds (x, the soil's row, how tall the planting stands).
    var beds: [(x: Int, y: Int, h: Int, evergreen: Bool)] = []
    var waterTowers: [CityRect] = []
    var antennas: [(x: Int, top: Int)] = []
    var chimneys: [(x: Int, y: Int)] = []
    var barberPoles: [(x: Int, y: Int)] = []
    var shopWindows: [(rect: CityRect, shop: Int)] = []
    /// Per shop (by its index in `shops`), whether it keeps late hours.
    let shopIsLate: [Bool] = CityLayout.shops.map(\.late)

    static let shops: [CityShop] = [
        CityShop(name: "CAFE", awningA: 0x2E6E5A, awningB: 0xD8CDB0, goods: 4, neon: true, neonColor: 0xFF6FB0),
        CityShop(name: "BOOKS", awningA: 0x7A2E36, awningB: 0xD8C8A8, goods: 1, neon: false, neonColor: 0xFFD060),
        CityShop(name: "FLOWERS", awningA: 0x6A8A3A, awningB: 0xE8D8E0, goods: 2, neon: false, neonColor: 0xFF80C0),
        CityShop(name: "RAMEN", awningA: 0xA8302A, awningB: 0x2A2020, goods: 7, neon: true, neonColor: 0xFF5040),
        CityShop(name: "BAKERY", awningA: 0xC88A3A, awningB: 0xF0E2C0, goods: 3, neon: false, neonColor: 0xFFC060),
        CityShop(name: "RECORDS", awningA: 0x3A3A7A, awningB: 0xC8B8E8, goods: 5, neon: true, neonColor: 0x50E8FF),
        CityShop(name: "BARBER", awningA: 0x2A4A8A, awningB: 0xE8E8E8, goods: 7, neon: false, neonColor: 0xFF4050, barberPole: true),
        CityShop(name: "DELI", awningA: 0x3A7A3A, awningB: 0xE8E0C8, goods: 0, neon: true, neonColor: 0x60FF80),
        CityShop(name: "GROCER", awningA: 0x2F6F3F, awningB: 0xE8C85A, goods: 6, neon: false, neonColor: 0xFFD040),
        CityShop(name: "BAR", awningA: 0x4A2A4A, awningB: 0x2A1A2A, goods: 7, neon: true, neonColor: 0x40D8FF),
        CityShop(name: "PIZZA", awningA: 0xB8402A, awningB: 0xF0E8D8, goods: 7, neon: true, neonColor: 0xFFA040),
        CityShop(name: "LAUNDRY", awningA: 0x4A8AB8, awningB: 0xE8F0F8, goods: 0, neon: false, neonColor: 0x80C0FF),
        CityShop(name: "DINER", awningA: 0xC83A3A, awningB: 0xF0F0F0, goods: 7, neon: true, neonColor: 0xFF5080),
        CityShop(name: "TOYS", awningA: 0xE8A030, awningB: 0x3A6AB8, goods: 6, neon: false, neonColor: 0xFFE040),
    ]

    /// The wall colourways (daylight; the light dims and caps them).
    static let walls: [(wall: UInt32, mortar: UInt32, trim: UInt32, texture: CityBuilding.Texture)] = [
        (0x9C4A3A, 0x6E3428, 0xC8B49A, .brick),
        (0x8A5A44, 0x5E3C2E, 0xD0C0A0, .brick),
        (0x7A4636, 0x50281E, 0xB8A890, .brick),
        (0x3E7C7A, 0x2C5A58, 0xD8D0B8, .stucco),
        (0xB08A4C, 0x8A6A38, 0xE8DCC0, .stucco),
        (0x6A4A6A, 0x4A324A, 0xD8C8D0, .stucco),
        (0x4A5E88, 0x34446A, 0xC8D0E0, .stone),
        (0xA89270, 0x80705A, 0xE0D8C8, .stone),
        (0x6E7A4A, 0x505A34, 0xD8D8B8, .stucco),
    ]
    static let towerWalls: [(wall: UInt32, mortar: UInt32, trim: UInt32)] = [
        (0x56606E, 0x3C444E, 0x9AA4B0),
        (0x4A5A6A, 0x34404C, 0x8A9AA8),
        (0x6A645A, 0x4C463E, 0xA8A090),
        (0x3E4C5E, 0x2C3644, 0x8090A4),
    ]

    /// Whether the pair stands elsewhere than its seed drew it (`placePair`): its billboard ran off the
    /// picture, or stood under the box it keeps clear of.
    private(set) var pairMoved = false
    /// The road `placePair` took for it.
    private(set) var pairRoad = CityPairRoad.asDrawn
    /// The billboard was raised to the picture's top to clear a box (R-RV-1, R-RV-4, VX-1100): it stands with
    /// fewer than `roomOverBoard` rows over it in the picture, or partly or wholly above the frame. What rests on its top
    /// then minds the frame: the snow lies on its real top (so none is drawn over its face where that top is
    /// out of the picture, as the clamp to row 4 every other roof keeps would), and a pigeon perches on it
    /// only where one fits whole in the picture. False on every other road, and always with no box: the city
    /// as it always was.
    var boardAtTheTop: Bool { pairRoad == .aboveWithoutRoom || pairRoad == .aboveCut }

    /// `keepClear`: a box of the picture the billboard stays out from under (the web page's title, VX-1100;
    /// nil on the Mac: the city as it always was). `placing` false lays the pair out as drawn, whatever.
    /// `rng` is left where the city as its seed drew it leaves the stream: where the pair moved, where the
    /// layout with the pair as drawn would leave it (its row, its far skyline, its street), so everything the
    /// scene draws after the layout draws the seed's same city round the moved billboard (`CityScene.init`).
    init(size: PixelSize, rng: inout SplitMix64, keepClear: SceneBox? = nil, placing: Bool = true) {
        W = size.width
        H = size.height
        // The street takes the bottom 62 rows; on a canvas too small for that (never the show's), it
        // takes the bottom 40% so nothing turns inside out.
        groundY = max(H - 62, Int(Double(H) * 0.6))
        let G = Double(groundY)
        trackY = groundY - Int(G * 0.43)
        skyBottom = groundY - Int(G * 0.40)

        let streamBefore = rng
        var asDrawn = self
        buildRow(&rng, keepClear: keepClear, placing: placing)
        if pairMoved {
            // The rest draws as it would round the pair as drawn: the same far skyline, the same street
            // (only the row round the moved pair is filled anew). So the seed's city is the same city with its
            // billboard moved.
            var stream = streamBefore
            asDrawn.buildRow(&stream, keepClear: nil, placing: false)
            rng = stream
        }
        buildFar(&rng)
        // The far skyline draws the same whatever the row, but the street may not: its trees stand where
        // buildings meet, so round the moved pair it can plant one more or one fewer and draw more or fewer
        // numbers. The stream handed back is the one the drawn pair's street leaves.
        var drawnStream: SplitMix64?
        if pairMoved {
            var stream = rng
            asDrawn.buildStreet(&stream)
            drawnStream = stream
        }
        buildStreet(&rng)
        computeTops()
        if let drawnStream { rng = drawnStream }
    }

    // MARK: The near row

    private mutating func buildRow(_ rng: inout SplitMix64, keepClear: SceneBox?, placing: Bool) {
        let G = Double(groundY)
        func height(_ role: CityBuilding.Role) -> Int {
            switch role {
            case .tower: return Int(G * rng.range(0.70, 0.88))
            case .plain: return Int(G * rng.range(0.36, 0.62))
            case .hotel: return Int(G * rng.range(0.52, 0.68))
            case .catRoof: return Int(G * rng.range(0.30, 0.35))
            case .billboard: return Int(G * rng.range(0.34, 0.40))
            }
        }
        func width(_ role: CityBuilding.Role) -> Int {
            switch role {
            case .tower: return rng.int(62, 88)
            case .plain: return rng.int(50, 78)
            case .hotel: return rng.int(56, 70)
            case .catRoof: return rng.int(80, 96)
            case .billboard: return rng.int(70, 86)
            }
        }
        // The pair the eye rests on — the cat's roof beside the billboard — sits a little left of
        // centre; the row is filled out from it both ways.
        let catFirst = rng.chance(0.5)
        let pair: [CityBuilding.Role] = catFirst ? [.catRoof, .billboard] : [.billboard, .catRoof]
        let drawnStart = Int(Double(W) * rng.range(0.24, 0.36))
        var made: [CityBuilding] = []
        var x = drawnStart
        for role in pair {
            let w = width(role)
            let h = height(role)
            made.append(makeBuilding(role, x: x, w: w, h: h, &rng))
            x += w
        }
        // Where the pair stands: as drawn, unless its billboard would run off the picture, or (on the web
        // page) stand under the box it is to keep clear of (`placePair`). The same draws either way, so the
        // seed's city is the same city with the pair moved; with no box, wherever the billboard is whole, it
        // is exactly as it always was.
        var cat = made[catFirst ? 0 : 1], board = made[catFirst ? 1 : 0]
        let drawn = CityPairPlacement(start: drawnStart, boardFirst: !catFirst, boardHeight: groundY - board.top)
        let (placed, road) = !placing ? (drawn, CityPairRoad.asDrawn)
            : CityLayout.placing(drawn, width: W, groundY: groundY, catWidth: cat.w, boardBuildingWidth: board.w,
                                 catHeight: groundY - cat.top, keepClear: keepClear)
        pairMoved = placed != drawn
        pairRoad = road
        if pairMoved {
            cat.x = placed.boardFirst ? placed.start + board.w : placed.start
            board.x = placed.boardFirst ? placed.start : placed.start + cat.w
            board.top = groundY - placed.boardHeight
            layOutFacade(&cat)
            layOutFacade(&board)
        }
        var row: [CityBuilding] = placed.boardFirst ? [board, cat] : [cat, board]
        let catLeft = !placed.boardFirst
        var start = placed.start
        x = start + cat.w + board.w
        let billboardH = placed.boardHeight
        // The billboard overhangs its roof a little; the neighbour on that side stays below it, so the
        // board stands clear against the sky. Never below the street: on the shortest pictures the web page
        // shows (a ground under 42 rows: 69 rows and less) the billboard's own building is under 14 rows,
        // and 14 rows less was a building of negative height, whose wall's rows (`top ..< groundY`) turned
        // inside out and trapped (VX-1100). On any picture the Mac shows it is the same height as ever.
        let beside = max(0, billboardH + rng.int(-14, 4))
        // Rightwards: a hotel soon, a tower somewhere, plain between.
        var right: [CityBuilding.Role] = [rng.chance(0.5) ? .hotel : .plain, .tower, .plain, .plain, .tower]
        if rng.chance(0.5) { right.swapAt(0, 1) }
        var i = 0
        while x < W + 2 {
            var role = i < right.count ? right[i] : (rng.chance(0.3) ? .tower : .plain)
            if i == 0, catLeft { role = .plain }
            let w = width(role)
            let h = i == 0 && catLeft ? min(height(role), beside) : height(role)
            row.append(makeBuilding(role, x: x, w: w, h: h, &rng))
            x += w
            i += 1
        }
        // Leftwards.
        var left: [CityBuilding.Role] = [.plain, .tower, .plain]
        if rng.chance(0.5) { left.swapAt(0, 1) }
        i = 0
        var lefts: [CityBuilding] = []
        while start > -2 {
            var role = i < left.count ? left[i] : .plain
            if i == 0, !catLeft { role = .plain }
            let w = width(role)
            let h = i == 0 && !catLeft ? min(height(role), beside) : height(role)
            start -= w
            lefts.append(makeBuilding(role, x: start, w: w, h: h, &rng))
            i += 1
        }
        buildings = lefts.reversed() + row
        catBuilding = buildings.firstIndex { $0.role == .catRoof } ?? 0
        billboardBuilding = buildings.firstIndex { $0.role == .billboard } ?? 0

        // The billboard on its roof, on legs.
        let bb = buildings[billboardBuilding]
        billboard = CityLayout.board(onBuildingAt: bb.x, width: bb.w, top: bb.top)
        // The cat's ledge and its roof door.
        let cb = buildings[catBuilding]
        ledgeY = cb.top - 1
        let doorOnLeft = cb.x > bb.x // the door away from the billboard
        bulkhead = CityRect(x: doorOnLeft ? cb.x + 6 : cb.x + cb.w - 6 - 16, y: cb.top - 14, w: 16, h: 14)
        // The parapet runs the roof's whole front, the door set back behind it.
        ledgeMin = cb.x + 8
        ledgeMax = cb.x + cb.w - 9
        // The vent stands a little way along from the door, towards the billboard.
        let vx = doorOnLeft ? bulkhead.maxX + 12 : bulkhead.x - 15
        vent = (clamp(vx, cb.x + 6, cb.x + cb.w - 10), cb.top - 8)

        for (n, b) in buildings.enumerated() { addWindowsAndSigns(n, b, &rng) }
    }

    /// The billboard's own box (98 × 40, its frame and face; its legs below it), centred on the roof of a
    /// building at `x` … `x + width` whose top is `top`, seven rows above it.
    static func board(onBuildingAt x: Int, width: Int, top: Int) -> CityRect {
        CityRect(x: x + width / 2 - 49, y: top - 7 - 40, w: 98, h: 40)
    }

    /// The billboard's box for a placement of the pair.
    static func board(_ p: CityPairPlacement, catWidth: Int, boardBuildingWidth: Int, groundY: Int) -> CityRect {
        board(onBuildingAt: p.boardFirst ? p.start : p.start + catWidth, width: boardBuildingWidth,
              top: groundY - p.boardHeight)
    }

    /// How far inside the picture's edge a billboard that had to be moved stands.
    static let frameMargin = 2
    /// How far a billboard keeps from a box it keeps clear of.
    static let clearMargin = 4
    /// The lowest its building goes to keep a box clear: its roof above its shop's board.
    static let lowestBoardBuilding = 40
    /// The rows a billboard raised above a box keeps over it inside the picture: a pigeon on its top (three
    /// rows, its feet on the row above the board) and the snow lying on it stay in the picture.
    static let roomOverBoard = 8
    /// Where the pair — the cat's roof and the billboard's building, side by side — stands (VX-1100).
    ///
    /// As drawn (`drawn`: a little left of centre, the order and the height the seed chose), unless:
    /// 1. its billboard would run off the picture. The pair starts a share of the way across (0.24 … 0.36)
    ///    but is 150 … 182 pixels wide whatever the width, so on a narrow picture with the cat first the
    ///    billboard ran off the right edge (a 250-wide phone's city lost a third of it). It is moved in
    ///    until it stands whole, `frameMargin` from the edge. A billboard already whole is not touched.
    /// 2. there is a box to keep clear (`keepClear`: the web page's title) and the billboard, with
    ///    `clearMargin` round it, overlaps it. Then, the first of these that clears it:
    ///    a. its building lower, but no lower than the cat's roof (the pair reads as it did);
    ///    b. the pair to one side of the box, the billboard on the outer side so the cat stays in the
    ///       picture, its height as drawn: the side whose place is nearer the drawn one, the billboard
    ///       whole in the picture;
    ///    c. its building lower still, down to `lowestBoardBuilding`;
    ///    d. its building taller, where it stands, so that the billboard's whole box, with `clearMargin`
    ///       under it, lies above the box and `roomOverBoard` rows inside the picture's top (R-U4-1: a laptop
    ///       window under about 1 380 CSS px wide, whose title leaves too little beside it and too few rows
    ///       under it); the least height that clears it, the cat's roof beside it as drawn;
    ///    e. the same, the room over it given up: the board's top row at row 0 or below it (R-RV-1);
    ///    f. else the same, the frame's top cutting however many of the board's rows do not fit above the box
    ///       (R-RV-1, R-RV-4: a phone held sideways, a short window): the board
    ///       whole from side to side, its bottom margin on the box's top. On the shortest frames only its lower
    ///       rows show over the box; where the box reaches the frame's top (its top, with the margin, at row 0
    ///       or above) none can, and the board stands just out of the picture, its bottom on row 0 and its
    ///       building's roof seven rows down. What rests on its top minds the frame (`boardAtTheTop`).
    /// While a box is given every road clears it — the part of the billboard the picture shows is never under it:
    /// there is no least overlap (R-RV-4; the rows cut are the price). Raised only by d … f. A pure function of its
    /// arguments: the same seed, size and box, the same city.
    static func placePair(_ drawn: CityPairPlacement, width W: Int, groundY: Int, catWidth: Int,
                          boardBuildingWidth: Int, catHeight: Int, keepClear: SceneBox?) -> CityPairPlacement {
        placing(drawn, width: W, groundY: groundY, catWidth: catWidth, boardBuildingWidth: boardBuildingWidth,
                catHeight: catHeight, keepClear: keepClear).placement
    }

    /// `placePair`, and which of its roads it took.
    static func placing(_ drawn: CityPairPlacement, width W: Int, groundY: Int, catWidth: Int, boardBuildingWidth: Int,
                        catHeight: Int, keepClear: SceneBox?) -> (placement: CityPairPlacement, road: CityPairRoad) {
        let bw = boardBuildingWidth
        func rect(_ p: CityPairPlacement) -> CityRect { board(p, catWidth: catWidth, boardBuildingWidth: bw, groundY: groundY) }
        // The start that puts the billboard's left edge at `x`, with the board first or second.
        func start(boardX x: Int, boardFirst: Bool) -> Int { x - (bw / 2 - 49) - (boardFirst ? 0 : catWidth) }
        let edge = W >= 98 + 2 * frameMargin ? frameMargin : max(0, (W - 98) / 2)

        // 1. Whole in the picture.
        var p = drawn
        let r = rect(p)
        if r.x < 0 || r.maxX > W {
            let x = r.maxX > W ? W - edge - 98 : edge
            p.start = start(boardX: max(edge, x), boardFirst: p.boardFirst)
        }
        guard let box = keepClear else { return (p, .asDrawn) }

        // 2. Clear of the box (rounded outward to whole pixels, and kept in a range a 32-bit Int holds).
        func px(_ v: Double, up: Bool) -> Int { Int(clamp(up ? v.rounded(.up) : v.rounded(.down), -100_000, 100_000)) }
        let k0x = px(box.x, up: false) - clearMargin, k0y = px(box.y, up: false) - clearMargin
        let k1x = px(box.x + box.width, up: true) + clearMargin, k1y = px(box.y + box.height, up: true) + clearMargin
        let K = CityRect(x: k0x, y: k0y, w: max(0, k1x - k0x), h: max(0, k1y - k0y))
        let here = rect(p)
        guard here.overlaps(K) else { return (p, .asDrawn) }
        // The tallest building whose billboard stands wholly below the box.
        let below = groundY - 47 - K.maxY
        // a. Lower, no lower than the cat's roof.
        if below >= catHeight, below >= 0, below < p.boardHeight {
            return (CityPairPlacement(start: p.start, boardFirst: p.boardFirst, boardHeight: below), .lower)
        }
        // b. To one side.
        var side: (p: CityPairPlacement, shift: Int)?
        if K.x - 98 >= edge { // left of the box: the billboard first, outermost
            let x = min(here.x, K.x - 98)
            side = (CityPairPlacement(start: start(boardX: x, boardFirst: true), boardFirst: true, boardHeight: p.boardHeight),
                    abs(x - here.x))
        }
        if K.maxX + 98 <= W - edge { // right of it: the cat first, the billboard outermost
            let x = max(here.x, K.maxX)
            if side == nil || abs(x - here.x) < side!.shift {
                side = (CityPairPlacement(start: start(boardX: x, boardFirst: false), boardFirst: false, boardHeight: p.boardHeight),
                        abs(x - here.x))
            }
        }
        if let side { return (side.p, .aside) }
        // c. Lower still.
        let floor = min(p.boardHeight, lowestBoardBuilding)
        if below >= floor, below >= 0 {
            return (CityPairPlacement(start: p.start, boardFirst: p.boardFirst, boardHeight: below), .lowerStill)
        }
        // d. Above it: the least building whose billboard stands wholly above the box (the billboard's
        // bottom 7 rows over its roof, on its legs), if that board is whole in the picture with room over
        // it. Where the box reaches the frame's top (K.y ≤ 0) no row of a board can show above it: its bottom
        // goes on row 0, just out of the picture (so its building is never taller than the ground, and every
        // row the layout keeps fits the 16 bits it keeps it in). The billboard overlaps the box at its drawn
        // height and shows at least one row of the picture there (from 64 rows up its bottom is 16 rows down
        // or more), so this is taller than drawn.
        let clearTop = max(K.y, 0)
        let raised = groundY - 7 - clearTop
        let above = CityPairPlacement(start: p.start, boardFirst: p.boardFirst, boardHeight: raised)
        let boardTop = groundY - raised - 47 // the raised board's top row: clearTop − 40
        if boardTop >= roomOverBoard { return (above, .above) }
        // e. The same board, the room over it given up (R-RV-1): whole in the picture, its top row at least
        // row 0.
        if boardTop >= 0 { return (above, .aboveWithoutRoom) }
        // f. The same board, the frame's top cutting what does not fit (R-RV-1, R-RV-4: no cap; on the shortest
        // frames only its lower rows show, or none of it).
        return (above, .aboveCut)
    }

    /// The walls come off a shuffled deck too, so neighbours differ.
    private var wallDeck: [Int] = []
    private mutating func nextWall(_ rng: inout SplitMix64) -> Int {
        if wallDeck.isEmpty {
            wallDeck = Array(0..<CityLayout.walls.count)
            for i in stride(from: wallDeck.count - 1, to: 0, by: -1) { wallDeck.swapAt(i, rng.int(0, i)) }
        }
        return wallDeck.removeLast()
    }

    /// The shops come off a shuffled deck, so a street has no two alike.
    private var shopDeck: [Int] = []
    private mutating func nextShop(_ rng: inout SplitMix64) -> Int {
        if shopDeck.isEmpty {
            shopDeck = Array(0..<CityLayout.shops.count)
            for i in stride(from: shopDeck.count - 1, to: 0, by: -1) { shopDeck.swapAt(i, rng.int(0, i)) }
        }
        return shopDeck.removeLast()
    }

    private mutating func makeBuilding(_ role: CityBuilding.Role, x: Int, w: Int, h: Int, _ rng: inout SplitMix64) -> CityBuilding {
        var b: CityBuilding
        let top = groundY - h
        let shop = nextShop(&rng)
        if role == .tower {
            let c = CityLayout.towerWalls[rng.int(0, CityLayout.towerWalls.count - 1)]
            b = CityBuilding(role: role, x: x, w: w, top: top, texture: .panel, wall: RGB(hex: c.wall),
                             mortar: RGB(hex: c.mortar), trim: RGB(hex: c.trim),
                             roof: rng.chance(0.6) ? .antenna : .acUnits, cornice: false, fireEscape: false, shop: shop)
            b.winW = 4; b.winH = 5; b.pitchX = rng.int(6, 7); b.pitchY = 8
        } else {
            let c = CityLayout.walls[nextWall(&rng)]
            var roof: CityBuilding.Roof
            switch role {
            case .catRoof: roof = .bulkhead
            case .billboard: roof = .billboard
            default:
                let r = rng.unit()
                roof = r < 0.3 ? .waterTower : r < 0.5 ? .acUnits : r < 0.65 ? .garden : r < 0.8 ? .chimney : .flat
            }
            b = CityBuilding(role: role, x: x, w: w, top: top, texture: c.texture, wall: RGB(hex: c.wall),
                             mortar: RGB(hex: c.mortar), trim: RGB(hex: c.trim), roof: roof,
                             cornice: rng.chance(0.7), fireEscape: c.texture == .brick && w >= 60 && rng.chance(0.6),
                             shop: shop)
            switch c.texture {
            case .brick: b.winW = 5; b.winH = 7; b.pitchX = rng.int(10, 12); b.pitchY = 13
            case .stucco: b.winW = 6; b.winH = 8; b.pitchX = rng.int(11, 13); b.pitchY = 14
            case .stone, .panel: b.winW = 5; b.winH = 8; b.pitchX = rng.int(9, 11); b.pitchY = 14
            }
        }
        layOutFacade(&b)
        return b
    }

    /// The window grid on a building's front, from where it stands (its x, width and top).
    private func layOutFacade(_ b: inout CityBuilding) {
        let facadeTop = b.top + (b.cornice ? 7 : 5)
        let facadeBottom = groundY - 33
        b.cols = max(1, (b.w - 8 + (b.pitchX - b.winW)) / b.pitchX)
        b.rows = max(0, (facadeBottom - facadeTop) / b.pitchY)
        let used = b.cols * b.pitchX - (b.pitchX - b.winW)
        b.gridX = b.x + (b.w - used) / 2
        b.gridY = facadeTop + max(0, (facadeBottom - facadeTop - b.rows * b.pitchY) / 2) + 2
    }

    private mutating func addWindowsAndSigns(_ n: Int, _ b: CityBuilding, _ rng: inout SplitMix64) {
        let office = b.role == .tower
        // A hotel's blade sign hangs from one corner and takes that column of windows.
        var skipCol = -1
        if b.role == .hotel {
            let onLeft = rng.chance(0.5)
            skipCol = onLeft ? 0 : b.cols - 1
            buildings[n].bladeCol = skipCol
            let sx = onLeft ? b.x + 1 : b.x + b.w - 10
            let word = ["HOTEL", "MOTEL", "INN", "ROOMS"][rng.int(0, 3)]
            let neon: [UInt32] = [0xFF4F9A, 0x46E6F0, 0xFF6040, 0x8AFF6A]
            signs.append(CitySign(style: .blade, x: sx, y: b.top + 12, text: word,
                                  neon: RGB(hex: neon[rng.int(0, neon.count - 1)]), isNeon: true,
                                  phase: Float(rng.range(0, 10)), period: Float(rng.range(8.5, 11))))
        }
        for r in 0..<b.rows {
            for c in 0..<b.cols where c != skipCol {
                let x = b.gridX + c * b.pitchX, y = b.gridY + r * b.pitchY
                let k = rng.unit()
                let kind: UInt8 = office ? 0 : k < 0.30 ? 0 : k < 0.52 ? 1 : k < 0.66 ? 2 : k < 0.74 ? 3 : k < 0.83 ? 4
                    : k < 0.90 ? 5 : k < 0.97 ? 6 : 7
                windows.append(CityWindow(x: Int16(x), y: Int16(y), w: UInt8(b.winW), h: UInt8(b.winH),
                                          building: UInt8(n), row: UInt8(min(255, r)), kind: kind,
                                          office: office, period: Float(rng.range(120, 420)),
                                          duty: Float(rng.range(0.20, 0.40)), phase: Float(rng.range(0, 600)),
                                          seed: UInt32(truncatingIfNeeded: rng.next())))
            }
        }
        // The shop on the ground floor: its board, its window.
        if b.role != .tower {
            let shop = CityLayout.shops[b.shop]
            let textW = CityFont.small.width(of: shop.name)
            signs.append(CitySign(style: .board, x: b.x + b.w / 2 - textW / 2, y: groundY - 28, text: shop.name,
                                  neon: RGB(hex: shop.neonColor), isNeon: shop.neon,
                                  phase: Float(rng.range(0, 20)), period: Float(rng.range(9, 14))))
            let winX = b.x + 5, winW = Int(Double(b.w) * 0.56)
            shopWindows.append((CityRect(x: winX, y: groundY - 15, w: winW, h: 13), b.shop))
            if shop.barberPole { barberPoles.append((x: winX + winW + 2, y: groundY - 15)) }
        }
        switch b.roof {
        case .waterTower:
            let tw = 16, tx = b.x + (rng.chance(0.5) ? 8 : b.w - 8 - tw)
            waterTowers.append(CityRect(x: tx, y: b.top - 25, w: tw, h: 25))
        case .antenna:
            antennas.append((x: b.x + b.w / 2 + rng.int(-b.w / 4, b.w / 4), top: b.top - rng.int(16, 30)))
        case .chimney:
            chimneys.append((x: b.x + rng.int(8, b.w - 14), y: b.top - 9))
        default: break
        }
    }

    // MARK: The far skyline

    private mutating func buildFar(_ rng: inout SplitMix64) {
        let G = Double(groundY)
        var x = -rng.int(0, 10)
        while x < W + 8 { // the farthest layer: hazy, tall, continuous
            let w = rng.int(14, 34)
            let top = groundY - Int(G * rng.range(0.50, 0.80))
            farA.append(CityRect(x: x, y: top, w: w, h: groundY - top))
            x += w + rng.int(-3, 2)
        }
        x = -rng.int(0, 12)
        while x < W + 8 { // a nearer far layer, lower, with gaps
            let w = rng.int(16, 40)
            let top = groundY - Int(G * rng.range(0.46, 0.66))
            farB.append(CityRect(x: x, y: top, w: w, h: groundY - top))
            x += w + rng.int(0, 14)
        }
        // A landmark spire somewhere in the far layer.
        spire = (x: rng.int(W / 8, W * 7 / 8), top: groundY - Int(G * rng.range(0.86, 0.94)))
        for r in farB {
            var yy = r.y + 4
            while yy < groundY - Int(G * 0.30) {
                var xx = r.x + 2
                while xx < r.maxX - 2 {
                    if rng.chance(0.55) { farDots.append((Int16(xx), Int16(yy), UInt32(truncatingIfNeeded: rng.next()))) }
                    xx += 3
                }
                yy += 4
            }
        }
    }

    // MARK: The street

    private mutating func buildStreet(_ rng: inout SplitMix64) {
        busStopX = Int(Double(W) * rng.range(0.62, 0.74))
        var lx = rng.int(30, 70)
        while lx < W - 10 {
            if abs(lx - busStopX - 14) > 26 { lamps.append(lx) }
            lx += rng.int(118, 150)
        }
        hydrantX = Int(Double(W) * rng.range(0.12, 0.22))
        mailboxX = Int(Double(W) * rng.range(0.45, 0.55))
        // Street trees stand where one building meets the next (so no shop's sign hides behind a crown),
        // clear of the lamps, the shelter and the street furniture; a long bare stretch gets one more.
        var spots: [Int] = buildings.map(\.x).filter { $0 > 14 && $0 < W - 14 }
        var fill = rng.int(40, 70)
        while fill < W - 20 { spots.append(fill); fill += rng.int(84, 104) }
        var placed: [Int] = []
        for (n, tx) in spots.enumerated() {
            let boundary = n < spots.count && buildings.contains { $0.x == tx }
            guard abs(tx - busStopX - 14) > 36, lamps.allSatisfy({ abs($0 - tx) > 25 }), abs(tx - hydrantX) > 10,
                  abs(tx - mailboxX - 3) > 13, placed.allSatisfy({ abs($0 - tx) > (boundary ? 58 : 66) }) else { continue }
            placed.append(tx)
            trees.append(CityTree(x: tx, r: rng.int(16, 20), seed: rng.next(), groundY: groundY))
        }
        // The trees carry the year, so a crowded street still gets three (four on a wide one): any
        // gap left, a little closer to the lamps and to each other.
        let want = W > 520 ? 4 : 3
        var gx = 22
        while trees.count < want, gx < W - 22 {
            if abs(gx - busStopX - 14) > 32, lamps.allSatisfy({ abs($0 - gx) > 12 }), abs(gx - hydrantX) > 10,
               abs(gx - mailboxX - 3) > 12, placed.allSatisfy({ abs($0 - gx) > 48 }) {
                placed.append(gx)
                trees.append(CityTree(x: gx, r: rng.int(15, 18), seed: rng.next(), groundY: groundY))
            }
            gx += 6
        }
        trees.sort { $0.x < $1.x }
        // The kinds are dealt along the street so every street has its cherries (every other tree, the
        // first among them) and, between them, a maple, a ginkgo and a plane.
        let deal: [CityTree.Kind] = [.cherry, .maple, .cherry, .ginkgo, .cherry, .plane]
        let first = 2 * rng.int(0, 2)
        for i in trees.indices { trees[i].kind = deal[(i + first) % deal.count] }
        // Winter's lit tree stands on the pavement where there is room for it.
        var best = mailboxX + 20, bestRoom = -1
        for x in stride(from: 24, to: W - 24, by: 6) {
            var room = abs(x - mailboxX - 3)
            room = min(room, abs(x - hydrantX), abs(x - busStopX - 14) - 16)
            for l in lamps { room = min(room, abs(x - l)) }
            for t in trees { room = min(room, abs(x - t.x) - 4) }
            if room > bestRoom { bestRoom = room; best = x }
        }
        festiveX = best
        if let b = buildings.first(where: { $0.role == .plain && $0.x >= 4 && $0.x + $0.w <= W - 4 && ($0.roof == .flat || $0.roof == .chimney || $0.roof == .acUnits) }) {
            washLine = (b.x + 7, b.x + b.w - 8, b.top - 13, b.top)
        }
        if let t = trees.min(by: { abs($0.x - W / 2) < abs($1.x - W / 2) }),
           let b = buildings.filter({ $0.role != .catRoof && $0.role != .billboard && $0.cornice && $0.x > 6 && $0.x + $0.w < W - 6 && $0.top > 30 })
               .min(by: { abs($0.x - t.x) < abs($1.x - t.x) }) {
            let nx = b.x + (t.x > b.x + b.w / 2 ? b.w - 7 : 6)
            nest = (nx, b.top - 2, t.x + (t.x > nx ? -4 : 4), t.crownY - 2)
        }
        // Where rain water stands: a few hollows on the pavement by the kerb and in the gutter.
        for _ in 0..<7 {
            let onRoad = rng.chance(0.45)
            let w = rng.int(11, 24)
            let x = rng.int(4, max(5, W - w - 4))
            let y = onRoad ? roadTop + rng.int(1, 4) : groundY + rng.int(11, 14)
            puddles.append((x: x, y: y, w: w, h: onRoad ? rng.int(2, 4) : rng.int(2, 3), sign: -1))
        }
        for i in puddles.indices {
            let mid = puddles[i].x + puddles[i].w / 2
            var near = 60
            for (n, sg) in signs.enumerated() where sg.isNeon {
                let d = abs(sg.x + 10 - mid)
                if d < near { near = d; puddles[i].sign = n }
            }
        }
        lampGlow = [Float](repeating: 0, count: W)
        for l in lamps {
            for x in columns(l - 26, l + 27) {
                let d = Float(abs(x - l)) / 26
                lampGlow[x] = max(lampGlow[x], 1 - d * d)
            }
        }
    }

    /// The on-canvas columns of `x0 ..< x1` (empty when it is all off the canvas).
    func columns(_ x0: Int, _ x1: Int) -> Range<Int> {
        let a = max(0, x0)
        return a..<max(a, min(W, x1))
    }

    private mutating func computeTops() {
        farTop = [Int16](repeating: Int16(groundY), count: W)
        nearTop = [Int16](repeating: Int16(groundY), count: W)
        for r in farA + farB {
            for x in columns(r.x, r.maxX) { farTop[x] = min(farTop[x], Int16(r.y)) }
        }
        if spire.x >= 0, spire.x < W {
            for x in max(0, spire.x - 4)...min(W - 1, spire.x + 4) {
                farTop[x] = min(farTop[x], Int16(x == spire.x ? spire.top : spire.top + 22 + abs(x - spire.x) * 3))
            }
        }
        func near(_ x0: Int, _ x1: Int, _ y: Int) {
            for x in columns(x0, x1) { nearTop[x] = min(nearTop[x], Int16(y)) }
        }
        for b in buildings { near(b.x, b.x + b.w, b.top - (b.cornice ? 1 : 0)) }
        near(billboard.x, billboard.maxX, billboard.y)
        for t in waterTowers { near(t.x, t.maxX, t.y) }
        for a in antennas { near(a.x, a.x + 1, a.top) }
        near(bulkhead.x, bulkhead.maxX, bulkhead.y)
        for s in signs where s.style == .blade { near(s.x, s.x + 11, s.y) }
        for x in 0..<W { farTop[x] = max(0, farTop[x]); nearTop[x] = max(0, nearTop[x]) }
        skyTop = zip(farTop, nearTop).map { min($0, $1) }

        // Where snow settles: the roofs themselves and what stands on them (never an antenna's needle).
        snowTop = [Int16](repeating: Int16(groundY), count: W)
        func settle(_ x0: Int, _ x1: Int, _ y: Int, keptInPicture: Bool = true) {
            for x in columns(x0, x1) { snowTop[x] = min(snowTop[x], Int16(keptInPicture ? max(4, y) : y)) }
        }
        for b in buildings {
            settle(b.x - (b.cornice ? 1 : 0), b.x + b.w + (b.cornice ? 1 : 0), b.top - (b.cornice ? 1 : 0))
            switch b.roof {
            case .acUnits:
                var ux = b.x + 6
                while ux < b.x + b.w - 14 { settle(ux, ux + 10, b.top - 6); ux += 18 }
            case .garden:
                var gx = b.x + 4
                while gx < b.x + b.w - 8 {
                    let h = 3 + Int(CityHash.u32(UInt32(truncatingIfNeeded: gx), 77) % 5)
                    // Box shrubs and annual beds in turn: the shrubs hold their snow up high, the beds
                    // lie bare under theirs.
                    let evergreen = beds.count % 2 == 0
                    beds.append((gx, b.top - 3, h, evergreen))
                    settle(gx, gx + 6, evergreen ? b.top - 3 - h : b.top - 3)
                    gx += 9
                }
            default: break
            }
        }
        // A billboard raised to the picture's top to clear a box keeps its snow on its real top, out of the
        // picture where that is (R-RV-1): held down to row 4 it would lie across the board's frame and face.
        settle(billboard.x, billboard.maxX, billboard.y, keptInPicture: !boardAtTheTop)
        for t in waterTowers {
            for k in 0..<t.w { settle(t.x + k, t.x + k + 1, t.y + 7 - clamp(min(k, t.w - 1 - k), 0, 6)) }
        }
        for a in antennas { settle(a.x - 3, a.x + 4, groundY) ; for b in buildings where a.x >= b.x && a.x < b.x + b.w { settle(a.x - 3, a.x + 4, b.top - 4) } }
        settle(bulkhead.x - 1, bulkhead.maxX + 1, bulkhead.y - 1)
        settle(vent.x - 1, vent.x + 4, vent.y)
        for ch in chimneys { settle(ch.x - 1, ch.x + 7, ch.y) }
        for s in signs where s.style == .blade { settle(s.x, s.x + 9, s.y) }
        snowLump = (0..<W).map { Float(Noise.smooth(Double($0) / 7.5, seed: 311) * 0.7 + Noise.smooth(Double($0) / 2.2, seed: 313) * 0.3) }
        paveGrain = [UInt8](repeating: 0, count: W * 16)
        streakGrain = paveGrain
        // Patchy, not salt-and-pepper: a first snow lies in drifts and bare patches, and the road's in
        // long tracks a couple of rows deep; a little grit over each so no edge is ruled.
        for y in 0..<16 { for x in 0..<W {
            let h = CityHash.u32(UInt32(truncatingIfNeeded: x &* 9176 &+ 13), UInt32(y &* 131 &+ 7))
            let patch = Noise.smooth(Double(x) / 7, Double(y) / 3.2, seed: 337)
            paveGrain[y * W + x] = UInt8(clamp(patch * 205 + Double(h & 50), 0, 255))
            let along = Noise.smooth(Double(x) / 23, Double(y) / 2.4, seed: 331)
            streakGrain[y * W + x] = UInt8(clamp(along * 215 + Double(h >> 8 & 40), 0, 255))
        } }
    }
}

// MARK: Painting the still city

extension CityLayout {
    /// Everything that stands still, through `light`, into `c` (the cached backdrop).
    func paintBackdrop(into c: ColorCanvas, light: CityLight) {
        paintSky(c, light)
        paintFar(c, light)
        paintViaduct(c, light)
        for b in buildings { paintBuilding(c, b, light) }
        paintBillboardFrame(c, light)
        paintStreet(c, light)
    }

    private func paintSky(_ c: ColorCanvas, _ light: CityLight) {
        let bands = 6
        let bandH = max(1, skyBottom / bands)
        for y in 0..<min(H, skyBottom + 2) {
            let band = min(bands - 1, y / bandH)
            let into = y - band * bandH
            var col = light.sky(band)
            // A two-row checker seam into the next band: hard pixels, no gradient.
            if band < bands - 1, into >= bandH - 2 {
                let next = light.sky(band + 1)
                let odd = into == bandH - 1
                for x in 0..<W { c.plot(x, y, ((x + y) & 1 == 0) != odd ? col : next) }
                continue
            }
            if y >= skyBottom { col = light.sky5 }
            c.fillRect(x: 0, y: y, w: W, h: 1, col)
        }
        c.fillRect(x: 0, y: skyBottom + 2, w: W, h: groundY - skyBottom, light.sky5)
    }

    private func paintFar(_ c: ColorCanvas, _ light: CityLight) {
        let a = CityLight.capped(light.farA), aEdge = CityLight.capped(light.farA.mixed(light.farB, 0.35))
        for r in farA {
            c.fillRect(x: r.x, y: r.y, w: r.w, h: r.h, a)
            c.fillRect(x: r.maxX - 2, y: r.y, w: 2, h: r.h, aEdge)
        }
        // The spire: a stepped needle.
        let s = spire
        c.fillRect(x: s.x - 4, y: s.top + 26, w: 9, h: groundY - s.top - 26, a)
        c.fillRect(x: s.x - 3, y: s.top + 16, w: 7, h: 10, a)
        c.fillRect(x: s.x - 2, y: s.top + 8, w: 5, h: 8, a)
        c.fillRect(x: s.x - 1, y: s.top + 3, w: 3, h: 5, a)
        c.fillRect(x: s.x, y: s.top, w: 1, h: 3, a)
        let b = CityLight.capped(light.farB), bLit = CityLight.capped(light.farB.mixed(light.farA, 0.25))
        let dot = CityLight.capped(light.farB.mixed(light.sky2, 0.30))
        for r in farB {
            c.fillRect(x: r.x, y: r.y, w: r.w, h: r.h, b)
            c.fillRect(x: r.x, y: r.y, w: 1, h: r.h, bLit)
            c.fillRect(x: r.x + 1, y: r.y - 1, w: r.w - 2, h: 1, b)
        }
        for d in farDots { c.plot(Int(d.x), Int(d.y), dot) }
    }

    private func paintViaduct(_ c: ColorCanvas, _ light: CityLight) {
        let steel = light.still(RGB(hex: 0x4A4E56)), dark = light.still(RGB(hex: 0x2E3036))
        let rail = light.still(RGB(hex: 0x8A8E96))
        let y = trackY
        c.fillRect(x: 0, y: y, w: W, h: 1, rail)
        c.fillRect(x: 0, y: y + 1, w: W, h: 1, dark)
        c.fillRect(x: 0, y: y + 2, w: W, h: 1, steel)
        c.fillRect(x: 0, y: y + 6, w: W, h: 1, steel)
        for x in 0..<W {
            // The truss: a zigzag between the chords.
            let z = x % 8
            let zy = z < 4 ? z : 7 - z
            c.plot(x, y + 3 + min(2, zy * 3 / 4), steel)
        }
        var px = 20
        while px < W {
            c.fillRect(x: px, y: y + 7, w: 4, h: groundY - y - 7, dark)
            c.fillRect(x: px, y: y + 7, w: 1, h: groundY - y - 7, steel)
            px += 72
        }
    }

    private func paintBuilding(_ c: ColorCanvas, _ b: CityBuilding, _ light: CityLight) {
        let wall = light.still(b.wall), mortar = light.still(b.mortar), trim = light.still(b.trim)
        let shade = light.still(b.wall.mixed(b.mortar, 0.6))
        let x0 = b.x, x1 = b.x + b.w
        let top = b.top
        // The wall, textured.
        for y in top..<groundY {
            for x in columns(x0, x1) {
                var col = wall
                switch b.texture {
                case .brick:
                    let row = (y - top) / 3
                    if (y - top) % 3 == 2 || (x - x0 + (row & 1) * 3) % 6 == 0 { col = mortar }
                case .stone:
                    if (y - top) % 6 == 5 || ((x - x0 + ((y - top) / 6 & 1) * 6) % 12 == 0) { col = mortar }
                case .stucco:
                    if CityHash.unit(UInt32(truncatingIfNeeded: x &* 31 &+ 7), UInt32(truncatingIfNeeded: y)) < 0.07 { col = mortar }
                case .panel:
                    if (x - x0) % b.pitchX == b.pitchX - 1 { col = mortar }
                }
                c.plot(x, y, col)
            }
        }
        // Depth: the right edge in shadow, a lit left edge.
        c.fillRect(x: x1 - 2, y: top, w: 2, h: groundY - top, shade)
        c.fillRect(x: x0, y: top, w: 1, h: groundY - top, light.still(b.wall.mixed(b.trim, 0.25)))
        // The cornice or a plain parapet.
        if b.cornice {
            c.fillRect(x: x0 - 1, y: top - 1, w: b.w + 2, h: 2, trim)
            c.fillRect(x: x0, y: top + 1, w: b.w, h: 1, shade)
            var dx = x0 + 1
            while dx < x1 - 1 { c.plot(dx, top + 2, trim); dx += 3 }
            c.fillRect(x: x0, y: top + 4, w: b.w, h: 1, trim)
        } else {
            c.fillRect(x: x0, y: top, w: b.w, h: 1, trim)
        }
        paintRoof(c, b, light)
        // The windows, unlit: glass with a sky glint, a sill.
        let glass = light.still(RGB(hex: 0x1E2838).mixed(light.sky3, 0.35))
        let glint = light.still(RGB(hex: 0x1E2838).mixed(light.sky1, 0.65))
        let frame = light.still(b.texture == .panel ? b.mortar : b.trim.mixed(b.wall, 0.3))
        for r in 0..<b.rows {
            for col in 0..<b.cols {
                let wx = b.gridX + col * b.pitchX, wy = b.gridY + r * b.pitchY
                if col == b.bladeCol { continue }
                c.fillRect(x: wx, y: wy, w: b.winW, h: b.winH, glass)
                c.plot(wx, wy, glint)
                c.plot(wx + 1, wy, glint)
                c.plot(wx, wy + 1, glint)
                if b.texture != .panel {
                    c.fillRect(x: wx - 1, y: wy + b.winH, w: b.winW + 2, h: 1, trim)
                    if b.texture == .brick { c.fillRect(x: wx, y: wy - 1, w: b.winW, h: 1, frame) }
                    if b.winW >= 6 { c.fillRect(x: wx + b.winW / 2, y: wy, w: 1, h: b.winH, frame) }
                }
            }
        }
        paintShopfront(c, b, light)
    }

    private func paintRoof(_ c: ColorCanvas, _ b: CityBuilding, _ light: CityLight) {
        let dark = light.still(RGB(hex: 0x3A3632)), metal = light.still(RGB(hex: 0x6A6E74))
        let wood = light.still(RGB(hex: 0x7A5434)), woodDark = light.still(RGB(hex: 0x553820))
        switch b.roof {
        case .waterTower:
            for t in waterTowers where t.x >= b.x && t.x < b.x + b.w {
                // Legs, then the barrel with its hoops, then the cone.
                c.fillRect(x: t.x + 2, y: t.y + 17, w: 1, h: 8, dark)
                c.fillRect(x: t.x + t.w - 3, y: t.y + 17, w: 1, h: 8, dark)
                c.fillRect(x: t.x + t.w / 2, y: t.y + 17, w: 1, h: 8, dark)
                c.line(from: Vec2(Double(t.x + 2), Double(t.y + 18)), to: Vec2(Double(t.x + t.w - 3), Double(t.y + 24)), dark)
                c.fillRect(x: t.x + 1, y: t.y + 7, w: t.w - 2, h: 10, wood)
                for sx in stride(from: t.x + 2, to: t.x + t.w - 2, by: 3) { c.fillRect(x: sx, y: t.y + 7, w: 1, h: 10, woodDark) }
                c.fillRect(x: t.x + 1, y: t.y + 9, w: t.w - 2, h: 1, dark)
                c.fillRect(x: t.x + 1, y: t.y + 14, w: t.w - 2, h: 1, dark)
                for k in 0..<6 {
                    c.fillRect(x: t.x + k + 1, y: t.y + 6 - k, w: t.w - 2 - 2 * k, h: 1, k == 0 ? woodDark : dark)
                }
                c.plot(t.x + t.w / 2, t.y, dark)
            }
        case .antenna:
            for a in antennas where a.x >= b.x && a.x < b.x + b.w {
                c.fillRect(x: a.x, y: a.top, w: 1, h: b.top - a.top, metal)
                c.fillRect(x: a.x - 2, y: a.top + 6, w: 5, h: 1, metal)
                c.fillRect(x: a.x - 1, y: a.top + 11, w: 3, h: 1, metal)
                c.fillRect(x: a.x - 3, y: b.top - 4, w: 7, h: 4, dark)
            }
        case .acUnits:
            var ux = b.x + 6
            while ux < b.x + b.w - 14 {
                c.fillRect(x: ux, y: b.top - 6, w: 10, h: 6, metal)
                c.fillRect(x: ux + 1, y: b.top - 5, w: 4, h: 4, dark)
                c.fillRect(x: ux, y: b.top - 6, w: 10, h: 1, light.still(RGB(hex: 0x8A8E94)))
                ux += 18
            }
        case .garden:
            // The beds; what grows in them is painted every frame, through the year.
            let pot = light.still(RGB(hex: 0x8A4A2A)), rim = light.still(RGB(hex: 0xA8603A))
            var gx = b.x + 4
            while gx < b.x + b.w - 8 {
                c.fillRect(x: gx, y: b.top - 3, w: 6, h: 3, pot)
                c.fillRect(x: gx, y: b.top - 3, w: 6, h: 1, rim)
                gx += 9
            }
        case .chimney:
            for ch in chimneys where ch.x >= b.x && ch.x < b.x + b.w {
                c.fillRect(x: ch.x, y: ch.y, w: 6, h: 9, light.still(b.wall.mixed(b.mortar, 0.5)))
                c.fillRect(x: ch.x - 1, y: ch.y, w: 8, h: 2, light.still(b.trim))
            }
        case .bulkhead:
            let r = bulkhead
            let walls = light.still(b.wall.mixed(b.trim, 0.25))
            // The vent: a pipe with a hood.
            let v = vent
            c.fillRect(x: v.x, y: v.y + 2, w: 3, h: b.top - v.y - 2, metal)
            c.fillRect(x: v.x + 2, y: v.y + 2, w: 1, h: b.top - v.y - 2, dark)
            c.fillRect(x: v.x - 1, y: v.y, w: 5, h: 2, light.still(RGB(hex: 0x8A8E94)))
            c.fillRect(x: v.x - 1, y: v.y + 1, w: 5, h: 1, dark)
            c.fillRect(x: r.x, y: r.y, w: r.w, h: r.h, walls)
            c.fillRect(x: r.x - 1, y: r.y - 1, w: r.w + 2, h: 2, light.still(b.trim))
            c.fillRect(x: r.x + 5, y: r.y + 4, w: 6, h: r.h - 4, light.still(RGB(hex: 0x3A2A22)))
            c.plot(r.x + 9, r.y + 9, metal)
        case .flat, .billboard: break
        }
    }

    /// Iron landings and ladders, drawn over the windows every frame (a lit window stays behind them).
    func paintFireEscape(_ c: ColorCanvas, _ b: CityBuilding, _ light: CityLight) {
        let iron = light.still(RGB(hex: 0x24262A))
        let left = b.gridX - 2, w = min(b.w - 6, b.pitchX * 2 + b.winW - 2 + 4)
        for r in 0..<b.rows {
            let y = b.gridY + r * b.pitchY + b.winH + 1
            c.fillRect(x: left, y: y, w: w, h: 1, iron)
            var rx = left
            while rx < left + w { c.plot(rx, y - 1, iron); c.plot(rx, y - 2, iron); rx += 2 }
            c.fillRect(x: left, y: y - 3, w: w, h: 1, iron)
            if r < b.rows - 1 { // the ladder down to the next landing
                let ly = y + 1, ldx = (r & 1 == 0) ? left + w - 3 : left + 2
                let dir = (r & 1 == 0) ? -1 : 1
                for k in 0..<(b.pitchY - 1) { c.plot(ldx + dir * k * 9 / max(1, b.pitchY), ly + k, iron) }
            }
        }
    }

    private func paintShopfront(_ c: ColorCanvas, _ b: CityBuilding, _ light: CityLight) {
        let G = groundY
        if b.role == .tower {
            // A lobby: tall glass doors under a canopy.
            let glass = light.still(RGB(hex: 0x24303C).mixed(light.sky2, 0.25))
            let frame = light.still(b.trim)
            c.fillRect(x: b.x + 4, y: G - 24, w: b.w - 8, h: 2, frame)
            c.fillRect(x: b.x + 6, y: G - 22, w: b.w - 12, h: 22, glass)
            var fx = b.x + 6
            while fx < b.x + b.w - 6 { c.fillRect(x: fx, y: G - 22, w: 1, h: 22, frame); fx += 7 }
            return
        }
        let shop = CityLayout.shops[b.shop]
        // The sign board.
        let board = light.still(RGB(hex: 0x2A2624)), boardEdge = light.still(b.trim)
        c.fillRect(x: b.x + 3, y: G - 30, w: b.w - 6, h: 9, boardEdge)
        c.fillRect(x: b.x + 4, y: G - 29, w: b.w - 8, h: 7, board)
        // Painted letters by day; a neon board's tubes, unlit. (The lit version is drawn per frame.)
        let paint = light.still(shop.neon ? RGB(hex: shop.neonColor).mixed(RGB(hex: 0x2A2624), 0.55) : RGB(hex: 0xD8C8A0))
        let tw = CityFont.small.width(of: shop.name)
        CityFont.small.draw(shop.name, into: c, x: b.x + b.w / 2 - tw / 2, y: G - 28, paint)
        // The awning: stripes and a scalloped hem.
        let a = light.still(RGB(hex: shop.awningA)), bcol = light.still(RGB(hex: shop.awningB))
        for y in (G - 21)..<(G - 16) {
            for x in (b.x + 2)..<(b.x + b.w - 2) {
                let stripe = ((x - b.x) / 3) & 1 == 0
                if y == G - 17, (x - b.x) & 1 == 1 { continue }
                c.plot(x, y, stripe ? a : bcol)
            }
        }
        c.fillRect(x: b.x + 2, y: G - 21, w: b.w - 4, h: 1, light.still(RGB(hex: shop.awningA).mixed(.black, 0.3)))
        // The window and the door.
        let winX = b.x + 5, winW = Int(Double(b.w) * 0.56)
        let glass = light.still(RGB(hex: 0x1C2430).mixed(light.sky2, 0.3))
        let frame = light.still(b.trim)
        c.fillRect(x: winX - 1, y: G - 16, w: winW + 2, h: 15, frame)
        c.fillRect(x: winX, y: G - 15, w: winW, h: 13, glass)
        c.line(from: Vec2(Double(winX + 2), Double(G - 3)), to: Vec2(Double(winX + 9), Double(G - 14)),
               light.still(RGB(hex: 0x1C2430).mixed(light.sky1, 0.6)))
        let doorX = b.x + b.w - 14
        c.fillRect(x: doorX - 1, y: G - 16, w: 9, h: 16, frame)
        c.fillRect(x: doorX, y: G - 15, w: 7, h: 15, light.still(RGB(hex: 0x3A2A22)))
        c.fillRect(x: doorX + 1, y: G - 13, w: 5, h: 5, glass)
        c.plot(doorX + 5, G - 7, light.still(RGB(hex: 0xC8A040)))
        c.fillRect(x: b.x + 1, y: G - 1, w: b.w - 2, h: 1, light.still(b.mortar))
    }

    private func paintBillboardFrame(_ c: ColorCanvas, _ light: CityLight) {
        let r = billboard
        let steel = light.still(RGB(hex: 0x3A3E46)), steelLit = light.still(RGB(hex: 0x5A5E66))
        let b = buildings[billboardBuilding]
        // Legs and a catwalk.
        for lx in [r.x + 10, r.x + r.w / 2 - 1, r.maxX - 12] {
            c.fillRect(x: lx, y: r.maxY, w: 2, h: b.top - r.maxY, steel)
        }
        c.fillRect(x: r.x + 4, y: r.maxY + 2, w: r.w - 8, h: 1, steelLit)
        var rx = r.x + 4
        while rx < r.maxX - 4 { c.plot(rx, r.maxY + 1, steel); rx += 3 }
        c.line(from: Vec2(Double(r.x + 11), Double(r.maxY + 3)), to: Vec2(Double(r.x + r.w / 2), Double(b.top - 1)), steel)
        c.line(from: Vec2(Double(r.maxX - 11), Double(r.maxY + 3)), to: Vec2(Double(r.x + r.w / 2), Double(b.top - 1)), steel)
        // The frame, then the dark LED face (its pixels are drawn per frame).
        c.fillRect(x: r.x, y: r.y, w: r.w, h: r.h, steel)
        c.fillRect(x: r.x, y: r.y, w: r.w, h: 1, steelLit)
        let f = face
        c.fillRect(x: f.x, y: f.y, w: f.w, h: f.h, RGB(hex: 0x0C0E12))
    }

    private func paintStreet(_ c: ColorCanvas, _ light: CityLight) {
        let G = groundY
        // The far sidewalk, its joints, the curb.
        let pave = light.still(RGB(hex: 0x6E6A66)), joint = light.still(RGB(hex: 0x56524E))
        c.fillRect(x: 0, y: G, w: W, h: 17, pave)
        c.fillRect(x: 0, y: G, w: W, h: 1, joint)
        for x in stride(from: 0, to: W, by: 14) { c.line(from: Vec2(Double(x), Double(G + 1)), to: Vec2(Double(x - 6), Double(G + 16)), joint) }
        c.fillRect(x: 0, y: curbY, w: W, h: 1, light.still(RGB(hex: 0x9A9690)))
        c.fillRect(x: 0, y: curbY + 1, w: W, h: 1, light.still(RGB(hex: 0x4A4744)))
        // The road: asphalt with a little grit, the centre line.
        let tar = light.still(RGB(hex: 0x38383E)), grit = light.still(RGB(hex: 0x2E2E34)), grit2 = light.still(RGB(hex: 0x44444A))
        for y in roadTop..<frontCurbY {
            for x in 0..<W {
                let h = CityHash.unit(UInt32(truncatingIfNeeded: x), UInt32(truncatingIfNeeded: y &* 7919))
                c.plot(x, y, h < 0.06 ? grit : h > 0.96 ? grit2 : tar)
            }
        }
        let line = light.still(RGB(hex: 0xC8A030))
        var dx = 0
        while dx < W { c.fillRect(x: dx, y: centreLineY, w: 9, h: 1, line); dx += 16 }
        // A manhole or two.
        let iron = light.still(RGB(hex: 0x2A2A2E))
        for mx in [W / 5, W * 3 / 5 + 17] {
            c.fillRect(x: mx, y: farLaneY + 6, w: 10, h: 2, iron)
            c.fillRect(x: mx + 1, y: farLaneY + 5, w: 8, h: 1, iron)
        }
        // The near curb and a strip of sidewalk.
        c.fillRect(x: 0, y: frontCurbY, w: W, h: 1, light.still(RGB(hex: 0x8A8680)))
        c.fillRect(x: 0, y: frontCurbY + 1, w: W, h: H - frontCurbY - 1, light.still(RGB(hex: 0x5E5A56)))
        for x in stride(from: 7, to: W, by: 18) { c.fillRect(x: x, y: frontCurbY + 2, w: 1, h: H - frontCurbY - 2, joint) }
        paintFurniture(c, light)
    }

    private func paintFurniture(_ c: ColorCanvas, _ light: CityLight) {
        let G = groundY
        let post = light.still(RGB(hex: 0x2E3A34)), postLit = light.still(RGB(hex: 0x4A5A50))
        // The trees' grates (the trees themselves are painted every frame, through the year).
        let grate = light.still(RGB(hex: 0x2A2A2A))
        for t in trees { c.fillRect(x: t.x - 4, y: G + 13, w: 9, h: 1, grate) }
        // Lamp posts: a pole from the curb, an arm, a head.
        for l in lamps {
            c.fillRect(x: l, y: lampHeadY + 2, w: 2, h: curbY - lampHeadY - 2, post)
            c.fillRect(x: l, y: lampHeadY + 2, w: 1, h: curbY - lampHeadY - 2, postLit)
            c.fillRect(x: l - 1, y: curbY - 3, w: 4, h: 3, post)
            c.fillRect(x: l - 4, y: lampHeadY, w: 10, h: 2, post)
            c.fillRect(x: l - 3, y: lampHeadY + 2, w: 8, h: 1, light.still(RGB(hex: 0x8A8670)))
        }
        // The bus stop: a shelter and its sign.
        let s = busStopX
        let glass = light.still(RGB(hex: 0x3A5060).mixed(light.sky2, 0.3))
        c.fillRect(x: s, y: G - 16, w: 28, h: 2, post)
        c.fillRect(x: s, y: G - 14, w: 1, h: 27, post)
        c.fillRect(x: s + 27, y: G - 14, w: 1, h: 27, post)
        c.fillRect(x: s + 1, y: G - 14, w: 26, h: 18, glass)
        c.fillRect(x: s + 4, y: G + 6, w: 20, h: 2, light.still(RGB(hex: 0x6A4A30)))
        c.fillRect(x: s + 5, y: G + 8, w: 1, h: 4, post)
        c.fillRect(x: s + 22, y: G + 8, w: 1, h: 4, post)
        c.fillRect(x: s + 31, y: G - 18, w: 1, h: 31, post)
        c.fillRect(x: s + 29, y: G - 24, w: 11, h: 7, light.still(RGB(hex: 0x2A5AA8)))
        CityFont.small.draw("BUS", into: c, x: s + 30, y: G - 23, light.still(RGB(hex: 0xE8E8E8)))
        // A hydrant and a mailbox.
        let red = light.still(RGB(hex: 0xB8302A)), redDark = light.still(RGB(hex: 0x7A1E1A))
        let hx = hydrantX
        c.fillRect(x: hx, y: G + 7, w: 4, h: 7, red)
        c.fillRect(x: hx - 1, y: G + 9, w: 6, h: 2, redDark)
        c.fillRect(x: hx + 1, y: G + 6, w: 2, h: 1, red)
        let blue = light.still(RGB(hex: 0x2A4A8A)), blueDark = light.still(RGB(hex: 0x1A2E5A))
        let mx = mailboxX
        c.fillRect(x: mx, y: G + 2, w: 7, h: 9, blue)
        c.fillRect(x: mx, y: G + 2, w: 7, h: 1, blueDark)
        c.fillRect(x: mx + 1, y: G + 4, w: 5, h: 1, blueDark)
        c.fillRect(x: mx + 1, y: G + 11, w: 1, h: 3, blueDark)
        c.fillRect(x: mx + 5, y: G + 11, w: 1, h: 3, blueDark)
    }
}
