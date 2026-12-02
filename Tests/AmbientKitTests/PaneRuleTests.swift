import Foundation
import Testing
@testable import AmbientKit

private final class PaneSceneA: AmbientScene {
    static let name = "a"
    static let summary = "test scene a"
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {}
}

private final class PaneSceneB: AmbientScene {
    static let name = "b"
    static let summary = "test scene b"
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {}
}

@Suite struct PaneRuleTests {
    let catalog = SceneCatalog(types: [PaneSceneA.self, PaneSceneB.self])

    @Test func aSceneNoConfigNamesIsOnAndCanBeTurnedOff() {
        var c = AmbientConfig()
        #expect(c.isOn("a", in: catalog))
        #expect(c.canTurnOff("a", in: catalog))
        c.setOn("a", false, onWeight: 1, in: catalog)
        #expect(!c.isOn("a", in: catalog))
        #expect(c.playable(in: catalog).map(\.name) == ["b"])
    }

    @Test func theLastSceneLeftOnStaysOn() {
        var c = AmbientConfig()
        c.setOn("a", false, onWeight: 1, in: catalog)
        #expect(!c.canTurnOff("b", in: catalog))
        c.setOn("b", false, onWeight: 1, in: catalog) // refused
        #expect(c.isOn("b", in: catalog))
    }

    @Test func turningASceneBackOnGivesItsDefaultWeightAndKeepsItsMinutes() {
        var c = AmbientConfig()
        c.setMinutes("a", 25, in: catalog)
        c.setOn("a", false, onWeight: 3, in: catalog)
        #expect(c.entry("a", in: catalog) == SceneWeight(name: "a", weight: 0, minutes: 25))
        c.setOn("a", true, onWeight: 3, in: catalog)
        #expect(c.entry("a", in: catalog) == SceneWeight(name: "a", weight: 3, minutes: 25))
        c.setOn("a", true, onWeight: 0, in: catalog)
        #expect(c.entry("a", in: catalog)?.weight == 1)
    }

    @Test func aScenesOwnMinutesWinAndNilHandsItBackToTheDefault() {
        var c = AmbientConfig()
        c.rotateMinutes = 10
        c.setMinutes("b", 2, in: catalog)
        #expect(c.minutes(for: "b") == 2)
        #expect(c.minutes(for: "a") == 10)
        c.setMinutes("b", 0, in: catalog) // 0: it stays until asked to move on
        #expect(c.minutes(for: "b") == 0)
        c.setMinutes("b", nil, in: catalog)
        #expect(c.minutes(for: "b") == 10)
        c.setMinutes("b", -4, in: catalog)
        #expect(c.minutes(for: "b") == 10)
        c.setMinutes("b", 1e9, in: catalog)
        #expect(c.minutes(for: "b") == AmbientConfig.longestMinutes)
        c.setMinutes("nope", 5, in: catalog) // not a registered scene: nothing is written
        #expect(!c.scenes.contains { $0.name == "nope" })
    }

    @Test func whatThePaneSetsSurvivesASaveAndALayeredLoad() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-pane-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        var c = AmbientConfig()
        c.rotateMinutes = 7
        c.dissolveSeconds = 1.5
        c.setOn("a", false, onWeight: 1, in: catalog)
        c.setMinutes("b", 30, in: catalog)
        let file = dir.appendingPathComponent("config.json")
        try c.save(to: file)
        let (back, problems) = AmbientConfig.load(default: nil, user: file)
        #expect(problems.isEmpty)
        #expect(back == c)
    }
}

/// Frame rate and pixel size from the pane, applied while the show is up (R-997-9).
@Suite struct LiveSettingsTests {
    @Test func thePaneOffersWholeFrameRatesAndPixelSizesInItsRange() {
        var c = AmbientConfig()
        c.setFrameRate(15.4)
        #expect(c.fps == 15)
        c.setFrameRate(2)
        #expect(c.fps == 8)
        c.setFrameRate(99)
        #expect(c.fps == 30)
        c.setFrameRate(.nan)
        #expect(c.fps == 30)
        c.setPixelScale(4.6)
        #expect(c.pixelScale == 5)
        c.setPixelScale(1)
        #expect(c.pixelScale == 2)
        c.setPixelScale(10)
        #expect(c.pixelScale == 6)
        c.setPixelScale(.infinity)
        #expect(c.pixelScale == 6)
        // The defaults sit inside what the pane offers, so its controls can always show them.
        let committed = AmbientConfig.load(ConfigTests.committed).0
        for d in [AmbientConfig(), committed] {
            #expect(AmbientConfig.paneFrameRates.contains(d.fps))
            #expect(AmbientConfig.panePixelScales.contains(d.pixelScale))
        }
    }

    @Test func theSceneIsEnoughWholePixelsToCoverTheScreen() {
        func size(_ w: Double, _ h: Double, _ s: Double) -> String {
            ShowGeometry.text(ShowGeometry.sceneSize(screenWidth: w, screenHeight: h, pixelScale: s))
        }
        // The Pro's built-in screen, 1728 × 1117 points, and the Air's, 1470 × 956.
        #expect(size(1728, 1117, 3) == "576 × 373")
        #expect(size(1728, 1117, 2) == "864 × 559")
        #expect(size(1728, 1117, 4) == "432 × 280")
        #expect(size(1728, 1117, 6) == "288 × 187")
        #expect(size(1470, 956, 3) == "490 × 319")
        #expect(size(1728, 1117, 0) == size(1728, 1117, 1))
        #expect(size(1728, 1117, .nan) == size(1728, 1117, 1))
    }

    @Test func thePictureIsCentredOnWholePointsAndCoversTheScreen() {
        for (w, h) in [(1728.0, 1117.0), (1470, 956), (1512, 982)] {
            for s in stride(from: 2.0, through: 6, by: 1) {
                let f = ShowGeometry.pictureFrame(screenWidth: w, screenHeight: h, pixelScale: s)
                let size = ShowGeometry.sceneSize(screenWidth: w, screenHeight: h, pixelScale: s)
                #expect(f.width == Double(size.width) * s && f.height == Double(size.height) * s)
                #expect(f.minX <= 0 && f.minY <= 0 && f.maxX >= w && f.maxY >= h) // no edge of the desktop shows
                #expect(-f.minX < s && -f.minY < s)                                 // overhangs by under a pixel
                #expect(f.minX == f.minX.rounded() && f.minY == f.minY.rounded())
            }
        }
        #expect(ShowGeometry.pictureFrame(screenWidth: 1728, screenHeight: 1117, pixelScale: 3) == CGRect(x: 0, y: -1, width: 1728, height: 1119))
    }

    @Test func aNewPixelSizeRebuildsANewFrameRateRetimesAndTheRestDoNeither() {
        let old = AmbientConfig()
        var new = old
        new.setFrameRate(20)
        #expect(LiveChange.between(old, new) == LiveChange(retimeClock: true, rebuildPicture: false))
        new = old
        new.setPixelScale(4)
        #expect(LiveChange.between(old, new) == LiveChange(retimeClock: false, rebuildPicture: true))
        new = old
        new.rotateMinutes = 3
        new.dissolveSeconds = 1
        new.setOn("koi", false, onWeight: 1)
        new.setMinutes("koi", 2)
        #expect(LiveChange.between(old, new) == LiveChange(retimeClock: false, rebuildPicture: false))
    }

    @Test func aRebuiltDirectorKeepsTheSceneOnScreenAtTheNewSize() {
        let catalog = SceneCatalog(types: [PaneSceneA.self, PaneSceneB.self])
        let before = Director(size: PixelSize(width: 576, height: 373), config: AmbientConfig(), seed: 1, start: "b", catalog: catalog)
        before.step(dt: 0.1)
        let size = ShowGeometry.sceneSize(screenWidth: 1728, screenHeight: 1117, pixelScale: 4)
        let after = Director(size: size, config: AmbientConfig(), seed: 2, start: before.currentName, catalog: catalog)
        after.step(dt: 0)
        #expect(after.currentName == "b")
        #expect(after.size == size && after.frame32.count == 432 * 280)
    }
}

@Suite struct DoorTests {
    @Test func theIconHasNoArgumentsAndTheCommandSaysSo() {
        #expect(Door.from(arguments: ["/Applications/Ambient.app/Contents/MacOS/Ambient"]) == .icon)
        #expect(Door.from(arguments: ["Ambient", "-psn_0_12345"]) == .icon)
        #expect(Door.from(arguments: ["Ambient", "--command", "--scene", "koi"]) == .command)
    }

    @Test func aClaimedStageGetsOnePlainAlertNamingWhoHoldsIt() {
        let a = Door.alert(for: .foreign(who: "vx-510", reason: "the first-run walk"))
        #expect(a?.title == "The stage is in use")
        #expect(a?.text.hasPrefix("vx-510 holds the stage: the first-run walk") == true)
        #expect(Door.alert(for: .free)?.title == nil)
        #expect(Door.alert(for: .hold(who: "nov12"))?.title == nil)
        #expect(Door.alert(for: .pending)?.title != nil)
        #expect(Door.alert(for: .unreadable)?.title != nil)
    }
}

/// The live look's V1-3: the icon door's "The stage is in use" alert neither came to the front nor took
/// the keyboard, and waited for a click, so a walk or a capture could sit under it. Now it is shown only
/// on the icon door (the command road never pulls focus for it), Return, Enter or Esc dismisses it, and
/// it goes by itself after about twenty seconds, saying so. (New rules: nothing on the old code to be red.)
@Suite struct RefusalAlertTests {
    @Test func onlyTheIconDoorShowsItAndNeverForAlreadyRunning() {
        for code: Int32 in [1, 6, 7, 8, 9] {
            #expect(RefusalAlert.shows(door: .icon, code: code), "\(code)")
            #expect(!RefusalAlert.shows(door: .command, code: code), "\(code)") // a terminal reads it; no focus taken
        }
        #expect(!RefusalAlert.shows(door: .icon, code: 5))
        #expect(!RefusalAlert.shows(door: .command, code: 5))
    }

    @Test func itSaysWhyAndThatItWillGoByItself() {
        let walk = StageVerdict.foreign(who: "vx-510", reason: "the first-run walk")
        let stage = RefusalAlert.words(stage: walk, reason: "stage claim who=vx-510")
        let door = Door.alert(for: walk) ?? (title: "", text: "")
        #expect(stage.title == "The stage is in use")
        #expect(stage.text == door.text + "\n\nThis closes by itself in a moment.")
        #expect(stage.text.hasSuffix(RefusalAlert.closingLine))
        let plain = RefusalAlert.words(stage: nil, reason: "no screen")
        #expect(plain == (title: "Ambient can't start", text: "No screen.\n\nThis closes by itself in a moment."))
        // A stage that does not forbid it says the reason instead.
        #expect(RefusalAlert.words(stage: .free, reason: "the window did not come up").title == "Ambient can't start")
    }

    @Test func returnEnterOrEscDismissesIt() {
        for code in [RefusalAlert.returnKey, RefusalAlert.enterKey, KeyRule.escape] {
            #expect(RefusalAlert.dismisses(KeyPress(keyCode: code)), "\(code)")
            #expect(!RefusalAlert.dismisses(KeyPress(keyCode: code, isRepeat: true)), "a held key's repeat")
            #expect(!RefusalAlert.dismisses(KeyPress(keyCode: code, command: true)))
            #expect(!RefusalAlert.dismisses(KeyPress(keyCode: code, control: true)))
            #expect(!RefusalAlert.dismisses(KeyPress(keyCode: code, option: true)))
        }
        for code: UInt16 in [KeyRule.space, KeyRule.tab, 0, 1, KeyRule.upArrow] {
            #expect(!RefusalAlert.dismisses(KeyPress(keyCode: code)), "\(code)")
        }
    }

    /// About twenty seconds, then it goes by itself; a clock that makes no sense sends it at once.
    @Test func itGoesByItselfAfterAboutTwentySeconds() {
        #expect(RefusalAlert.closesAfterSeconds == 20)
        #expect(!RefusalAlert.isDue(openFor: 0))
        #expect(!RefusalAlert.isDue(openFor: 19.9))
        #expect(RefusalAlert.isDue(openFor: 20))
        #expect(RefusalAlert.isDue(openFor: 3600))
        #expect(!RefusalAlert.isDue(openFor: -1))
        #expect(RefusalAlert.isDue(openFor: .nan))
        #expect(RefusalAlert.isDue(openFor: .infinity))
        #expect(RefusalAlert.Closing.pressed.rawValue == "dismissed" && RefusalAlert.Closing.byItself.rawValue == "closed by itself")
    }
}
