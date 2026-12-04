import Foundation

// Ambient's home: the one folder its own four files live in — the log (`ambient.log`), the state file
// (`ambient.state`), and beside the state file the command road's requests (`ambient.ask`, AskFile) and a
// refusal's mark (`ambient.refusing`, RefusalMark). A Mac that has `~/.variorum` — the stage-claim
// convention's folder — keeps them there, exactly where they always were; a Mac without it keeps them in
// Ambient's own folder, `~/Library/Application Support/Ambient/`, beside the config (D4,
// notes/vx-1152-plan.md, Unit B). The default stage lock is not one of Ambient's files and never moves: it
// is `~/.variorum/stage.d` on every Mac (StageClaim). The show decides its home once, at launch, by this
// rule; `bin/ambient` keeps the same rule in bash, and since the folder can appear while a show is up, it
// reads both homes before it concludes that none is.

public enum AmbientHome {
    /// The four files' names: the log, the state file, the command road's requests and a refusal's mark.
    public static let logName = "ambient.log"
    public static let stateName = "ambient.state"
    public static var fileNames: [String] { [logName, stateName, AskFile.fileName, RefusalMark.fileName] }

    /// `~/.variorum`: the stage-claim convention's folder, and the home on a Mac that has it.
    public static func variorumFolder(home: URL) -> URL {
        home.appendingPathComponent(".variorum", isDirectory: true)
    }

    /// Ambient's own folder, beside its config: the home on a Mac without `~/.variorum`.
    public static func ownFolder(home: URL) -> URL {
        home.appendingPathComponent("Library/Application Support/Ambient", isDirectory: true)
    }

    /// The rule: `.variorum` under `home` when that is a directory there, else Ambient's own folder.
    public static func folder(home: URL, variorumIsDirectory: Bool) -> URL {
        variorumIsDirectory ? variorumFolder(home: home) : ownFolder(home: home)
    }

    /// Whether `.variorum` under `home` is a directory — a link to one counts, as bash's `[ -d ]` says; a
    /// file, a link to a file and a link to nothing do not.
    public static func variorumIsDirectory(home: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: variorumFolder(home: home).path, isDirectory: &isDirectory)
            && isDirectory.boolValue
    }

    /// The rule as the disk under `home` answers it now.
    public static func folder(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        folder(home: home, variorumIsDirectory: variorumIsDirectory(home: home))
    }
}
