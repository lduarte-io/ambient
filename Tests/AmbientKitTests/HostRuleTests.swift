import Foundation
import Testing
@testable import AmbientKit

@Suite struct PointerRuleTests {
    let size = PixelSize(width: 576, height: 373)

    @Test func viewPointsBecomeScenePixelsWithYDown() throws {
        // The picture's bottom-left corner sits at (10, 20) in the view; 3 points a pixel.
        let bottomLeft = try #require(PointerMap.scenePoint(viewX: 10, viewY: 20.5, layerOriginX: 10, layerOriginY: 20, pixelScale: 3, size: size))
        #expect(bottomLeft.x == 0)
        #expect(abs(bottomLeft.y - (373 - 0.5 / 3)) < 1e-9)
        let topLeft = try #require(PointerMap.scenePoint(viewX: 10, viewY: 20 + 373 * 3, layerOriginX: 10, layerOriginY: 20, pixelScale: 3, size: size))
        #expect(topLeft.y == 0)
        let middle = try #require(PointerMap.scenePoint(viewX: 10 + 300, viewY: 20 + 3 * 100, layerOriginX: 10, layerOriginY: 20, pixelScale: 3, size: size))
        #expect(middle.x == 100)
        #expect(middle.y == 273)
    }

    @Test func outsideThePictureIsNoPoint() {
        #expect(PointerMap.scenePoint(viewX: 9, viewY: 100, layerOriginX: 10, layerOriginY: 20, pixelScale: 3, size: size) == nil)
        #expect(PointerMap.scenePoint(viewX: 10 + 576 * 3, viewY: 100, layerOriginX: 10, layerOriginY: 20, pixelScale: 3, size: size) == nil)
        #expect(PointerMap.scenePoint(viewX: 100, viewY: 19, layerOriginX: 10, layerOriginY: 20, pixelScale: 3, size: size) == nil)
        #expect(PointerMap.scenePoint(viewX: .nan, viewY: 19, layerOriginX: 10, layerOriginY: 20, pixelScale: 3, size: size) == nil)
        #expect(PointerMap.scenePoint(viewX: 100, viewY: 100, layerOriginX: 10, layerOriginY: 20, pixelScale: 0, size: size) == nil)
    }
}

/// Losing the keyboard: only another app in front, a beat later, ends the show — never its own pane.
@Suite struct FocusRuleTests {
    @Test func anotherAppInFrontEndsTheShow() {
        #expect(FocusRule.lostFocusEndsShow(stillActive: false, frontPID: 400, ownPID: 123))
        #expect(FocusRule.lostFocusEndsShow(stillActive: false, frontPID: nil, ownPID: 123))
    }

    @Test func itsOwnWindowsAndAFlickerNeverDo() {
        // The settings pane (or a flicker) leaves Ambient in front or active again.
        #expect(!FocusRule.lostFocusEndsShow(stillActive: true, frontPID: 400, ownPID: 123))
        #expect(!FocusRule.lostFocusEndsShow(stillActive: false, frontPID: 123, ownPID: 123))
        #expect(!FocusRule.lostFocusEndsShow(stillActive: true, frontPID: 123, ownPID: 123))
    }

    @Test func theBeatIsShort() {
        #expect(FocusRule.settleSeconds > 0 && FocusRule.settleSeconds <= 0.5)
    }

    /// Ladder round 1, F2: a show taken down by a stage claim leaves focus with the walk's or the test's
    /// app that has just come forward; only an exit she asked for hands it back.
    @Test func onlyAnExitSheAskedForHandsFocusBack() {
        #expect(FocusRule.handsFocusBack(after: .asked, stage: .free))
        #expect(!FocusRule.handsFocusBack(after: .stageClaim, stage: .free))
        #expect(!FocusRule.handsFocusBack(after: .lostFocus, stage: .free))
    }

    /// F2b (plan §11.2): Variorum's stage hook ends the show with TERM when a walk claims the stage — the
    /// same signal as `off`. So the stage is read at the exit itself: while a claim that is not the
    /// coordinator's hold stands (or one is being written, or cannot be read), no exit pulls focus back;
    /// a plain `off` (or Esc) with the stage free, held or allowed still hands it back.
    @Test func anyExitWhileAClaimStandsLeavesFocusWhereItIs() {
        let walk = StageVerdict.foreign(who: "vx-510", reason: "the first-run walk")
        for standing in [walk, .pending, .unreadable] {
            #expect(!FocusRule.handsFocusBack(after: .asked, stage: standing), "\(standing.summary)")
            #expect(!FocusRule.handsFocusBack(after: .stageClaim, stage: standing))
            #expect(!FocusRule.handsFocusBack(after: .lostFocus, stage: standing))
        }
        for clear in [StageVerdict.free, .hold(who: "nov12"), .allowed(who: "vx-997")] {
            #expect(FocusRule.handsFocusBack(after: .asked, stage: clear), "\(clear.summary)")
            #expect(!FocusRule.handsFocusBack(after: .lostFocus, stage: clear))
        }
    }
}

/// Ladder round 1, n8: LaunchServices lists the clip helper inside the bundle under the app's own bundle
/// id (the orchestrator measured it: one entry, "Ambient", a UI element, executable
/// `…/Contents/MacOS/AmbientRender`), so counting every listed process made a click on the icon do nothing
/// while `bin/ambient clip` wrote a clip. Only another process whose executable is the app's own is
/// another show.
@Suite struct InstanceRuleTests {
    let me: Int32 = 500
    func listed(_ entries: (Int32, String?)...) -> [InstanceRule.Listed] { entries.map { InstanceRule.Listed(pid: $0.0, executable: $0.1) } }
    func another(_ list: [InstanceRule.Listed]) -> Bool { InstanceRule.anotherShowIsRunning(list, ownPID: me, appExecutable: "Ambient") }

    @Test func theClipHelperAloneIsNoShow() {
        #expect(!another(listed((700, ClipHelper.name))))
        #expect(!another(listed((me, "Ambient"), (700, "AmbientRender"))))
    }

    @Test func anotherAmbientIsAShow() {
        #expect(another(listed((600, "Ambient"))))
        #expect(another(listed((me, "Ambient"), (700, "AmbientRender"), (600, "Ambient"))))
        // One whose executable could not be read counts, as every listed process did before.
        #expect(another(listed((600, nil))))
    }

    @Test func thisProcessAloneIsNoOtherShow() {
        #expect(!another([]))
        #expect(!another(listed((me, "Ambient"))))
        #expect(!another(listed((me, nil))))
    }
}

/// The state file belongs to the process its PID= line names (ladder round 1, F3): a second instance
/// refusing "already running" must not take the running show's file away from `bin/ambient` and
/// Variorum's `Tools/stage` hook.
@Suite struct StateFileTests {
    func folder() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-state-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test func theFileNamesItsProcess() {
        let text = StateFile.contents(pid: 4242, scene: "koi", since: Date(timeIntervalSince1970: 0), window: 7)
        let lines = text.split(separator: "\n")
        #expect(lines.count == 4 && lines[0] == "PID=4242" && lines[1] == "SCENE=koi" && lines[3] == "WINDOW=7")
        #expect(lines[2].hasPrefix("SINCE=1970-01-01") || lines[2].hasPrefix("SINCE=1969-12-31"))
        #expect(StateFile.pid(in: Data(text.utf8)) == 4242)
    }

    /// VX-1035: a fifth line, SPEED, only while the scenes run at a speed other than 1× — at 1× the file
    /// is byte for byte what it always was, so nothing that reads it changes.
    @Test func aSpeedLineOnlyAwayFromOne() {
        let since = Date(timeIntervalSince1970: 0)
        let plain = StateFile.contents(pid: 7, scene: "valley", since: since, window: 3)
        #expect(StateFile.contents(pid: 7, scene: "valley", since: since, window: 3, speed: 1) == plain)
        #expect(!plain.contains("SPEED"))
        let fast = StateFile.contents(pid: 7, scene: "valley", since: since, window: 3, speed: 8)
        #expect(fast == plain + "SPEED=8\n")
        #expect(StateFile.contents(pid: 7, scene: "valley", since: since, window: 3, speed: 0.5) == plain + "SPEED=0.5\n")
        #expect(StateFile.contents(pid: 7, scene: "valley", since: since, window: 3, speed: .nan) == plain)
        #expect(StateFile.pid(in: Data(fast.utf8)) == 7)
    }

    @Test func onlyTheProcessItNamesMayRemoveIt() {
        let mine = Data(StateFile.contents(pid: 4242, scene: "koi", since: Date(), window: 7).utf8)
        #expect(StateFile.mayRemove(mine, ownPID: 4242))
        #expect(!StateFile.mayRemove(mine, ownPID: 4243))
        #expect(!StateFile.mayRemove(mine, ownPID: 424))     // a prefix of the pid is another process
        #expect(!StateFile.mayRemove(Data("PID=42\n".utf8), ownPID: 4242))
        #expect(!StateFile.mayRemove(nil, ownPID: 4242))     // no file
        #expect(!StateFile.mayRemove(Data("SCENE=koi\n".utf8), ownPID: 4242)) // no PID line
        #expect(!StateFile.mayRemove(Data("PID=\n".utf8), ownPID: 0))
        #expect(!StateFile.mayRemove(Data("PID=abc\n".utf8), ownPID: 0))
        #expect(StateFile.mayRemove(Data("SCENE=koi\nPID=77\n".utf8), ownPID: 77)) // wherever the line is
    }

    @Test func aSecondInstanceLeavesTheRunningShowsFileAlone() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let state = dir.appendingPathComponent("ambient.state")
        try Data(StateFile.contents(pid: 111, scene: "city", since: Date(), window: 9).utf8).write(to: state)
        // Process 222 refusing "already running": the file stays, naming 111.
        #expect(!StateFile.clear(at: state, ownPID: 222))
        #expect(StateFile.pid(in: try Data(contentsOf: state)) == 111)
        // Process 111 going away: the file goes with it.
        #expect(StateFile.clear(at: state, ownPID: 111))
        #expect(!FileManager.default.fileExists(atPath: state.path))
        // Nothing there: nothing to do.
        #expect(!StateFile.clear(at: state, ownPID: 111))
    }

    /// VX-1001: the refusal mark lives beside the state file, in its PID= form, and only the process it
    /// names takes it away.
    @Test func theRefusalMarkIsItsProcesssAlone() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let state = dir.appendingPathComponent("ambient.state")
        let mark = RefusalMark.url(besideState: state)
        #expect(mark.lastPathComponent == "ambient.refusing")
        #expect(mark.deletingLastPathComponent().standardizedFileURL.path == dir.standardizedFileURL.path)
        #expect(RefusalMark.contents(pid: 321) == "PID=321\n")
        try Data(RefusalMark.contents(pid: 321).utf8).write(to: mark)
        #expect(StateFile.pid(in: try Data(contentsOf: mark)) == 321)
        #expect(!StateFile.clear(at: mark, ownPID: 322))
        #expect(StateFile.clear(at: mark, ownPID: 321))
        #expect(!FileManager.default.fileExists(atPath: mark.path))
    }
}

/// R-1035-6, "Reopen where I left off": the scene on screen at a clean end is remembered beside her
/// config, and the next launch opens on it — unless `--scene` names one, or the remembered scene is no
/// longer registered or is turned off.
@Suite struct LastSceneTests {
    @Test func theFileLivesBesideHerConfig() {
        let config = URL(fileURLWithPath: "/tmp/probe/Ambient/config.json")
        #expect(LastScene.url(besideUserConfig: config).path == "/tmp/probe/Ambient/last.json")
        #expect(LastScene.url(besideUserConfig: AmbientConfig.userConfigURL).path.hasSuffix("Library/Application Support/Ambient/last.json"))
    }

    @Test func whatItWritesItReadsBack() {
        let data = LastScene.contents(scene: "koi-ripple")
        #expect(String(decoding: data, as: UTF8.self) == "{\"scene\":\"koi-ripple\"}\n")
        #expect(LastScene.scene(in: data) == "koi-ripple")
        #expect(LastScene.scene(in: nil) == nil)
        #expect(LastScene.scene(in: Data("not json".utf8)) == nil)
        #expect(LastScene.scene(in: Data("{\"scene\":\"\"}".utf8)) == nil)
        #expect(LastScene.scene(in: Data("{\"other\":1}".utf8)) == nil)
        #expect(LastScene.scene(in: Data("{\"scene\":\"c\",\"extra\":true}".utf8)) == "c")
    }

    @Test func theRememberedSceneOpensTheShow() {
        let config = lettersConfig()
        #expect(LastScene.opening(asked: nil, remembered: "c", config: config, in: letters) == "c")
    }

    @Test func sceneNamedOnTheCommandLineWins() {
        let config = lettersConfig(off: ["d"])
        #expect(LastScene.opening(asked: "e", remembered: "c", config: config, in: letters) == "e")
        // One she asks for by name plays even when it is off; a name no scene has is no ask.
        #expect(LastScene.opening(asked: "d", remembered: "c", config: config, in: letters) == "d")
        #expect(LastScene.opening(asked: "zz", remembered: "c", config: config, in: letters) == "c")
    }

    @Test func aSceneTurnedOffOrGoneIsNotReopened() {
        let config = lettersConfig(off: ["c"])
        #expect(LastScene.opening(asked: nil, remembered: "c", config: config, in: letters) == nil)
        #expect(LastScene.opening(asked: nil, remembered: "ants", config: config, in: letters) == nil)
        #expect(LastScene.opening(asked: nil, remembered: nil, config: config, in: letters) == nil)
    }

    /// The whole road: remembered on disk, read back at the next launch, and the Director opens on it
    /// with the order's cursor there — so Space goes on from where she was.
    @Test func theNextLaunchOpensOnItAndTheOrderGoesOnFromThere() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-last-\(UUID().uuidString)/Ambient")
        defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
        let file = LastScene.url(besideUserConfig: dir.appendingPathComponent("config.json"))
        try LastScene.remember("c", at: file)            // the folder is made
        try LastScene.remember("d", at: file)            // and the file replaced
        let config = lettersConfig()
        let start = LastScene.opening(asked: nil, remembered: LastScene.read(at: file), config: config, in: letters)
        #expect(start == "d")
        let d = Director(size: small, config: config, seed: 9, start: start, catalog: letters)
        #expect(d.currentName == "d")
        #expect(d.cursor == "d")
        d.next()
        land(d)
        #expect(d.currentName == "e")
        // With nothing remembered, the show opens as it always did: the first scene of the order.
        let fresh = Director(size: small, config: config, seed: 9,
                             start: LastScene.opening(asked: nil, remembered: nil, config: config, in: letters), catalog: letters)
        #expect(fresh.currentName == "a")
    }
}

/// The command road's requests (`bin/ambient prev | scene NAME | queue NAME`): one line in `ambient.ask`
/// beside the state file, taken by the show and gone.
@Suite struct AskFileTests {
    func parse(_ text: String) -> Result<Ask, AskFile.Problem> { AskFile.parse(Data(text.utf8)) }

    @Test func theThreeRequests() {
        #expect(parse("prev\n") == .success(.previous))
        #expect(parse("scene city\n") == .success(.go("city")))
        #expect(parse("queue koi-ripple\n") == .success(.queue("koi-ripple")))
        // As the script writes them, and with the slack a hand might leave.
        for ask in [Ask.previous, .go("valley"), .queue("rain")] { #expect(parse(AskFile.line(ask)) == .success(ask)) }
        #expect(parse("  scene   city  \r\n") == .success(.go("city")))
        #expect(parse("prev") == .success(.previous))
        #expect(parse("queue a\nscene b\n") == .success(.queue("a")))  // the first line only
    }

    @Test func anythingElseIsNoRequest() {
        #expect(parse("") == .failure(.empty))
        #expect(parse("\n\n") == .failure(.empty))
        #expect(parse("next\n") == .failure(.unknown("next")))
        #expect(parse("Scene city\n") == .failure(.unknown("Scene city")))
        #expect(parse("prev now\n") == .failure(.unknown("prev now")))
        #expect(parse("scene\n") == .failure(.missingName("scene")))
        #expect(parse("queue   \n") == .failure(.missingName("queue")))
        #expect(parse("scene snow pines\n") == .failure(.badName("scene snow pines")))
        #expect(parse(String(repeating: "x", count: AskFile.maxBytes + 1)) == .failure(.tooLong))
        #expect(AskFile.parse(Data([0xFF, 0xFE, 0x0A])) != .success(.previous))
    }

    @Test func itLivesBesideTheStateFile() {
        let state = URL(fileURLWithPath: "/tmp/home/.variorum/ambient.state")
        #expect(AskFile.url(besideState: state).path == "/tmp/home/.variorum/ambient.ask")
    }

    /// Taken once: read, and gone — a second poll finds nothing.
    @Test func aRequestIsTakenOnceAndGone() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-ask-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let ask = dir.appendingPathComponent(AskFile.fileName)
        #expect(AskFile.take(at: ask) == nil)
        try Data(AskFile.line(.go("city")).utf8).write(to: ask)
        let taken = try #require(AskFile.take(at: ask))
        #expect(AskFile.parse(taken) == .success(.go("city")))
        #expect(!FileManager.default.fileExists(atPath: ask.path))
        #expect(AskFile.take(at: ask) == nil)
        // Nothing is left aside in the folder.
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).isEmpty)
        // One left from before the show is discarded unread.
        try Data("prev\n".utf8).write(to: ask)
        #expect(AskFile.discard(at: ask))
        #expect(!AskFile.discard(at: ask))
    }

    /// Ladder round 1, n7: a move the command road asked for and the show took, but the Director ignored,
    /// is logged as ignored — `bin/ambient prev` has already printed "asked", `next` "dissolving". Mid-
    /// dissolve the Director ignores both (as it ignores Space then), and `prev`, shuffled, with nothing
    /// shown before; a key's ignored press is not logged.
    @Test func aMoveTheShowIgnoresIsLoggedAsIgnored() {
        #expect(AskFile.ignoredLine("PREV", door: "ask", dissolvingTo: "rain") == "PREV    ask: ignored, a dissolve to rain was under way")
        #expect(AskFile.ignoredLine("NEXT", door: "signal", dissolvingTo: "city") == "NEXT    signal: ignored, a dissolve to city was under way")
        #expect(AskFile.ignoredLine("PREV", door: "ask", dissolvingTo: nil) == "PREV    ask: ignored, there was nothing to go back to")
        #expect(AskFile.ignoredLine("PREV", door: "key", dissolvingTo: "rain") == nil)
        #expect(AskFile.ignoredLine("RESTART", door: "key", dissolvingTo: "rain") == nil)
        // The two ways the line names are the Director's own: a prev mid-dissolve, and a prev under
        // shuffle with nothing shown before, change nothing.
        let d = Director(size: small, config: lettersConfig(), seed: 1, catalog: letters)
        d.next()
        let incoming = d.incomingName
        d.previous()
        #expect(incoming == "b" && d.incomingName == incoming)
        let shuffled = Director(size: small, config: lettersConfig(shuffle: true), seed: 1, start: "a", catalog: letters)
        shuffled.previous()
        #expect(!shuffled.isDissolving && shuffled.shownBefore == nil)
    }
}

