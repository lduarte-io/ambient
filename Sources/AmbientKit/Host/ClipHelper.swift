import Foundation

// The clip helper (VX-1035, X2b; R-1035-6). A clip is written by `AmbientRender --render-movie`, run as a
// separate process — inside the bundle beside the app's own executable (`Contents/MacOS/AmbientRender`),
// or straight from `bin/ambient clip` — never inside the show. Why: the scenes read one process-wide clock
// (`AmbientEnvironment.shared`), so a render in the show's process would race the live show or drag its
// day along; a process of its own has its own clock, cannot stutter the show, and is cancelled by ending
// it (TERM: it removes its partial file). These are the rules both sides share, pinned in ClipHelperTests:
// where the helper is, the arguments the panel's choices make, the lines the helper prints, the Director a
// clip runs, and what the panel says when the helper is done.

public enum ClipHelper {
    /// The helper's executable name: never "Ambient", so nothing that looks for the show ever sees it.
    public static let name = "AmbientRender"

    /// Where the app looks for it: beside its own executable (in the bundle, `Contents/MacOS/`; under a
    /// bare `swift run`, the build's own folder).
    public static func url(besideExecutable executable: URL) -> URL {
        executable.deletingLastPathComponent().appendingPathComponent(name)
    }

    /// The helper's arguments for one clip: the scene, `plan`'s length, speed, frame rate and target, the
    /// show's own picture size, a seed, and the folder the movie goes in (the helper picks a free name in
    /// it, `ClipName`, never overwriting). `parent`: the show's pid — the helper stops, and leaves nothing,
    /// once that process is no longer its parent (the show ended without a word, even by a crash).
    public static func arguments(scene: String, plan: ClipPlan, folder: URL, seed: UInt64, parent: Int32?) -> [String] {
        var args = ["--render-movie", folder.path.hasSuffix("/") ? folder.path : folder.path + "/",
                    "--scene", scene,
                    "--seconds", number(plan.seconds),
                    "--speed", number(plan.speed),
                    "--movie-fps", String(plan.fps),
                    "--target", ClipTarget.argument(for: plan),
                    "--size", "\(plan.sceneSize.width)x\(plan.sceneSize.height)",
                    "--seed", String(seed)]
        if let parent { args += ["--parent", String(parent)] }
        return args
    }

    /// "60", "0.5", "16".
    static func number(_ x: Double) -> String { String(format: "%g", x) }

    /// The config a clip's own Director runs on: `base` at the clip's speed, with the frame rate at the
    /// movie's, so that one movie frame is one ordinary step of the show's own rule — the scenes advance by
    /// `plan.simulatedSecondsPerFrame` in the Director's slices of at most 1/15 s (the same simulation the
    /// show runs, only more of it a frame), and the step's cap (`speed × 2 / fps`) never bites.
    public static func config(_ base: AmbientConfig, for plan: ClipPlan) -> AmbientConfig {
        var c = base
        c.speed = plan.speed
        c.fps = Double(plan.fps)
        return c
    }
}

/// What the helper prints on its standard output, one line each — a stable, parseable form: `FRAME n/N`
/// once a second of film (and for the first and the last frame), then `SAVED path` once the movie is in
/// place. Refusals and failures go to its standard error, one plain line each, with a non-zero exit:
/// 2 for a usage refusal, 1 for a movie that could not be written, `cancelledStatus` for a cancel.
public enum ClipLine {
    public enum Event: Equatable, Sendable {
        case frame(done: Int, total: Int)
        case saved(path: String)
    }

    /// The exit status of a cancelled clip (TERM, INT, HUP, or the show gone): nothing was saved.
    public static let cancelledStatus: Int32 = 3

    public static func frame(_ done: Int, of total: Int) -> String { "FRAME \(done)/\(total)" }
    public static func saved(_ path: String) -> String { "SAVED \(path)" }

    public static func parse(_ line: String) -> Event? {
        if line.hasPrefix("SAVED "), line.count > 6 { return .saved(path: String(line.dropFirst(6))) }
        guard line.hasPrefix("FRAME ") else { return nil }
        let parts = line.dropFirst(6).split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, let done = Int(parts[0]), let total = Int(parts[1]),
              done >= 0, total > 0, done <= total else { return nil }
        return .frame(done: done, total: total)
    }

    /// Whether frame `done` (of `total`, at `fps`) gets its line: the first, one a second of film, the last.
    public static func reports(framesDone done: Int, total: Int, fps: Int) -> Bool {
        done == 0 || done == total || (fps > 0 && done % fps == 0)
    }

    /// Why a helper failed, from what it said on its standard error: its last line, without the tool's
    /// "AmbientRender: " prefix. Nil when it said nothing.
    public static func reason(standardError text: String) -> String? {
        let last = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
            .last { !$0.isEmpty }
        guard let last else { return nil }
        let prefix = "\(ClipHelper.name): "
        return last.hasPrefix(prefix) ? String(last.dropFirst(prefix.count)) : last
    }
}

/// The clip as the panel knows it: nothing yet, one being written, or how the last one went.
public enum ClipJob: Equatable, Sendable {
    case idle
    /// Being written: the scene, the frames so far, and the saved path once the helper has said it.
    case writing(scene: String, done: Int, total: Int, saved: String?)
    case saved(path: String)
    case cancelled
    case failed(reason: String)

    public var isWriting: Bool { if case .writing = self { true } else { false } }

    /// How far it is, 0…1, while writing.
    public var fraction: Double? {
        guard case let .writing(_, done, total, _) = self, total > 0 else { return nil }
        return min(1, Double(done) / Double(total))
    }

    /// A line from the helper, heard while writing.
    public func hearing(_ event: ClipLine.Event) -> ClipJob {
        guard case let .writing(scene, done, total, saved) = self else { return self }
        switch event {
        case let .frame(d, t): return .writing(scene: scene, done: max(done, d), total: t, saved: saved)
        case let .saved(path): return .writing(scene: scene, done: total, total: total, saved: path)
        }
    }

    /// The helper has gone: with `status`, after the panel asked it to stop or not (`stopped`), having said
    /// `standardError`. A movie it said it saved, with a clean exit, is saved, whatever else happened (a
    /// cancel that came as the last frame was written); otherwise a stop, or the helper's own cancel
    /// status, is a cancel; anything else is a failure, in the helper's own words.
    public func ended(status: Int32, stopped: Bool, standardError: String) -> ClipJob {
        guard case let .writing(_, _, _, saved) = self else { return self }
        if status == 0, let saved { return .saved(path: saved) }
        if stopped || status == ClipLine.cancelledStatus { return .cancelled }
        if status == 0 { return .failed(reason: "the helper finished without saying where the movie is.") }
        return .failed(reason: ClipLine.reason(standardError: standardError) ?? "the helper stopped (status \(status)).")
    }

    /// The panel's tab: "Clips", or "Clips 40%" while one is being written — so it shows from any tab.
    public var tabTitle: String {
        guard let f = fraction else { return "Clips" }
        return "Clips \(Int((f * 100).rounded(.down)))%"
    }
}
