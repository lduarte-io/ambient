import Foundation

// The command road's requests to a running show (notes/vx-1035-plan.md §4.2): `bin/ambient prev`,
// `scene NAME` and `queue NAME` each write ONE line to `ambient.ask` beside the state file
// (`~/.variorum/ambient.ask`, under whatever HOME the state file uses), atomically (a temporary file
// moved into place). The show polls for it where it polls the stage claim, four times a second, takes it
// (moves it aside, reads it, removes it — so a request written while it reads is the next poll's, never
// lost) and does what it says; a request it cannot read, or a scene no one has, is logged and dropped.
// A request left from before the show came up is removed unread: it was not meant for this show.
// (`bin/ambient next` stays SIGUSR1.) The parsing is this pure rule.

public enum Ask: Equatable, Sendable {
    /// `prev`: the scene before (`Director.previous()`).
    case previous
    /// `scene NAME`: that scene now (`Director.go(to:)`).
    case go(String)
    /// `queue NAME`: that scene next (`Director.enqueue`).
    case queue(String)
}

public enum AskFile {
    public static let fileName = "ambient.ask"
    /// Anything longer than this is no request.
    public static let maxBytes = 512

    public enum Problem: Error, Equatable, Sendable {
        case empty
        case tooLong
        case unknown(String)
        case missingName(String)
        case badName(String)

        /// The log's words for it.
        public var words: String {
            switch self {
            case .empty: "an empty request"
            case .tooLong: "a request too long to be one"
            case .unknown(let line): "an unknown request \"\(line)\""
            case .missingName(let verb): "\"\(verb)\" without a scene's name"
            case .badName(let line): "a scene's name that is not one, \"\(line)\""
            }
        }
    }

    /// Where the requests come in for a given state file: the same folder.
    public static func url(besideState state: URL) -> URL {
        state.deletingLastPathComponent().appendingPathComponent(fileName)
    }

    /// The one line a request is, as the script writes it (and a test can).
    public static func line(_ ask: Ask) -> String {
        switch ask {
        case .previous: "prev\n"
        case .go(let name): "scene \(name)\n"
        case .queue(let name): "queue \(name)\n"
        }
    }

    /// A request's bytes: the first line, trimmed; `prev`, `scene NAME`, `queue NAME`. A name is one word
    /// (no spaces); whether a scene has it is the show's to say.
    public static func parse(_ data: Data) -> Result<Ask, Problem> {
        guard data.count <= maxBytes else { return .failure(.tooLong) }
        let text = String(decoding: data, as: UTF8.self)
        let first = text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
        let line = first.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return .failure(.empty) }
        let parts = line.split(separator: " ", maxSplits: 1).map { String($0).trimmingCharacters(in: .whitespaces) }
        let verb = parts[0]
        let name = parts.count > 1 ? parts[1] : ""
        switch verb {
        case "prev":
            return name.isEmpty ? .success(.previous) : .failure(.unknown(line))
        case "scene", "queue":
            guard !name.isEmpty else { return .failure(.missingName(verb)) }
            guard !name.contains(where: { $0.isWhitespace }) else { return .failure(.badName(line)) }
            return .success(verb == "scene" ? .go(name) : .queue(name))
        default:
            return .failure(.unknown(line))
        }
    }

    /// Takes the request at `url`, if there is one: moves it aside (one atomic rename, so a request the
    /// script writes meanwhile lands as a new file for the next poll), reads it, removes it. nil when
    /// there is none.
    public static func take(at url: URL) -> Data? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return nil }
        let aside = url.deletingLastPathComponent().appendingPathComponent(".\(fileName).taken-\(ProcessInfo.processInfo.processIdentifier)")
        guard rename(url.path, aside.path) == 0 else { return nil }
        defer { try? fm.removeItem(at: aside) }
        guard let handle = try? FileHandle(forReadingFrom: aside) else { return Data() }
        defer { try? handle.close() }
        return (try? handle.read(upToCount: maxBytes + 1)) ?? Data()
    }

    /// The log's line for a move the command road asked for that the show did not make (ladder round 1,
    /// n7) — nil when there is nothing to say. `bin/ambient` has already printed "asked" (`prev`) or
    /// "dissolving" (`next`, the signal), so the log says what became of it: the Director ignores `prev`
    /// and `next` while a dissolve is under way (as it ignores Space then), and `prev`, shuffled, with
    /// nothing shown before to go back to. `incoming` is the scene that was dissolving in when the move
    /// was asked, if one was. A key's ignored press needs no line (she is looking at the picture), and
    /// `scene` and `queue` always act (mid-dissolve a `scene` replaces the scene dissolving in).
    public static func ignoredLine(_ word: String, door: String, dissolvingTo incoming: String?) -> String? {
        guard commandRoadDoors.contains(door) else { return nil }
        let pad = word.padding(toLength: max(8, word.count + 1), withPad: " ", startingAt: 0)
        let why = incoming.map { "a dissolve to \($0) was under way" } ?? "there was nothing to go back to"
        return "\(pad)\(door): ignored, \(why)"
    }

    /// The doors whose moves are asked from outside the picture: this file's requests, and the signal
    /// `bin/ambient next` sends.
    public static let commandRoadDoors: Set<String> = ["ask", "signal"]

    /// Removes a request left from before the show came up; whether there was one.
    @discardableResult
    public static func discard(at url: URL) -> Bool {
        (try? FileManager.default.removeItem(at: url)) != nil
    }
}
