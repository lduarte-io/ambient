import Foundation
import Testing
@testable import AmbientKit

// Saving a clip (VX-1035, X2b): the sizes and choices of the Clips tab, the helper's arguments and lines,
// the Director a clip runs, and what the panel says when the helper is done. All pure.

/// A scene that only counts the simulated time it is given, and its widest slice.
private final class TimeProbe: AmbientScene {
    static let name = "time-probe"
    static let summary = "counts its time"
    var total = 0.0, widest = 0.0
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) { total += dt; widest = max(widest, dt) }
}

@Suite struct ClipChoiceTests {
    static let pro = PixelSize(width: 576, height: 373)
    static let air = PixelSize(width: 490, height: 319)

    // MARK: The sizes (the ruling: the default is the largest whole multiple up to ×4)

    @Test func theSizesOnThePro() {
        #expect(ClipSize.standard == .large)
        #expect(ClipSize.small.movieSize(sceneSize: Self.pro) == PixelSize(width: 1152, height: 746))
        #expect(ClipSize.medium.movieSize(sceneSize: Self.pro) == PixelSize(width: 1728, height: 1120))
        #expect(ClipSize.large.movieSize(sceneSize: Self.pro) == PixelSize(width: 2304, height: 1492))
        #expect(ClipSize.uhd.movieSize(sceneSize: Self.pro) == PixelSize(width: 2880, height: 1866))
    }

    @Test func theSizesOnTheAir() {
        #expect(ClipSize.small.movieSize(sceneSize: Self.air) == PixelSize(width: 980, height: 638))
        #expect(ClipSize.medium.movieSize(sceneSize: Self.air) == PixelSize(width: 1470, height: 958))
        #expect(ClipSize.large.movieSize(sceneSize: Self.air) == PixelSize(width: 1960, height: 1276))
        #expect(ClipSize.uhd.movieSize(sceneSize: Self.air) == PixelSize(width: 2940, height: 1914))
    }

    /// The picture is the show's at its pixel size: at 2 points a pixel the Pro's 864 × 559 still takes ×4
    /// (4K's box then allows only ×3); at 6, 288 × 187. Every size the panel can offer is one H.264 takes,
    /// whole, even, and at least the picture.
    @Test func everySizeAtEveryPixelSizeIsWholeAndTaken() {
        let at2 = ShowGeometry.sceneSize(screenWidth: 1728, screenHeight: 1117, pixelScale: 2)
        #expect(ClipSize.large.movieSize(sceneSize: at2) == PixelSize(width: 3456, height: 2236))
        #expect(ClipSize.uhd.movieSize(sceneSize: at2) == PixelSize(width: 2592, height: 1678))
        for screen in [(1728.0, 1117.0), (1470.0, 956.0)] {
            for scale in stride(from: AmbientConfig.panePixelScales.lowerBound, through: AmbientConfig.panePixelScales.upperBound, by: 1) {
                let scene = ShowGeometry.sceneSize(screenWidth: screen.0, screenHeight: screen.1, pixelScale: scale)
                for size in ClipSize.allCases {
                    let plan = ClipPlan(sceneSize: scene, target: size.target)
                    #expect(ClipPlan.fits(width: plan.movieSize.width, height: plan.movieSize.height))
                    #expect(plan.movieSize.width % 2 == 0 && plan.movieSize.height % 2 == 0)
                    #expect(plan.pictureSize == PixelSize(width: scene.width * plan.multiple, height: scene.height * plan.multiple))
                    if size == .large { #expect(plan.multiple == 4, "\(scene) at \(scale)") }
                }
            }
        }
    }

    @Test func theWordsAndTheTargets() {
        #expect(ClipSize.allCases.map(\.title) == ["Small", "Medium", "Large", "4K"])
        #expect(ClipSize.allCases.map(\.word) == ["small", "medium", "large", "4k"])
        #expect(ClipSize(word: "4K") == .uhd && ClipSize(word: "large") == .large && ClipSize(word: "huge") == nil)
        #expect(ClipTarget.parse("1080") == .hd1080 && ClipTarget.parse("2160") == .uhd2160)
        #expect(ClipTarget.parse("x2") == .sourceTimes(2) && ClipTarget.parse("X5") == .sourceTimes(5))
        // The size words (bin/ambient clip --size passes its word through) are the panel's sizes exactly.
        for size in ClipSize.allCases { #expect(ClipTarget.parse(size.word) == size.target) }
        #expect(ClipTarget.parse("4K") == .uhd2160 && ClipTarget.parse("Large") == .sourceTimes(4))
        for bad in ["720", "x0", "x7", "x", "times4", "", "4"] { #expect(ClipTarget.parse(bad) == nil, "\(bad)") }
        #expect(ClipTarget.argument(for: ClipPlan(sceneSize: Self.pro, target: .uhd2160)) == "2160")
        #expect(ClipTarget.argument(for: ClipPlan(sceneSize: Self.pro, target: .hd1080)) == "1080")
        #expect(ClipTarget.argument(for: ClipPlan(sceneSize: Self.pro, target: .sourceTimes(4))) == "x4")
        // A multiple the writer clamped is argued as the multiple it used.
        #expect(ClipTarget.argument(for: ClipPlan(sceneSize: Self.pro, target: .sourceTimes(20))) == "x6")
    }

    // MARK: The choices

    @Test func theChoicesFollowTheShowUntilShePicks() {
        var c = ClipChoices()
        #expect(c.scene == nil && c.speed == nil && c.seconds == 15 && c.size == .large && c.fps == 30)
        #expect(c.sceneName(onScreen: "valley") == "valley")
        #expect(c.speed(show: 8) == 8)
        c.scene = "rome"
        #expect(c.sceneName(onScreen: "valley") == "rome")
        c.setSpeed(16, show: 8)
        #expect(c.speed == 16 && c.speed(show: 1) == 16)
        c.setSpeed(8, show: 8)                    // the show's own speed again: follow the show
        #expect(c.speed == nil)
        c.setSeconds(0); #expect(c.seconds == 1)
        c.setSeconds(7200); #expect(c.seconds == 3600)
        c.setSeconds(.nan); #expect(c.seconds == 3600)
        c.setSeconds(42.5); #expect(c.seconds == 42.5)
        #expect(ClipChoices.lengths == [15, 30, 60, 120] && ClipChoices.frameRates == [30, 60])
    }

    @Test func thePlanIsTheShowsPictureAtTheChoices() {
        var c = ClipChoices()
        c.seconds = 60
        c.fps = 60
        let p = c.plan(sceneSize: Self.pro, showSpeed: 16)
        #expect(p.sceneSize == Self.pro && p.movieSize == PixelSize(width: 2304, height: 1492))
        #expect(p.seconds == 60 && p.fps == 60 && p.speed == 16 && p.frameCount == 3600)
        c.size = .small
        #expect(c.plan(sceneSize: Self.pro, showSpeed: 1).movieSize == PixelSize(width: 1152, height: 746))
    }

    @Test func theLineSayingWhatWillBeMade() {
        func line(_ seconds: Double, _ speed: Double, _ title: String) -> String {
            ClipChoices.summary(plan: ClipPlan(sceneSize: Self.pro, seconds: seconds, speed: speed), title: title)
        }
        #expect(line(60, 16, "Valley") == "60 s of film showing 16 minutes of Valley")
        #expect(line(15, 1, "Koi") == "15 s of film showing 15 seconds of Koi")
        #expect(line(15, 0.5, "Rain") == "15 s of film showing 7.5 seconds of Rain")
        #expect(line(120, 32, "City") == "2 min of film showing 64 minutes of City")
        #expect(line(30, 32, "Big Sur") == "30 s of film showing 16 minutes of Big Sur")
        #expect(line(3600, 32, "Bonsai") == "60 min of film showing 32 hours of Bonsai")
        #expect(line(1, 1, "Life") == "1 s of film showing 1 second of Life")
        #expect(ClipChoices.filmText(90) == "90 s" && ClipChoices.filmText(150) == "2.5 min")
        #expect(ClipChoices.simulatedText(89) == "89 seconds" && ClipChoices.simulatedText(90) == "1.5 minutes")
        #expect(ClipChoices.simulatedText(5400) == "1.5 hours")
    }

    // MARK: The helper

    @Test func theHelperIsBesideTheAppsExecutable() {
        let exe = URL(fileURLWithPath: "/Applications/Ambient.app/Contents/MacOS/Ambient")
        #expect(ClipHelper.url(besideExecutable: exe).path == "/Applications/Ambient.app/Contents/MacOS/AmbientRender")
        #expect(ClipHelper.name != "Ambient")
    }

    @Test func theHelpersArgumentsFromThePanelsChoices() {
        var c = ClipChoices()
        c.seconds = 60
        let plan = c.plan(sceneSize: Self.pro, showSpeed: 16)
        let folder = URL(fileURLWithPath: "/Users/her/Movies/Ambient", isDirectory: true)
        #expect(ClipHelper.arguments(scene: "valley", plan: plan, folder: folder, seed: 42, parent: 501) == [
            "--render-movie", "/Users/her/Movies/Ambient/", "--scene", "valley", "--seconds", "60", "--speed", "16",
            "--movie-fps", "30", "--target", "x4", "--size", "576x373", "--seed", "42", "--parent", "501",
        ])
        c.size = .uhd; c.fps = 60; c.seconds = 12.5
        let other = ClipHelper.arguments(scene: "big-sur", plan: c.plan(sceneSize: Self.air, showSpeed: 0.5),
                                         folder: URL(fileURLWithPath: "/tmp/clips/"), seed: 7, parent: nil)
        #expect(other == ["--render-movie", "/tmp/clips/", "--scene", "big-sur", "--seconds", "12.5", "--speed", "0.5",
                          "--movie-fps", "60", "--target", "2160", "--size", "490x319", "--seed", "7"])
    }

    @Test func theHelpersLines() {
        #expect(ClipLine.frame(30, of: 450) == "FRAME 30/450")
        #expect(ClipLine.saved("/Users/her/Movies/Ambient/valley-2026-11-22-093005.mp4") == "SAVED /Users/her/Movies/Ambient/valley-2026-11-22-093005.mp4")
        #expect(ClipLine.parse("FRAME 30/450") == .frame(done: 30, total: 450))
        #expect(ClipLine.parse("SAVED /a b/c.mp4") == .saved(path: "/a b/c.mp4"))
        for junk in ["FRAME", "FRAME 3", "FRAME a/b", "FRAME 5/4", "FRAME 1/0", "FRAME -1/4", "SAVED ", "saved /x", "AmbientRender: no"] {
            #expect(ClipLine.parse(junk) == nil, "\(junk)")
        }
        // One a second of film, the first and the last.
        #expect((0...60).filter { ClipLine.reports(framesDone: $0, total: 60, fps: 30) } == [0, 30, 60])
        #expect((0...45).filter { ClipLine.reports(framesDone: $0, total: 45, fps: 30) } == [0, 30, 45])
        #expect(ClipLine.reason(standardError: "AmbientRender: note: x\nAmbientRender: There is no scene named moon.\n") == "There is no scene named moon.")
        #expect(ClipLine.reason(standardError: "  \n") == nil)
    }

    /// One movie frame of a clip is one ordinary step of the show's rule at the clip's speed: the scene
    /// advances `speed / fps` simulated seconds in slices of at most 1/15 s, and nothing moves it on.
    @Test func aClipsDirectorRunsTheShowsOwnSimulation() throws {
        for (speed, fps) in [(8.0, 30), (32.0, 60), (1.0, 30), (0.5, 60)] {
            let plan = ClipPlan(sceneSize: PixelSize(width: 16, height: 10), fps: fps, seconds: 2, speed: speed)
            var base = AmbientConfig()
            base.rotateMinutes = 0.001 // would move on after 0.06 s, were it not a clip
            let config = ClipHelper.config(base, for: plan)
            #expect(config.speed == speed && config.fps == Double(fps))
            let director = Director(size: plan.sceneSize, config: config, seed: 1, start: TimeProbe.name, stay: true,
                                    catalog: SceneCatalog(types: [TimeProbe.self, KoiPond.self]))
            for _ in 0..<plan.frameCount { director.step(dt: plan.realSecondsPerFrame) }
            let probe = try #require(director.currentScene as? TimeProbe)
            #expect(abs(probe.total - plan.simulatedSeconds) < 1e-9, "\(speed)x at \(fps)")
            #expect(abs(director.simulatedSeconds(forRealSeconds: plan.realSecondsPerFrame) - plan.simulatedSecondsPerFrame) < 1e-12)
            #expect(probe.widest <= 1.0 / 15 + 1e-12)
            #expect(director.currentName == TimeProbe.name && !director.isDissolving)
        }
    }

    // MARK: What the panel says

    @Test func thePanelsJobFromStartToEnd() {
        let start = ClipJob.writing(scene: "valley", done: 0, total: 450, saved: nil)
        #expect(start.isWriting && start.fraction == 0 && start.tabTitle == "Clips 0%")
        let mid = start.hearing(.frame(done: 180, total: 450))
        #expect(mid == .writing(scene: "valley", done: 180, total: 450, saved: nil) && mid.tabTitle == "Clips 40%")
        #expect(mid.hearing(.frame(done: 30, total: 450)) == mid)  // never backwards
        let said = mid.hearing(.saved(path: "/m/valley.mp4"))
        #expect(said == .writing(scene: "valley", done: 450, total: 450, saved: "/m/valley.mp4"))
        #expect(said.ended(status: 0, stopped: false, standardError: "") == .saved(path: "/m/valley.mp4"))
        // Saved as the cancel came: it is saved.
        #expect(said.ended(status: 0, stopped: true, standardError: "") == .saved(path: "/m/valley.mp4"))
        #expect(mid.ended(status: ClipLine.cancelledStatus, stopped: true, standardError: "AmbientRender: The movie was cancelled; nothing was saved.") == .cancelled)
        #expect(mid.ended(status: 15, stopped: true, standardError: "") == .cancelled)
        #expect(mid.ended(status: 1, stopped: false, standardError: "AmbientRender: The movie could not be written: the disk is full.\n")
                == .failed(reason: "The movie could not be written: the disk is full."))
        #expect(mid.ended(status: 9, stopped: false, standardError: "") == .failed(reason: "the helper stopped (status 9)."))
        #expect(mid.ended(status: 0, stopped: false, standardError: "") == .failed(reason: "the helper finished without saying where the movie is."))
        #expect(ClipJob.idle.tabTitle == "Clips" && ClipJob.saved(path: "/x").tabTitle == "Clips" && !ClipJob.cancelled.isWriting)
        #expect(ClipJob.idle.hearing(.frame(done: 1, total: 2)) == .idle)
        #expect(ClipJob.idle.ended(status: 0, stopped: false, standardError: "") == .idle)
    }
}
