import AmbientKit
import Foundation

// `AmbientRender --render-movie` (VX-1035, X2b; R-1035-6): a clip of one scene to an H.264 .mp4 with crisp
// pixels — what the panel's Clips tab and `bin/ambient clip` run as their helper, in a process of their
// own (ClipHelper.swift says why). A real Director (`stay`, that scene) at the clip's speed, the scenes'
// clock (`AmbientEnvironment.shared`, this process's own) at the same speed, each movie frame one step of
// the show's own rule (`advance` in main.swift), through Clip/'s ClipRenderer.
//
// What it says: `FRAME n/N` on stdout once a second of film (and the first and the last), then `SAVED
// path` (ClipLine, pinned). A refusal is one line on stderr and exit 2; a movie that could not be written,
// one line and exit 1. TERM, INT or HUP — or the show that started it gone (`--parent`) — stops it at the
// next frame: the partial file is removed, one line on stderr, exit 3 (ClipLine.cancelledStatus).

@MainActor
enum MovieRun {
    /// The clip's plan from the options, the picture at `size` and the config's speed (hers, or --speed).
    /// Refuses a missing or unknown scene before anything is written.
    static func plan(_ o: Options, size: PixelSize, speed: Double) -> ClipPlan {
        guard let name = o.scene else { fail("--render-movie needs --scene NAME (see --list)") }
        guard SceneRegistry.type(named: name) != nil else { fail("there is no scene named \(name) (see --list)") }
        return ClipPlan(sceneSize: size, target: o.target ?? ClipSize.standard.target, fps: o.movieFPS ?? 30,
                        seconds: o.secondsGiven ? o.seconds : 15, speed: speed)
    }

    /// Writes the movie and exits: 0 saved, 1 failed, 3 cancelled.
    static func render(_ plan: ClipPlan, _ o: Options, director: Director, advance: (Double) -> Void) -> Never {
        // A reader that has gone (the show ended) must not kill this process before it tidies up: a write
        // to a closed pipe then simply fails.
        signal(SIGPIPE, SIG_IGN)
        let stop = StopFlag()
        let sources = stop.listen(to: [SIGTERM, SIGINT, SIGHUP])
        withExtendedLifetime(sources) { () -> Never in
            let scene = director.currentName
            let place: (url: URL, overwrite: Bool)
            do { place = try destination(o.movieOut, scene: scene) } catch { finish(error) }
            for note in plan.adjustments { warn("note: \(note)") }
            let parent = o.parent
            do {
                let saved = try ClipRenderer.render(plan: plan, to: place.url, overwrite: place.overwrite, frames: { _ in
                    advance(plan.realSecondsPerFrame)
                    return UnsafeBufferPointer(director.frame32)
                }, progress: { p in
                    if ClipLine.reports(framesDone: p.framesDone, total: p.framesTotal, fps: plan.fps) {
                        say(ClipLine.frame(p.framesDone, of: p.framesTotal))
                    }
                    if stop.isRaised { return .cancel }
                    if let parent, getppid() != parent { return .cancel }
                    return .keepGoing
                })
                say(ClipLine.saved(saved.path))
                exit(0)
            } catch {
                finish(error)
            }
        }
    }

    /// Where the movie goes: OUT itself, replacing a file there (the caller named it); or a free name in
    /// the folder OUT names (a path ending in "/" or a folder that exists), or in ~/Movies/Ambient with no
    /// OUT (`ClipName`, never overwriting; the folder is made).
    static func destination(_ out: URL?, scene: String) throws -> (url: URL, overwrite: Bool) {
        guard let out else { return (try ClipName.url(scene: scene, date: Date()), false) }
        var isDir: ObjCBool = false
        // A trailing "/" survives only as `hasDirectoryPath` (`path` drops it).
        if out.hasDirectoryPath || (FileManager.default.fileExists(atPath: out.path, isDirectory: &isDir) && isDir.boolValue) {
            return (try ClipName.url(scene: scene, date: Date(), in: URL(fileURLWithPath: out.path, isDirectory: true)), false)
        }
        return (out, true)
    }

    /// A line on stdout, sent at once (the panel reads it live).
    static func say(_ line: String) {
        print(line)
        fflush(stdout)
    }

    static func warn(_ line: String) {
        fputs("AmbientRender: \(line)\n", stderr)
    }

    /// The end of a clip that was not saved: its one line, and its status.
    static func finish(_ error: any Error) -> Never {
        warn((error as? ClipError)?.message ?? error.localizedDescription)
        exit(error as? ClipError == .cancelled ? ClipLine.cancelledStatus : 1)
    }
}

/// Raised by TERM, INT or HUP (from a signal source's own queue), read at each frame.
final class StopFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var raised = false
    var isRaised: Bool { lock.withLock { raised } }
    func raise() { lock.withLock { raised = true } }

    /// These signals raise the flag instead of ending the process. Nonisolated on purpose: a handler
    /// formed in a main-actor context would be the main actor's, and Swift's executor check traps when
    /// it runs on the signal queue (seen: TERM ended the first build with SIGTRAP, leaving the partial).
    nonisolated func listen(to signals: [Int32]) -> [DispatchSourceSignal] {
        signals.map { sig in
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .global(qos: .userInitiated))
            source.setEventHandler { [self] in raise() }
            source.resume()
            return source
        }
    }
}
