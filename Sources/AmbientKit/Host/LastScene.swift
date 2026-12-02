import Foundation

// Reopen where she left off (R-1035-6): when the show ends cleanly, the scene on screen is remembered in
// a tiny file beside her config (`last.json` in the folder `--user-config` names — by default
// `~/Library/Application Support/Ambient/` — so a test or a probe with its own config never touches
// hers), and the next launch, by either door, opens on it: unless `--scene` names a scene, or the
// remembered one is no longer registered or is turned off — then the show opens as it always did, on
// the first scene of the play order that is on. Pure but for the two small file acts.

public enum LastScene {
    /// The file's name, beside her config.
    public static let fileName = "last.json"

    /// Where the remembered scene lives for a given user config: the same folder.
    public static func url(besideUserConfig config: URL) -> URL {
        config.deletingLastPathComponent().appendingPathComponent(fileName)
    }

    private struct File: Codable { var scene: String }

    /// The file's bytes for a scene: `{"scene":"valley"}` and a newline.
    public static func contents(scene: String) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var data = (try? encoder.encode(File(scene: scene))) ?? Data()
        data.append(0x0A)
        return data
    }

    /// The scene a file remembers; nil for no file, an unreadable one, or an empty name.
    public static func scene(in data: Data?) -> String? {
        guard let data, let file = try? JSONDecoder().decode(File.self, from: data), !file.scene.isEmpty else { return nil }
        return file.scene
    }

    /// The scene the show opens on: the one `--scene` names when it is a registered scene (on or off —
    /// she asked for it by name); else the remembered one while it is still registered and on; else nil,
    /// which is the show's own start (the first scene of the play order that is on).
    public static func opening(asked: String?, remembered: String?, config: AmbientConfig) -> String? {
        opening(asked: asked, remembered: remembered, config: config, in: .registered)
    }

    static func opening(asked: String?, remembered: String?, config: AmbientConfig, in catalog: SceneCatalog) -> String? {
        if let asked, catalog.type(named: asked) != nil { return asked }
        guard let remembered, catalog.type(named: remembered) != nil, config.isOn(remembered, in: catalog) else { return nil }
        return remembered
    }

    /// What the file at `url` remembers (nil when there is none).
    public static func read(at url: URL) -> String? {
        scene(in: try? Data(contentsOf: url))
    }

    /// Remembers `scene` at `url`, replacing the file in one move; the folder is made when needed.
    public static func remember(_ scene: String, at url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contents(scene: scene).write(to: url, options: .atomic)
    }
}
