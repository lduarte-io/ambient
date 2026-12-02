import Foundation

// The animals' pictures, typed pixel by pixel (ReefInk's characters; every animal faces right, its tail
// on the left). The small school fish have two frames, tail open and tail shut; the larger animals are
// one picture that swims by a wave run down its columns (ReefSprite.draw(wave:)).

enum ReefArt {
    // MARK: The schools (two frames each)

    static let chromis = [
        ReefSprite(["B..BBB..", "BBBbbbB.", ".BbbbnbB", "BBBcccB.", "B..BBB.."]),
        ReefSprite(["...BBB..", ".BBbbbB.", "BBbbbnbB", ".BBcccB.", "...BBB.."]),
    ]
    static let anthias = [
        ReefSprite(["O..OOO..", "OOOoooO.", ".OooonoO", "OOOpppO.", "O..OOO.."]),
        ReefSprite(["...OOO..", ".OOoooO.", "OOooonoO", ".OOpppO.", "...OOO.."]),
    ]
    static let tang = [
        ReefSprite(["....YYY..", "Y..YyyyY.", "YYYyyyyyY", ".YyyyynyY", "YYYyyyyyY", "Y..YyyyY.", "....YYY.."]),
        ReefSprite(["....YYY..", "...YyyyY.", ".YYyyyyyY", "YYyyyynyY", ".YYyyyyyY", "...YyyyY.", "....YYY.."]),
    ]
    /// Sergeant-majors: yellow above, white below, dark bars down the whole body.
    static let sergeant = [
        ReefSprite(["K...KKKK..", "KK.KkykyK.", ".KKykykynK", ".KKwkwkwwK", "KK.KkwkwK.", "K...KKKK.."]),
        ReefSprite(["....KKKK..", "...KkykyK.", "KKKykykynK", "KKKwkwkwwK", "...KkwkwK.", "....KKKK.."]),
    ]
    /// Blue tangs: royal blue, a black sweep from eye to tail, a yellow tail.
    static let blueTang = [
        ReefSprite(["....BBBBB..", "yy.BbbbbbB.", "yyBbkkkbbbB", ".yBbbbkkbnB", "yyBbbbbbbbB", "yy.BbbbbbB.", "....BBBBB.."]),
        ReefSprite(["....BBBBB..", "...BbbbbbB.", ".yBbkkkbbbB", "yyBbbbkkbnB", ".yBbbbbbbbB", "...BbbbbbB.", "....BBBBB.."]),
    ]
    static let fusilier = [
        ReefSprite(["B..BBBB.", "BBByyyyB", ".BWWWnWB", "B..BBBB."]),
        ReefSprite(["...BBBB.", ".BByyyyB", "BBWWWnWB", "...BBBB."]),
    ]
    /// A fish too far off to be more than a dash.
    static let speck = [ReefSprite(["K.KK", "KKKK"]), ReefSprite([".KKK", "KKKK"])]
    /// By school kind: 0 chromis, 1 anthias, 2 yellow tang, 3 sergeant-major, 4 fusilier, 5 far specks,
    /// 6 blue tang.
    static let schools: [[ReefSprite]] = [chromis, anthias, tang, sergeant, fusilier, speck, blueTang]

    /// The pointer's stand-in: a cleaner wrasse.
    static let wrasse = [
        ReefSprite(["b.bbbbb.", "kkkkkknk", "b.wwwww."]),
        ReefSprite([".bbbbbb.", "kkkkkknk", ".bwwwww."]),
    ]

    // MARK: The reef's own fish

    static let clownfish = ReefSprite([
        "...kkkkkk..",
        "kk.kowoowk.",
        "kowoowoownk",
        "kowoowoowok",
        "kk.kowoowk.",
        "...kkkkkk..",
    ])
    static let angelfish = ReefSprite([
        "......kkk...",
        "....kkbybk..",
        "...kbybybyk.",
        "k.kbybybybk.",
        "kkkybybybyyk",
        "kyybybybynyk",
        "kkkybybybyyk",
        "k.kbybybybk.",
        "...kbybybyk.",
        "....kkbybk..",
        "......kkk...",
    ])
    static let butterfly = ReefSprite([
        "....kkkk..",
        "...kyyyyk.",
        "k.kyywwkyk",
        "kkyywwwknk",
        "k.kyywwkwk",
        "...kyyyyk.",
        "....kkkk..",
    ])
    static let parrotfish = ReefSprite([
        "......kkkkkkk.....",
        "k...kkcccccccckk..",
        "kk.kcpcgcgcgccppk.",
        "kckccgcgcgcgccpnpk",
        "kcccgcgcgcgccppppy",
        "kckccgcgcgcgccpppk",
        "kk.kcpcgcgcgcccpk.",
        "k...kkccccccckk...",
        "......kkkkkk......",
    ])
    static let puffer = ReefSprite([
        "....kkkk...",
        "k..ktttttk.",
        "kkktTttTttk",
        "kttttttnttk",
        "kkkmmmmmmmk",
        "k..kmmmmmk.",
        "....kkkk...",
    ])

    // MARK: The dwellers

    static let seahorse = ReefSprite([
        "...kk.....",
        "..kyyk....",
        ".kyyyykk..",
        ".kyynyyyk.",
        ".kyyykkkk.",
        "..kyyk....",
        "..kyYyk...",
        ".kyyYyyk..",
        "kyyyYyyyk.",
        "kyyyYyyyk.",
        ".kyyYyyk..",
        "..kyYyk...",
        "...kyyk...",
        "...kyyk.k.",
        "....kyykyk",
        ".....kyyk.",
        "......kk..",
    ])
    static let crab = [
        ReefSprite(["k.k.....k.k", "krk.kkk.krk", ".kkkrrrkkk.", "..krnrnrk..", ".kkrrrrrkk.", "k.k.k.k.k.k"]),
        ReefSprite([".kk.....kk.", "krk.kkk.krk", ".kkkrrrkkk.", "..krnrnrk..", ".kkrrrrrkk.", ".k.k.k.k.k."]),
    ]
    static let hermit = [
        ReefSprite(["..kkkk...", ".kmttmk..", "kmtmmtmk.", "kttmttmkk", ".kkkkkook", "..k.kokok"]),
        ReefSprite(["..kkkk...", ".kmttmk..", "kmtmmtmk.", "kttmttmkk", ".kkkkkook", "...k.kkok"]),
        ReefSprite(["..kkkk...", ".kmttmk..", "kmtmmtmk.", "kttmttmk.", ".kkkkkk..", "........."]),
    ]
    static let starfish = ReefSprite([
        "...k...",
        "..kOk..",
        "kkkOkkk",
        "kOOOOOk",
        ".kOOOk.",
        ".kOkOk.",
        ".kk.kk.",
    ])
    /// The moray's head, shut and gaping. Rows 1…7 of its first columns match the body drawn live
    /// (outline, green ×4, olive belly, outline), so the neck joins seamlessly. Dark greens and an olive
    /// eye: it sits in one place for long stretches, so no ink here is bright (burn-in).
    static let moray = [
        ReefSprite([
            "....kkkkk......",
            "kkkkGGGGGkkk...",
            "GGGGGGGGGGGGkk.",
            "GGGGGGGGLnGGGGk",
            "GGGGGGGGGGGGGGk",
            "GGGGGGGGGkkkkkk",
            "LLLLLLLLLLLLLk.",
            "kkkkkkkkkkkkk..",
        ]),
        ReefSprite([
            "....kkkkk......",
            "kkkkGGGGGkkk...",
            "GGGGGGGGGGGGkk.",
            "GGGGGGGGLnGGGGk",
            "GGGGGGGGGGkkkkk",
            "GGGGGGGGGknwnwk",
            "LLLLLLLLknnnnk.",
            "kkkkLLLLLLLLk..",
            "....kkkkkkkk...",
        ]),
    ]
    /// A spiny lobster's front, peeking out of its crevice (its feelers are drawn live).
    static let lobster = ReefSprite([
        "........k.k...",
        "..kkkkkkrkrk..",
        "kkrOrrOrrrrrk.",
        "rrrrrrrrOrrrrk",
        "OrrrOrrrrrrrk.",
        "kkrkkrkkrkkrk.",
        "..k..k..k..k..",
    ])
    static let shrimp = [
        ReefSprite(["w...w.", ".rwrwr", "krwrwk", ".k.k.k"]),
        ReefSprite([".w.w..", ".rwrwr", "krwrwk", "k.k.k."]),
    ]
    /// The octopus's mantle and head; its skin inks are repainted to match the reef, its eyes (at rows
    /// 9–10) and its arms (from the bottom row) drawn live.
    static let octopus = ReefSprite([
        "....kkkkk....",
        "..kkAAAAAkk..",
        ".kAAAAAAAAAk.",
        ".kAAaAAAAaAk.",
        "kAAAAAAAAAAAk",
        "kAaAAAAAAAaAk",
        "kAAAAAaAAAAAk",
        ".kAAAAAAAAAk.",
        "..kAAAAAAAk..",
        ".kAAAAAAAAAk.",
        "kAAAAAAAAAAAk",
        "kAAAAAAAAAAAk",
        ".kaAAAAAAAak.",
    ])
}
