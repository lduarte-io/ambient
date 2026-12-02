import AmbientKit
import AppKit

// The clip being saved (VX-1035, X2b; R-1035-6), held by the Host for the session — so the panel can be
// closed while a clip is written and shows it again when it opens — with the Clips tab's choices, which
// are remembered for the session only and never saved to her config (PROVISIONAL).
//
// A clip is written by the helper beside the app's own executable (`AmbientRender --render-movie`,
// ClipHelper.swift), in a process of its own: the scenes read one process-wide clock, so a render here
// would race the show or drag its day along. The helper runs at utility priority, below the show's frames;
// its FRAME and SAVED lines are read off its stdout (ClipLine), and it is ended with TERM to cancel — it
// removes its partial file itself. One clip at a time. The show ending ends it too (`showEnded`), and should
// the show go without a word the helper stops by itself (`--parent`).

@MainActor
final class ClipStore: ObservableObject {
    /// The Clips tab's choices: the session's, never saved.
    @Published var choices = ClipChoices()
    /// Nothing yet, one being written, or how the last one went.
    @Published private(set) var job = ClipJob.idle
    /// The helper, or nil where this build has none beside the app (the tab then says clips are unavailable).
    let helper: URL?
    private let journal: Journal
    private var run: ClipHelperRun?
    /// The panel or the show's end asked the helper to stop.
    private var stopped = false

    init(journal: Journal) {
        self.journal = journal
        helper = Bundle.main.executableURL.map(ClipHelper.url(besideExecutable:))
            .flatMap { FileManager.default.isExecutableFile(atPath: $0.path) ? $0 : nil }
    }

    /// Starts writing a clip of `scene` by `plan` (the show's picture at the choices). Nothing if one is
    /// being written or there is no helper.
    func start(scene: String, plan: ClipPlan) {
        guard let helper, !job.isWriting else { return }
        let arguments = ClipHelper.arguments(scene: scene, plan: plan, folder: ClipName.defaultFolder,
                                             seed: UInt64.random(in: 1...UInt64.max), parent: getpid())
        let started: ClipHelperRun
        do {
            // At utility priority, below the show's own frames: a clip never stutters it.
            started = try ClipHelperRun(helper: helper, arguments: arguments,
                                        heard: { [weak self] event in
                                            DispatchQueue.main.async { MainActor.assumeIsolated { self?.hear(event) } }
                                        },
                                        ended: { [weak self] status, errors in
                                            DispatchQueue.main.async { MainActor.assumeIsolated { self?.settle(status: status, errors: errors) } }
                                        })
        } catch {
            job = .failed(reason: "the clip helper would not start (\(error.localizedDescription)).")
            journal.line("CLIP    failed: the helper would not start (\(error.localizedDescription))")
            return
        }
        run = started
        stopped = false
        job = .writing(scene: scene, done: 0, total: plan.frameCount, saved: nil)
        journal.line("CLIP    started \(scene): \(ClipChoices.filmText(plan.seconds)) at \(SpeedSteps.number(plan.speed))x, "
                     + "\(plan.movieSize.width)x\(plan.movieSize.height), \(plan.fps) fps (helper pid \(started.pid))")
    }

    /// The tab's Cancel: TERM, and the helper is asked to stop — a clip caught at its very last instant,
    /// already finishing, may still be saved. The end is logged when the helper has gone.
    func cancel() {
        guard job.isWriting, let run else { return }
        stopped = true
        run.stop()
    }

    /// The show is ending (Esc, a claim, any exit): the helper is asked to stop, and it leaves nothing —
    /// unless the stop lands while it is finishing the movie, which is then saved. Logged now, as asked
    /// (the show will be gone before the helper says how it ended; ladder round 1, n2).
    func showEnded() {
        guard job.isWriting, let run, run.isRunning else { return }
        stopped = true
        run.stop()
        journal.line("CLIP    asked to stop (the show ended)")
    }

    /// Shows the saved movie in Finder. Finder comes forward, so the show ends by the standing focus rule
    /// (FocusRule) — the button says so.
    func reveal() {
        guard case let .saved(path) = job else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    private func hear(_ event: ClipLine.Event) {
        job = job.hearing(event)
    }

    private func settle(status: Int32, errors: String) {
        guard job.isWriting else { return }
        run = nil
        job = job.ended(status: status, stopped: stopped, standardError: errors)
        switch job {
        case let .saved(path): journal.line("CLIP    saved \(path)")
        case .cancelled: journal.line("CLIP    cancelled")
        case let .failed(reason): journal.line("CLIP    failed: \(reason)")
        case .idle, .writing: break
        }
    }
}
