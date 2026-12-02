import Foundation

// Rome's sprites, pixel by pixel. Everything faces right; `flip` turns it round.

enum RomeArt {
    // MARK: Vehicles. Body, body shade (b), Glass, tyre (K), hub (U), headLight, Rear light, Seat/dark
    // trim (D), White, Helmet, Skin, shirt (C), Pants.
    static let vehicleKey = "BbGKULRDWHSCP"

    /// A Vespa and its rider.
    static let vespa = RomeSprite([
        ".......HHH......",
        ".......HHS......",
        ".......SSS......",
        "......CCC.......",
        "......CCCC......",
        "......CCCCSD....",
        "......CCC..D....",
        "..DDDDPPPP.DB...",
        ".BBBBBBPPP.BBL..",
        "RBBBBBBBPP.BB...",
        ".BBBBBBBBBBBB...",
        ".bbKKKbbbbbKKK..",
        "..KKUKK...KKUKK.",
        "...KKK.....KKK..",
    ], key: vehicleKey)

    /// The same with someone riding behind, arms round the driver.
    static let vespaTwo = RomeSprite([
        "....WWW.HHH.....",
        "....WSS.HHS.....",
        "....SSS.SSS.....",
        "...RRR.CCC......",
        "...RRRRCCCC.....",
        "...RRRSCCCCSD...",
        "...RRR.CCC..D...",
        "..DDPPPPPPP.DB..",
        ".BBBBBPPPPP.BBL.",
        "RBBBBBBBPPP.BB..",
        ".BBBBBBBBBBBBB..",
        ".bbKKKbbbbbbKKK.",
        "..KKUKK....KKUKK",
        "...KKK......KKK.",
    ], key: vehicleKey)

    /// A small old Fiat, round as a loaf.
    static let fiat = RomeSprite([
        "........BBBBBBBB........",
        "......BBGGGGBGGGBB......",
        ".....BBGGGGGBGGGGBB.....",
        "....BBGGGGGGBGGGGGBB....",
        "..BBBBBBBBBBBBBBBBBBBB..",
        ".BBBBBBBBBBBDBBBBBBBBBBL",
        "RBBBBBBBBBBBDBBBBBBBBBBL",
        "RBBBBBBBBBBBBBBBBBBBBBBB",
        "WbbKKKKbbbbbbbbbbKKKKbbW",
        "..KKUUKK........KKUUKK..",
        "...KKKK..........KKKK...",
    ], key: vehicleKey)

    /// The three-wheeled delivery truck: a tiny cab, a flat bed of crates.
    static let ape = RomeSprite([
        "..................BBBBB...",
        ".................BGGGGB...",
        "..CCC.WWW.CCC....BGGGGGB..",
        "..CCC.WWW.CCC....BGGGGGB..",
        ".DDDDDDDDDDDDDDD.BBBBBBBB.",
        ".BBBBBBBBBBBBBBB.BBBBDBBBL",
        "RBBBBBBBBBBBBBBB.BBBBDBBBL",
        "RbbbbbbbbbbbbbbbbbbbbbbbbB",
        ".bbKKKKbbbbbbbbbbbbbKKKKb.",
        "..KKUUKK...........KKUUKK.",
        "...KKKK.............KKKK..",
    ], key: vehicleKey)
}

// MARK: People (facing right). Hair, Skin, shirt (C, c the far arm), pants (P, p the far leg), shoe (F).

extension RomeArt {
    static let personKey = "HSCcPpF"

    static let strideA = RomeSprite([
        ".......",
        "..HHH..",
        "..HSS..",
        "..SSS..",
        "..CCC..",
        ".CCCCc.",
        "S.CCC.S",
        "..CCC..",
        "..PPP..",
        ".pPPP..",
        ".pp.PP.",
        "pp...PP",
        "pp...PP",
        "FF...FF",
    ], key: personKey)

    static let passing = RomeSprite([
        "..HHH..",
        "..HSS..",
        "..SSS..",
        "..CCC..",
        "..CCC..",
        "..CCC..",
        "..CSC..",
        "..CCC..",
        "..PPP..",
        "..PPP..",
        "..PPP..",
        "..PpP..",
        "..PP...",
        "..FFF..",
    ], key: personKey)

    static let strideB = RomeSprite([
        ".......",
        "..HHH..",
        "..HSS..",
        "..SSS..",
        "..CCC..",
        ".cCCCC.",
        "S.CCC.S",
        "..CCC..",
        "..PPP..",
        ".PPPp..",
        ".PP.pp.",
        "PP...pp",
        "PP...pp",
        "FF...FF",
    ], key: personKey)

    static let standing = RomeSprite([
        "..HHH..",
        "..HSS..",
        "..SSS..",
        "..CCC..",
        ".CCCCC.",
        ".CCCCC.",
        ".SCCCS.",
        "..CCC..",
        "..PPP..",
        "..PPP..",
        "..P.P..",
        "..P.P..",
        "..P.P..",
        ".FF.FF.",
    ], key: personKey)

    /// Sitting at a table, a hand on it.
    static let seatedA = RomeSprite([
        "..HHH..",
        "..HSS..",
        "..SSS..",
        "..CCC..",
        ".CCCCS.",
        ".CCC...",
        ".PPPPP.",
        ".PPPPP.",
        "....PP.",
        "....FF.",
    ], key: personKey)

    /// The same, the hand in the air (talking).
    static let seatedB = RomeSprite([
        "..HHH..",
        "..HSS.S",
        "..SSS.C",
        "..CCCC.",
        ".CCCC..",
        ".CCC...",
        ".PPPPP.",
        ".PPPPP.",
        "....PP.",
        "....FF.",
    ], key: personKey)

    /// A nun: veil (K), coif (W), Skin, shoe (F).
    static let nunKey = "KWSF"
    static let nunA = RomeSprite([
        "..KKK..",
        ".KKWW..",
        ".KWSS..",
        ".KKWW..",
        ".KKKKK.",
        ".KKKKK.",
        ".KKKKS.",
        ".KKKKK.",
        ".KKKKK.",
        ".KKKKK.",
        ".KKKKK.",
        "KKKKKK.",
        "KKKKKKK",
        ".F...F.",
    ], key: nunKey)
    static let nunB = RomeSprite([
        "..KKK..",
        ".KKWW..",
        ".KWSS..",
        ".KKWW..",
        ".KKKKK.",
        ".KKKKK.",
        ".KKKSK.",
        ".KKKKK.",
        ".KKKKK.",
        ".KKKKK.",
        ".KKKKK.",
        ".KKKKKK",
        "KKKKKKK",
        "..F.F..",
    ], key: nunKey)

    /// A priest on a bicycle: Hat, Skin, cassock (K), frame (D), wheel (G), Foot.
    static let bikeKey = "HSKDGF"
    static let priestA = RomeSprite([
        "......HHHHH....",
        ".......HHH.....",
        ".......SSS.....",
        "......KKK......",
        ".....KKKKK.....",
        ".....KKKKSSD...",
        ".....KKKK..D...",
        "...DDKKKK..D...",
        "....DKKK..DD...",
        ".GGGDDKKDDDGGG.",
        "G...GD.K.DG...G",
        "G.G.G.DFD.G.G.G",
        "G...G.....G...G",
        ".GGG.......GGG.",
    ], key: bikeKey)
    static let priestB = RomeSprite([
        "......HHHHH....",
        ".......HHH.....",
        ".......SSS.....",
        "......KKK......",
        ".....KKKKK.....",
        ".....KKKKSSD...",
        ".....KKKK..D...",
        "...DDKKKK..D...",
        "....DKKK..DD...",
        ".GGGDDKKDDDGGG.",
        "G..GGDK..DGG..G",
        "G.G.G.FD..G.G.G",
        "GG..G.....G..GG",
        ".GGG.......GGG.",
    ], key: bikeKey)

    static let kidA = RomeSprite([
        ".HHH.",
        ".HSS.",
        ".SSS.",
        ".CCC.",
        "SCCCS",
        ".CCC.",
        ".PPP.",
        ".P.P.",
        ".F.F.",
    ], key: personKey)
    static let kidB = RomeSprite([
        ".HHH.",
        ".HSS.",
        ".SSS.",
        ".CCC.",
        "SCCC.",
        ".CCCS",
        ".PPP.",
        "P...P",
        "F...F",
    ], key: personKey)

    // MARK: Animals

    /// A pigeon on the ground: Body, neck sheen (N), beaK, Leg.
    static let pigeonKey = "BNKL"
    static let pigeonA = RomeSprite([
        "...N.",
        "BBBNK",
        "BBBB.",
        ".L...",
    ], key: pigeonKey)
    static let pigeonB = RomeSprite([
        "....N",
        "BBBNK",
        "BBBB.",
        "..L..",
    ], key: pigeonKey)
    static let pigeonUp = RomeSprite([
        "B...B",
        ".BNB.",
        "..BBK",
    ], key: pigeonKey)
    static let pigeonDown = RomeSprite([
        ".....",
        ".BNBK",
        "B.B..",
    ], key: pigeonKey)

    /// The cats: fur (O), stripe (o), White, Eye, Nose.
    static let catKey = "OoWEN"
    static let catSit = RomeSprite([
        "......O.O",
        "......OOO",
        ".....OOEO",
        ".....OOON",
        "....OOOW.",
        "...OoOOW.",
        "..OOOoOW.",
        "o.OoOOOW.",
        "oo.OOOWW.",
        ".ooOOOWW.",
    ], key: catKey)
    static let catWalkA = RomeSprite([
        "..........O.O",
        "o.........OOO",
        "o........OOEO",
        ".oOOOOOOOOOON",
        "..OoOOoOOOO..",
        "..OOOOOOOW...",
        "..O..O..O..O.",
        ".O...O..O...O",
    ], key: catKey)
    static let catWalkB = RomeSprite([
        "..........O.O",
        ".o........OOO",
        "o........OOEO",
        ".oOOOOOOOOOON",
        "..OoOOoOOOO..",
        "..OOOOOOOW...",
        "...OO....OO..",
        "...O.O...O.O.",
    ], key: catKey)
    static let catSleep = RomeSprite([
        "....OOOOO...",
        "..OOOoOOOO.O",
        ".OOoOOOOOOOO",
        "oOOOOOOOOOoO",
        ".ooooooooo..",
    ], key: catKey)
    static let catFront = RomeSprite([
        "O.....O",
        "OO...OO",
        "OOOOOOO",
        "OEOOOEO",
        "OOONOOO",
        ".OWWWO.",
        ".OWWWO.",
        ".OOOOO.",
        ".WO.OW.",
    ], key: catKey)

    /// The dog under the table: Dog, dark (K), Tail.
    static let dogKey = "DKT"
    static let dogLieA = RomeSprite([
        ".........D.D",
        "T.......DDDK",
        ".TDDDDDDDDD.",
        ".DDDDDDDDDD.",
    ], key: dogKey)
    static let dogLieB = RomeSprite([
        ".........D.D",
        "........DDDK",
        "TTDDDDDDDDD.",
        ".DDDDDDDDDD.",
    ], key: dogKey)
}
