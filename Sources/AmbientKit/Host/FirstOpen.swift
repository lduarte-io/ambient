import Foundation

// D3: the first time Ambient opens from its icon on a Mac it has never run on, one quiet line says how to
// leave (FirstOpenLine draws it), then never again. Whether this launch shows it is decided here, at launch,
// before the show writes anything (notes/vx-1152-plan.md, Unit E, R-E2).
//
// Every launch, by either door, writes Ambient's own files before the line could appear — the log's folder
// is made at the top of `main`, and a refusal, an early Esc and a command-road show all write the log — so
// "has it run" alone would let any of them spend the one showing. The OWED mark keeps it: a launch that
// finds none of Ambient's files writes the mark first, before anything else; an icon launch shows the line
// while the mark is there; the host removes it only once the line has fully faded in. The command road never
// shows the line and never removes the mark. A Mac that already holds Ambient's files and no mark never gets
// one, so never sees the line.

public enum FirstOpen {
    /// The owed mark's name, in Ambient's own folder whichever folder is the home.
    public static let markName = "first-open"

    public static func markURL(home: URL) -> URL {
        AmbientHome.ownFolder(home: home).appendingPathComponent(markName)
    }

    /// What the disk says at launch.
    public struct Disk: Equatable, Sendable {
        /// Any of Ambient's four files in `~/.variorum`, or Ambient's own folder,
        /// `~/Library/Application Support/Ambient`, existing at all.
        public var hasRun: Bool
        /// The owed mark is there.
        public var owed: Bool

        public init(hasRun: Bool, owed: Bool) {
            self.hasRun = hasRun
            self.owed = owed
        }
    }

    /// What a launch does about the line.
    public struct Decision: Equatable, Sendable {
        /// Write the owed mark, first.
        public var writeMark: Bool
        /// Show the line at this launch.
        public var showLine: Bool

        public init(writeMark: Bool, showLine: Bool) {
            self.writeMark = writeMark
            self.showLine = showLine
        }
    }

    /// The rule. A Mac Ambient has never run on owes the line: the mark is written whichever door opened
    /// it; only the icon shows the line, while it is owed.
    public static func decide(door: Door, disk: Disk) -> Decision {
        let fresh = !disk.hasRun && !disk.owed
        return Decision(writeMark: fresh, showLine: door == .icon && (fresh || disk.owed))
    }

    /// The disk under `home`, as it stands.
    public static func read(home: URL) -> Disk {
        let fm = FileManager.default
        let variorum = AmbientHome.variorumFolder(home: home)
        let ran = AmbientHome.fileNames.contains { fm.fileExists(atPath: variorum.appendingPathComponent($0).path) }
            || fm.fileExists(atPath: AmbientHome.ownFolder(home: home).path)
        return Disk(hasRun: ran, owed: fm.fileExists(atPath: markURL(home: home).path))
    }

    /// The launch's act: reads the disk, writes the mark when the rule says so — the first thing the launch
    /// writes — and says whether the line shows. The host calls it before anything else is written.
    @discardableResult
    public static func atLaunch(door: Door, home: URL) -> Bool {
        let decision = decide(door: door, disk: read(home: home))
        if decision.writeMark {
            let mark = markURL(home: home)
            try? FileManager.default.createDirectory(at: mark.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Data().write(to: mark)
        }
        return decision.showLine
    }

    /// The showing spent: the mark removed, once the line has fully faded in.
    public static func spend(home: URL) {
        try? FileManager.default.removeItem(at: markURL(home: home))
    }
}
