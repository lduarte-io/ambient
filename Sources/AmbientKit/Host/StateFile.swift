import Foundation

// The state file, `ambient.state` in Ambient's home (AmbientHome): four lines (PID, SCENE, SINCE, WINDOW)
// the show writes once it is truly up, and a fifth, SPEED, only while the scenes run at a speed other than
// 1× (VX-1035; the readers — `bin/ambient` and Variorum's `Tools/stage` hook — read the lines they know by
// name, so a fifth is nothing to them). `bin/ambient` waits for it before it says ON and reads the scene
// and the speed from it, and Variorum's `Tools/stage` hook keys on it (in `~/.variorum`, which is Ambient's
// home on any Mac that has that tool, for a show started once the folder existed: a show already up when the
// first claim ever made it keeps its file in Ambient's own folder, and only the claim poll ends it). It belongs to the process its `PID=` line names: only that process
// removes it (the old StageAmbient writes the same file, and a second Ambient may be refusing while the
// first is up). `bin/ambient` keeps the rule from its side: it removes the file
// only once the pid it names is no live Ambient or StageAmbient — a stale file, a pid reused by another
// program (`clear_stale_state`).

public enum StateFile {
    /// The file's text, as the show writes it. `speed` as the show runs it; a line only when it is not 1.
    public static func contents(pid: Int32, scene: String, since: Date, window: Int, speed: Double = 1) -> String {
        let f = ISO8601DateFormatter()
        f.timeZone = .current
        let pace = AmbientConfig.clampedSpeed(speed) == 1 ? "" : "SPEED=\(SpeedSteps.number(speed))\n"
        return "PID=\(pid)\nSCENE=\(scene)\nSINCE=\(f.string(from: since))\nWINDOW=\(window)\n\(pace)"
    }

    /// The process the file's `PID=` line names (the first such line); nil when it names none.
    public static func pid(in contents: Data) -> Int32? {
        for line in String(decoding: contents, as: UTF8.self).split(separator: "\n") where line.hasPrefix("PID=") {
            return Int32(line.dropFirst(4))
        }
        return nil
    }

    /// Whether the process `ownPID` may remove a state file with these contents: only when the file
    /// names it. No file, a file naming no process, or one naming another is not this process's.
    public static func mayRemove(_ contents: Data?, ownPID: Int32) -> Bool {
        guard let contents, let pid = pid(in: contents) else { return false }
        return pid == ownPID
    }

    /// Every exit's tidy-up: removes the file at `url` only when it names `ownPID` (`mayRemove`), so a
    /// second instance refusing "already running" — or any exit after another process wrote the file —
    /// leaves the other process's file where `bin/ambient` and `Tools/stage` look for it. Returns whether
    /// it removed it.
    @discardableResult
    public static func clear(at url: URL, ownPID: Int32) -> Bool {
        guard mayRemove(try? Data(contentsOf: url), ownPID: ownPID) else { return false }
        return (try? FileManager.default.removeItem(at: url)) != nil
    }
}

/// VX-1001: a process that is refusing to start says so, beside the state file in Ambient's home
/// (`ambient.refusing`, one `PID=` line), for as long as it is still here. The icon door's
/// refusal shows one alert and waits for her OK, and all that time it is a process named `Ambient`
/// running from the installed bundle with no state file — exactly what `bin/ambient`'s name fallback
/// takes for a show still coming up, so `status` said `RUNNING scene=? pid=…` of an alert. The fallback
/// now skips the pid this file names. The process writes it as it begins to refuse (not for "already
/// running", which goes at once and must not unmark another instance's alert) and removes it as it goes,
/// only while the file names it (`StateFile.clear`); `bin/ambient` removes one whose pid is no live
/// Ambient, as it does a stale state file.
public enum RefusalMark {
    public static let fileName = "ambient.refusing"

    /// Where the mark lives for a given state file: the same folder.
    public static func url(besideState state: URL) -> URL {
        state.deletingLastPathComponent().appendingPathComponent(fileName)
    }

    /// The mark's text: the refusing process's pid, in the state file's own `PID=` form.
    public static func contents(pid: Int32) -> String { "PID=\(pid)\n" }
}
