import Foundation

// The config's files (split from Config.swift for VX-1099, unchanged): reading the repo's default file and
// her file, and writing her sparse file. The rest of the config is pure and lives in Config.swift, which
// the web build (Web/build.sh) compiles without Foundation; this file is the Mac's alone.

extension AmbientConfig {
    // MARK: Files

    /// The user's config, written by the settings pane: `~/Library/Application Support/Ambient/config.json`.
    public static var userConfigURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Ambient/config.json")
    }

    /// One file, exactly: no layering. A missing or unreadable file gives the defaults and says why.
    public static func load(_ url: URL?) -> (AmbientConfig, String?) {
        guard let url else { return (AmbientConfig(), nil) }
        do {
            return (try JSONDecoder().decode(AmbientConfig.self, from: Data(contentsOf: url)), nil)
        } catch {
            return (AmbientConfig(), "config \(url.path) unreadable (\(error)); using defaults")
        }
    }

    /// The config the app runs on: the built-in defaults, then the repo's default file, then the user's
    /// file over it. Each key a later file sets wins. A later file's scene entry changes only the fields
    /// it has (`weight`, `minutes`; `"minutes": null` hands the scene back to `rotateMinutes`) and leaves
    /// the rest of that scene, and every scene it does not name, as the files below say. A user file that
    /// does not exist is simply no layer; a file that exists but cannot be read is skipped and named in
    /// the problems. The default file's order is kept as `defaultOrder` whatever hers says.
    public static func load(default defaultURL: URL?, user userURL: URL? = AmbientConfig.userConfigURL)
        -> (config: AmbientConfig, problems: [String]) {
        var config = AmbientConfig()
        var problems: [String] = []
        for (url, optional) in [(defaultURL, false), (userURL, true)] {
            defer { if !optional { config.defaultOrder = config.order } }
            guard let url else { continue }
            if optional, !FileManager.default.fileExists(atPath: url.path) { continue }
            do {
                config.apply(try JSONDecoder().decode(Layer.self, from: Data(contentsOf: url)))
            } catch {
                problems.append("config \(url.path) unreadable (\(error)); skipped")
            }
        }
        return (config, problems)
    }

    /// Writes her file (the settings pane's save): only what this config says beyond `defaults` — the
    /// default layer it is read over, which for the app is the repo's `ambient.json` alone — so nothing
    /// she left at its default is frozen there (`layer(over:)`). Creates the folder when needed; the file
    /// replaces the old one in one move. Read back over the same defaults, it gives this config.
    public func save(to url: URL = AmbientConfig.userConfigURL, over defaults: AmbientConfig = AmbientConfig()) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try layer(over: defaults).fileData().write(to: url, options: .atomic)
    }
}

extension AmbientConfig.Layer {
    /// The file's bytes: pretty, sorted keys, a final newline; `{}` when it says nothing.
    func fileData() throws -> Data {
        guard !isEmpty else { return Data("{}\n".utf8) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        var data = try encoder.encode(self)
        data.append(0x0A)
        return data
    }
}
