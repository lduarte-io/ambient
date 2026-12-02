import Foundation
import Testing
@testable import AmbientKit

// The panel's road to a clip, headless (VX-1035, X2b): the arguments the Clips tab's choices make
// (ClipHelper.arguments), the helper run and read as the panel's ClipStore runs it (ClipHelperRun), and
// its lines folded into what the tab shows (ClipJob) — against the BUILT tool, into a temporary folder.

/// What a run said, gathered from the reading queues.
final class ClipRunHeard: @unchecked Sendable {
    private let lock = NSLock()
    private var events: [ClipLine.Event] = []
    private var end: (status: Int32, errors: String)?
    let done = DispatchSemaphore(value: 0)
    let firstFrames = DispatchSemaphore(value: 0)

    func hear(_ e: ClipLine.Event) {
        lock.withLock { events.append(e) }
        if case let .frame(done, _) = e, done >= 30 { firstFrames.signal() }
    }
    func ended(_ status: Int32, _ errors: String) {
        lock.withLock { end = (status, errors) }
        done.signal()
    }
    /// Waits (synchronously, on the caller's thread) for the end, at most `seconds`.
    func endsWithin(_ seconds: Double) -> Bool { done.wait(timeout: .now() + seconds) == .success }
    var all: [ClipLine.Event] { lock.withLock { events } }
    var ending: (status: Int32, errors: String)? { lock.withLock { end } }
}

@Suite(.serialized) struct ClipHelperRunTests {
    static let picture = PixelSize(width: 144, height: 94)

    /// What the tab would show after these lines and this end.
    static func folded(_ scene: String, _ plan: ClipPlan, _ heard: ClipRunHeard, stopped: Bool) -> ClipJob {
        var job = ClipJob.writing(scene: scene, done: 0, total: plan.frameCount, saved: nil)
        for e in heard.all { job = job.hearing(e) }
        guard let end = heard.ending else { return job }
        return job.ended(status: end.status, stopped: stopped, standardError: end.errors)
    }

    @Test func thePanelsRoadSavesAClip() async throws {
        let scratch = try ScratchFolder("ClipHelperRun")
        defer { scratch.done() }
        let plan = ClipPlan(sceneSize: Self.picture, target: .sourceTimes(2), fps: 30, seconds: 2, speed: 4)
        let args = ClipHelper.arguments(scene: "koi", plan: plan, folder: scratch.url, seed: 9,
                                        parent: ProcessInfo.processInfo.processIdentifier)
        let heard = ClipRunHeard()
        let run = try ClipHelperRun(helper: BuiltTool.render, arguments: args, heard: heard.hear, ended: heard.ended)
        #expect(run.pid > 0)
        #expect(heard.endsWithin(SoakLength.patience(60)))
        #expect(heard.ending?.status == 0, "\(heard.ending?.errors ?? "")")
        #expect(heard.all.first == .frame(done: 0, total: 60))
        #expect(heard.all.contains(.frame(done: 60, total: 60)))
        let job = Self.folded("koi", plan, heard, stopped: false)
        guard case let .saved(path) = job else { Issue.record("not saved: \(job)"); return }
        #expect(path.hasPrefix(scratch.url.path + "/koi-") && path.hasSuffix(".mp4"))
        let movie = try await MovieReadBack.read(URL(fileURLWithPath: path))
        #expect(movie.size == CGSize(width: 288, height: 188) && movie.frames == 60)
        #expect(scratch.contents().count == 1)
    }

    /// The tab's Cancel (and the show's end): TERM through the run, the tab says cancelled, nothing is left.
    @Test func thePanelsCancelLeavesNothing() throws {
        let scratch = try ScratchFolder("ClipHelperRun")
        defer { scratch.done() }
        let plan = ClipPlan(sceneSize: Self.picture, target: .sourceTimes(2), fps: 30, seconds: 600, speed: 1)
        let args = ClipHelper.arguments(scene: "koi", plan: plan, folder: scratch.url, seed: 9,
                                        parent: ProcessInfo.processInfo.processIdentifier)
        let heard = ClipRunHeard()
        let run = try ClipHelperRun(helper: BuiltTool.render, arguments: args, heard: heard.hear, ended: heard.ended)
        #expect(heard.firstFrames.wait(timeout: .now() + SoakLength.patience(30)) == .success)
        #expect(run.isRunning)
        run.stop()
        #expect(heard.done.wait(timeout: .now() + SoakLength.patience(30)) == .success)
        #expect(heard.ending?.status == ClipLine.cancelledStatus)
        #expect(Self.folded("koi", plan, heard, stopped: true) == .cancelled)
        #expect(scratch.contents().isEmpty)
        #expect(!run.isRunning)
    }

    /// A helper that refuses (an unknown scene) ends the run with its own words, which the tab shows.
    @Test func aRefusingHelperIsAFailureInItsOwnWords() throws {
        let scratch = try ScratchFolder("ClipHelperRun")
        defer { scratch.done() }
        let plan = ClipPlan(sceneSize: Self.picture, seconds: 1)
        let heard = ClipRunHeard()
        _ = try ClipHelperRun(helper: BuiltTool.render,
                              arguments: ClipHelper.arguments(scene: "moon", plan: plan, folder: scratch.url, seed: 1, parent: nil),
                              heard: heard.hear, ended: heard.ended)
        #expect(heard.done.wait(timeout: .now() + SoakLength.patience(30)) == .success)
        #expect(Self.folded("moon", plan, heard, stopped: false) == .failed(reason: "there is no scene named moon (see --list)"))
        #expect(scratch.contents().isEmpty)
    }

    /// A helper that is not there: the run cannot start, and says so by throwing (the tab says it in a line).
    @Test func aMissingHelperCannotStart() {
        let heard = ClipRunHeard()
        #expect(throws: (any Error).self) {
            _ = try ClipHelperRun(helper: URL(fileURLWithPath: "/nonexistent/AmbientRender"), arguments: [],
                                  heard: heard.hear, ended: heard.ended)
        }
        #expect(heard.done.wait(timeout: .now() + 0.3) == .timedOut)
    }
}
