import Foundation

// The config (plan §3.1, and notes/vx-1035-plan.md §3): `{ fps, pixelScale, rotateMinutes,
// dissolveSeconds, advance, order, shuffle, speed, scenes: [{ name, weight, minutes? }] }`. The repo's
// `ambient.json` is the default; the user's file — the one the settings pane writes — is layered over
// it. A registered scene no config names plays at weight 1; `weight: 0` turns a scene off; `minutes`
// overrides `rotateMinutes` for that scene. `advance` false holds every scene until asked, whatever its
// minutes say (the panel's "stay until Space"). `order` is the play order by scene name (`playOrder`
// resolves it), `shuffle` swaps the order for the weighted-random pick, and `speed` is how fast the
// scenes' own time runs.
//
// Her file is SPARSE (R-997-9, "saving settings shouldn't lock those in"): a save writes only what
// differs from the default layer — a key, a scene's entry and each field inside it only when its value
// is not the default's — so everything she has left alone keeps following the default file, including
// when the defaults change later. A file written whole by an older build still loads as it always did;
// its values that equal the defaults simply stop being written at the next save.

public struct SceneWeight: Codable, Sendable, Equatable {
    public var name: String
    /// The scene's share of the weighted pick; 0 = off.
    public var weight: Double
    /// Minutes this scene plays before the next one; nil = the config's `rotateMinutes`; 0 = it stays
    /// until asked to move on.
    public var minutes: Double?

    public init(name: String, weight: Double, minutes: Double? = nil) {
        self.name = name
        self.weight = weight.isFinite ? max(0, weight) : 0
        self.minutes = minutes.flatMap { $0.isFinite ? max(0, $0) : nil }
    }

    enum CodingKeys: String, CodingKey { case name, weight, minutes }

    /// An entry that names a scene and says no weight means weight 1.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(name: try c.decode(String.self, forKey: .name),
                  weight: try c.decodeIfPresent(Double.self, forKey: .weight) ?? 1,
                  minutes: try c.decodeIfPresent(Double.self, forKey: .minutes))
    }

    /// What a scene no config names is: on at weight 1, on the usual minutes.
    static func unnamed(_ name: String) -> SceneWeight { SceneWeight(name: name, weight: 1) }
}

public struct AmbientConfig: Codable, Sendable, Equatable {
    /// Frame cap. The host never wakes faster than this.
    public var fps: Double = 12
    /// Screen points per scene pixel (nearest-neighbour). 3 on the Pro = a 576 × 373 scene.
    public var pixelScale: Double = 3
    /// Minutes before dissolving to the next weighted pick; 0 = never rotate. A scene's own `minutes`
    /// overrides it for that scene.
    public var rotateMinutes: Double = 10
    public var dissolveSeconds: Double = 3
    /// Whether the show moves on by itself when a scene's minutes are up. False — the panel's "stay until
    /// Space" — holds every scene, its own minutes or the usual ones, until Space, the queue, Play or the
    /// command road moves it; the minutes themselves are left as they are, so going on again brings each
    /// back exactly as it was (A1-1, VX-1008: "i shoudl be able to choose whether i want to progress").
    public var advance = true
    /// The play order, by scene name: the default file's, or hers where her file names one (a later
    /// layer's order replaces the one below it whole, like every other key). It need not name every
    /// scene, and may name scenes this build does not know: `playOrder` resolves it.
    public var order: [String] = []
    /// False: rotation, Space and `Director.next()` go in the play order. True: the weighted-random
    /// pick (`weight` is then each scene's share as well as its on/off).
    public var shuffle = false
    /// How fast the scenes' own time runs: 1 is as written; clamped to `speedRange` as it is read. The
    /// rotation's minutes and the dissolve stay real time (`Director.step`).
    public var speed = 1.0
    /// What the config says about particular scenes. A registered scene not named here plays at weight 1.
    public var scenes: [SceneWeight] = []
    /// The default layer's order (the repo's `ambient.json`), whatever her file says over it: where
    /// `playOrder` places a scene her order does not name. Set by the loads, never saved.
    public internal(set) var defaultOrder: [String] = []

    /// The speeds a config may ask for. Outside it, the nearer end; a non-number, 1.
    public static let speedRange: ClosedRange<Double> = 0.25...32

    /// `speed` as the show runs it: inside `speedRange`, and 1 for anything that is not a number.
    public static func clampedSpeed(_ speed: Double) -> Double {
        speed.isFinite ? clamp(speed, speedRange.lowerBound, speedRange.upperBound) : 1
    }

    public init() {}

    enum CodingKeys: String, CodingKey { case fps, pixelScale, rotateMinutes, dissolveSeconds, advance, order, shuffle, speed, scenes }

    /// Missing keys keep their defaults, so a config only needs what it changes. A file read alone is
    /// its own default layer: its order is also its `defaultOrder`.
    public init(from decoder: any Decoder) throws {
        self.init()
        apply(try Layer(from: decoder))
        defaultOrder = order
    }

    // MARK: Scenes

    /// Every registered scene, in registry order, with what this config says of it: its entry, or
    /// weight 1 when the config does not name it. What a settings pane lists (edit, `set`, `save`).
    public var roster: [SceneWeight] { roster(in: .registered) }

    /// The scenes that can actually run: registered, positive weight. Never empty (koi is the floor).
    public var playable: [SceneWeight] { playable(in: .registered) }

    /// Minutes the named scene plays before the next: its own `minutes`, else `rotateMinutes`. 0 = it
    /// stays.
    public func minutes(for name: String) -> Double {
        scenes.first { $0.name == name }?.minutes ?? rotateMinutes
    }

    /// Sets what the config says of one scene, replacing its entry or adding one.
    public mutating func set(_ entry: SceneWeight) {
        if let i = scenes.firstIndex(where: { $0.name == entry.name }) {
            scenes[i] = entry
            var kept = false
            scenes.removeAll { other in
                guard other.name == entry.name else { return false }
                defer { kept = true }
                return kept
            }
        } else {
            scenes.append(entry)
        }
    }

    /// What this config says of the named scene, registered or not: its entry, or what an unnamed
    /// scene is.
    func standing(_ name: String) -> SceneWeight {
        scenes.first { $0.name == name } ?? .unnamed(name)
    }

    func roster(in catalog: SceneCatalog) -> [SceneWeight] {
        catalog.types.map { standing($0.name) }
    }

    func playable(in catalog: SceneCatalog) -> [SceneWeight] {
        let p = roster(in: catalog).filter { $0.weight > 0 }
        return p.isEmpty ? [SceneWeight(name: KoiPond.name, weight: 1, minutes: minutes(for: KoiPond.name))] : p
    }

    // MARK: The play order

    /// Every registered scene, once, in the order the show plays them (on or off — `Director.next()`
    /// skips the ones that are off). What the browser lists.
    public var playOrder: [String] { playOrder(in: .registered) }

    /// The play order resolved against a catalog: the names `order` gives, in its order (a name the
    /// catalog does not know is dropped, a repeat ignored); then every scene it does not name that the
    /// default order does, each placed right after the nearest scene before it in the default order that
    /// is already placed, or at the front if none is — so a scene added to the defaults later lands
    /// beside its neighbours, not at the far end; then every scene neither order names, in registry
    /// order.
    func playOrder(in catalog: SceneCatalog) -> [String] {
        let known = Set(catalog.types.map { $0.name })
        var out: [String] = []
        var placed = Set<String>()
        for name in order where known.contains(name) && !placed.contains(name) {
            out.append(name)
            placed.insert(name)
        }
        for (i, name) in defaultOrder.enumerated() where known.contains(name) && !placed.contains(name) {
            var at = 0
            for j in stride(from: i - 1, through: 0, by: -1) {
                if placed.contains(defaultOrder[j]), let k = out.firstIndex(of: defaultOrder[j]) {
                    at = k + 1
                    break
                }
            }
            out.insert(name, at: at)
            placed.insert(name)
        }
        for type in catalog.types where !placed.contains(type.name) {
            out.append(type.name)
            placed.insert(type.name)
        }
        return out
    }

    // MARK: Layers

    /// One config file as written: only the keys it has.
    struct Layer: Codable, Equatable {
        var fps, pixelScale, rotateMinutes, dissolveSeconds: Double?
        var advance: Bool?
        var order: [String]?
        var shuffle: Bool?
        var speed: Double?
        var scenes: [ScenePatch]?

        var isEmpty: Bool { self == Layer() }
    }

    /// What one layer says of one scene: only the fields it has. `minutes` is doubly optional: absent
    /// (`nil`) = this layer says nothing and the layers below decide; `null` (`.some(nil)`) = the scene
    /// plays for the config's `rotateMinutes`.
    struct ScenePatch: Codable, Equatable {
        var name: String
        var weight: Double?
        var minutes: Double??

        init(name: String, weight: Double? = nil, minutes: Double?? = nil) {
            self.name = name
            self.weight = weight
            self.minutes = minutes
        }

        enum CodingKeys: String, CodingKey { case name, weight, minutes }

        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = try c.decode(String.self, forKey: .name)
            weight = try c.decodeIfPresent(Double.self, forKey: .weight)
            minutes = c.contains(.minutes) ? .some(try c.decodeIfPresent(Double.self, forKey: .minutes)) : nil
        }

        func encode(to encoder: any Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(name, forKey: .name)
            try c.encodeIfPresent(weight, forKey: .weight)
            if case .some(let m) = minutes {
                if let m { try c.encode(m, forKey: .minutes) } else { try c.encodeNil(forKey: .minutes) }
            }
        }

        var saysSomething: Bool { weight != nil || minutes != nil }
    }

    mutating func apply(_ layer: Layer) {
        if let v = layer.fps { fps = clamp(v, 1, 30) }
        if let v = layer.pixelScale { pixelScale = clamp(v, 1, 16) }
        if let v = layer.rotateMinutes { rotateMinutes = max(0, v) }
        if let v = layer.dissolveSeconds { dissolveSeconds = clamp(v, 0, 30) }
        if let v = layer.advance { advance = v }
        if let v = layer.order { order = v }
        if let v = layer.shuffle { shuffle = v }
        if let v = layer.speed { speed = Self.clampedSpeed(v) }
        for patch in layer.scenes ?? [] {
            let below = standing(patch.name)
            set(SceneWeight(name: patch.name, weight: patch.weight ?? below.weight, minutes: patch.minutes ?? below.minutes))
        }
    }

    /// What this config says beyond `defaults`: each key whose value differs, and for each scene only
    /// the fields that differ (a scene that differs in nothing is not named). Applied over `defaults`,
    /// it gives this config's every value back — the four numbers, advance, the order, shuffle and speed, and
    /// each scene's weight and minutes.
    func layer(over defaults: AmbientConfig) -> Layer {
        var l = Layer()
        if fps != defaults.fps { l.fps = fps }
        if pixelScale != defaults.pixelScale { l.pixelScale = pixelScale }
        if rotateMinutes != defaults.rotateMinutes { l.rotateMinutes = rotateMinutes }
        if dissolveSeconds != defaults.dissolveSeconds { l.dissolveSeconds = dissolveSeconds }
        if advance != defaults.advance { l.advance = advance }
        if order != defaults.order { l.order = order }
        if shuffle != defaults.shuffle { l.shuffle = shuffle }
        if speed != defaults.speed { l.speed = speed }
        var names: [String] = []
        for name in scenes.map(\.name) + defaults.scenes.map(\.name) where !names.contains(name) { names.append(name) }
        let patches: [ScenePatch] = names.compactMap { name in
            let mine = standing(name), theirs = defaults.standing(name)
            let patch = ScenePatch(name: name,
                                   weight: mine.weight != theirs.weight ? mine.weight : nil,
                                   minutes: mine.minutes != theirs.minutes ? .some(mine.minutes) : nil)
            return patch.saysSomething ? patch : nil
        }
        l.scenes = patches.isEmpty ? nil : patches
        return l
    }
}
