import Foundation

/// Where a saved clip goes: `<folder>/<scene>-<yyyy-MM-dd-HHmmss>.mp4`, by default in
/// `~/Movies/Ambient`, never over an existing file (`-2`, `-3`, … are appended). Pinned in ClipTests.
public enum ClipName {
    /// `~/Movies/Ambient`.
    public static var defaultFolder: URL {
        let movies = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Movies", isDirectory: true)
        return movies.appendingPathComponent("Ambient", isDirectory: true)
    }

    /// The file name alone, pure: `koi-color-2026-11-22-093005.mp4`, or `…-2.mp4` for `attempt` 2. The
    /// time is read in `timeZone` (her own, by default). A scene name keeps letters, digits, `-` and `_`;
    /// anything else becomes `-`; an empty name is `clip`.
    public static func fileName(scene: String, date: Date, timeZone: TimeZone = .current, attempt: Int = 1) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let stamp = String(format: "%04d-%02d-%02d-%02d%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0,
                           c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
        let safe = String(scene.unicodeScalars.map { s -> Character in
            let ok = (s.isASCII && (CharacterSet.alphanumerics.contains(s))) || s == "-" || s == "_"
            return ok ? Character(s) : "-"
        })
        let name = safe.isEmpty ? "clip" : safe
        return attempt > 1 ? "\(name)-\(stamp)-\(attempt).mp4" : "\(name)-\(stamp).mp4"
    }

    /// The first free name in `folder` (made, with its parents, when it is missing). Throws
    /// `ClipError.cannotWriteFolder` when the folder cannot be made.
    public static func url(scene: String, date: Date, in folder: URL = defaultFolder,
                           timeZone: TimeZone = .current) throws -> URL {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            throw ClipError.cannotWriteFolder(path: folder.path, reason: error.localizedDescription)
        }
        var attempt = 1
        while true {
            let url = folder.appendingPathComponent(fileName(scene: scene, date: date, timeZone: timeZone, attempt: attempt))
            if !fm.fileExists(atPath: url.path) { return url }
            attempt += 1
        }
    }
}
