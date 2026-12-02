import Foundation

// The scenes the web build carries (VX-1099), in the web page's play order: ONE LINE PER SCENE, between
// the markers. `Web/build.sh` reads these lines to decide which scene folders go into the WebAssembly
// module (a scene's folder is the one under `Scenes/` that declares its type), so adding a scene to the
// page is adding its line here, at its place in the order — nothing else. A scene with a year names
// its year's adapter (`WebYear`, written once per seasonal scene in WebYear.swift).
//
// `drawsPointer` says the scene paints its own stand-in for the pointer (a dragonfly, a strider, a
// butterfly…), so the page hides the system cursor over it, as the Mac does. Read from each scene's
// source (2026-11-27): every scene below draws one; only the frozen `koi` ignores the pointer.
//
// This file is compiled on the Mac too (the glue's tests and the comparison harness use it), where the
// Mac's own `SceneRegistry` is untouched; in the web build it also stands in for `SceneRegistry`.

public struct WebScene: @unchecked Sendable {
    public let type: any AmbientScene.Type
    public let drawsPointer: Bool
    /// The scene's year, when it keeps one.
    let year: WebYear?

    init(_ type: any AmbientScene.Type, drawsPointer: Bool, year: WebYear? = nil) {
        self.type = type
        self.drawsPointer = drawsPointer
        self.year = year
    }

    public var name: String { type.name }
    public var title: String { type.title }
    public var group: SceneGroup { type.group }
    public var isColor: Bool { type.isColor }
    public var seasonal: Bool { year != nil }
    /// Where spring, summer, autumn and winter each read as themselves (page phases; WebYear.swift), for a
    /// scene with a year.
    public var seasons: [Double]? { year?.seasons }
}

public enum WebScenes {
    /// The page's scenes, in its play order.
    public static let listed: [WebScene] = [
        // web-scenes-begin
        WebScene(KoiColorPond.self, drawsPointer: true),
        WebScene(PlanetsScene.self, drawsPointer: true),
        WebScene(KoiRipplePond.self, drawsPointer: true),
        WebScene(JellyfishScene.self, drawsPointer: true),
        WebScene(ReefScene.self, drawsPointer: true),
        WebScene(TeaGarden.self, drawsPointer: true, year: .teaGarden),
        WebScene(Bonsai.self, drawsPointer: true, year: .bonsai),
        WebScene(Valley.self, drawsPointer: true, year: .valley),
        WebScene(HighCountry.self, drawsPointer: true, year: .highCountry),
        WebScene(CityScene.self, drawsPointer: true, year: .city),
        WebScene(Starlings.self, drawsPointer: true),
        WebScene(FireflyMeadow.self, drawsPointer: true),
        WebScene(NightSky.self, drawsPointer: true),
        WebScene(RainWindow.self, drawsPointer: true),
        WebScene(SandGarden.self, drawsPointer: true),
        // web-scenes-end
    ]

    /// Carried and reachable by name, never listed: the Director's floor (`koi`, frozen, takes no pointer).
    public static let unlisted: [WebScene] = [
        // web-unlisted-begin
        WebScene(KoiPond.self, drawsPointer: false),
        // web-unlisted-end
    ]

    /// Every scene the module carries: the listed ones in order, then the unlisted. Built once (the page
    /// reads it every frame, through the scene's name and its year).
    public static let all: [WebScene] = listed + unlisted

    public static func scene(named name: String) -> WebScene? {
        all.first { $0.name == name }
    }

    /// The catalog as the page reads it (`scenes.json`, `engine.scenes`): one object per scene, in the
    /// play order, written by hand (the web build has no JSON encoder). A scene with a year carries
    /// `"seasons"` (four page phases); `unlisted` ones carry `"listed": false`.
    public static func catalogJSON(includeUnlisted: Bool) -> String {
        let entries = includeUnlisted ? all : listed
        var out = "[\n"
        for (i, s) in entries.enumerated() {
            out += "  {\"name\": \(jsonString(s.name)), \"title\": \(jsonString(s.title)), \"group\": \(jsonString(s.group.rawValue)), "
            out += "\"color\": \(s.isColor), \"seasonal\": \(s.seasonal), \"drawsPointer\": \(s.drawsPointer)"
            if let p = s.seasons { out += ", \"seasons\": [" + p.map { "\($0)" }.joined(separator: ", ") + "]" }
            if includeUnlisted { out += ", \"listed\": \(i < listed.count)" }
            out += "}" + (i + 1 < entries.count ? ",\n" : "\n")
        }
        return out + "]\n"
    }

    static func jsonString(_ s: String) -> String {
        var out = "\""
        for u in s.unicodeScalars {
            switch u {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            default:
                if u.value < 0x20 {
                    let hex = String(u.value, radix: 16)
                    out += "\\u" + String(repeating: "0", count: 4 - hex.count) + hex
                } else {
                    out.unicodeScalars.append(u)
                }
            }
        }
        return out + "\""
    }
}
