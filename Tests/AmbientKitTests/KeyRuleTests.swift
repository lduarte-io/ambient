import Testing
@testable import AmbientKit

/// R-997-2: "only esc", with the second edition's keys (notes/vx-1035-plan.md §4.2): Space and → the
/// next scene, ← the one before, ↑ ↓ the speed, `1` back to 1×, Tab and G the Scenes tab, ⌘, and S the
/// Settings tab, R the scene afresh; everything else is swallowed.
@Suite struct KeyRuleTests {
    func key(_ code: UInt16, _ chars: String = "", command: Bool = false, control: Bool = false,
             option: Bool = false, isRepeat: Bool = false) -> KeyPress {
        KeyPress(keyCode: code, characters: chars, command: command, control: control, option: option, isRepeat: isRepeat)
    }

    /// Every modifier set the sweeps try: bare, each one alone, and all three.
    static let modifierSets = [(false, false, false), (true, false, false), (false, true, false), (false, false, true), (true, true, true)]
    /// Characters a key code may carry on some layout: the ones the rule reads and a few it must not.
    static let characterSets = ["", "q", "w", "\r", "\u{7F}", "s", "S", "g", "G", "r", "R", "1", ",", " ", "\t", "x", "&"]

    @Test func onlyEscEndsTheShow() {
        #expect(KeyRule.show(key(KeyRule.escape, "\u{1B}"), settingsOpen: false) == .endShow)
        // Every other key code there is, bare and with each modifier, fresh and held: none of them ends it.
        for code in UInt16(0)...127 where code != KeyRule.escape {
            for (cmd, ctl, opt) in Self.modifierSets {
                for chars in Self.characterSets {
                    for held in [false, true] {
                        for open in [false, true] {
                            let action = KeyRule.show(key(code, chars, command: cmd, control: ctl, option: opt, isRepeat: held), settingsOpen: open)
                            #expect(action != .endShow, "key \(code) '\(chars)' must not end the show")
                        }
                    }
                }
            }
        }
    }

    /// The whole table, swept: every key code, every modifier set, every character, fresh — what each
    /// press does is exactly the plan's table, and nothing else acts.
    @Test func everyKeyDoesExactlyWhatTheTableSays() {
        for code in UInt16(0)...127 {
            for (cmd, ctl, opt) in Self.modifierSets {
                for chars in Self.characterSets {
                    let bare = !cmd && !ctl && !opt
                    let expected: KeyAction
                    if code == KeyRule.escape {
                        expected = .endShow
                    } else if cmd, !ctl, !opt, chars == "," {
                        expected = .openSettings
                    } else if !bare {
                        expected = .swallow
                    } else if code == KeyRule.space || code == KeyRule.rightArrow {
                        expected = .nextScene
                    } else if code == KeyRule.leftArrow {
                        expected = .previousScene
                    } else if code == KeyRule.upArrow {
                        expected = .faster
                    } else if code == KeyRule.downArrow {
                        expected = .slower
                    } else if code == KeyRule.tab {
                        expected = .openScenes
                    } else {
                        switch chars {
                        case "s", "S": expected = .openSettings
                        case "g", "G": expected = .openScenes
                        case "r", "R": expected = .restartScene
                        case "1": expected = .normalSpeed
                        default: expected = .swallow
                        }
                    }
                    let got = KeyRule.show(key(code, chars, command: cmd, control: ctl, option: opt), settingsOpen: false)
                    #expect(got == expected, "key \(code) '\(chars)' cmd=\(cmd) ctl=\(ctl) opt=\(opt)")
                }
            }
        }
    }

    @Test func spaceAndTheRightArrowAreTheNextSceneAndOnlyWhenBare() {
        for code in [KeyRule.space, KeyRule.rightArrow] {
            #expect(KeyRule.show(key(code, " "), settingsOpen: false) == .nextScene)
            #expect(KeyRule.show(key(code, " "), settingsOpen: true) == .nextScene)
            #expect(KeyRule.show(key(code, " ", command: true), settingsOpen: false) == .swallow)
            #expect(KeyRule.show(key(code, " ", control: true), settingsOpen: false) == .swallow)
            #expect(KeyRule.show(key(code, " ", option: true), settingsOpen: false) == .swallow)
        }
        #expect(KeyRule.show(key(KeyRule.leftArrow), settingsOpen: false) == .previousScene)
        #expect(KeyRule.show(key(KeyRule.leftArrow, command: true), settingsOpen: false) == .swallow)
    }

    @Test func theSpeedKeys() {
        #expect(KeyRule.show(key(KeyRule.upArrow), settingsOpen: false) == .faster)
        #expect(KeyRule.show(key(KeyRule.downArrow), settingsOpen: false) == .slower)
        #expect(KeyRule.show(key(18, "1"), settingsOpen: false) == .normalSpeed)
        #expect(KeyRule.show(key(83, "1"), settingsOpen: false) == .normalSpeed)   // the keypad's 1
        #expect(KeyRule.show(key(18, "&"), settingsOpen: false) == .swallow)        // AZERTY's unshifted 1 key
        #expect(KeyRule.show(key(KeyRule.upArrow, option: true), settingsOpen: false) == .swallow)
        #expect(KeyRule.show(key(18, "1", command: true), settingsOpen: false) == .swallow)
    }

    @Test func theDoorsToThePanel() {
        #expect(KeyRule.show(key(1, "s"), settingsOpen: false) == .openSettings)
        #expect(KeyRule.show(key(1, "S"), settingsOpen: false) == .openSettings)
        #expect(KeyRule.show(key(43, ",", command: true), settingsOpen: false) == .openSettings)
        #expect(KeyRule.show(key(KeyRule.tab, "\t"), settingsOpen: false) == .openScenes)
        #expect(KeyRule.show(key(5, "g"), settingsOpen: false) == .openScenes)
        #expect(KeyRule.show(key(5, "G"), settingsOpen: false) == .openScenes)
        // A bare comma, ⌘S, ⌘Tab (the system's, never ours) and ⌘G are just keys.
        #expect(KeyRule.show(key(43, ","), settingsOpen: false) == .swallow)
        #expect(KeyRule.show(key(1, "s", command: true), settingsOpen: false) == .swallow)
        #expect(KeyRule.show(key(KeyRule.tab, "\t", command: true), settingsOpen: false) == .swallow)
        #expect(KeyRule.show(key(5, "g", command: true), settingsOpen: false) == .swallow)
        // With the panel up and the picture holding the keyboard, they bring the panel to that tab.
        #expect(KeyRule.show(key(KeyRule.tab, "\t"), settingsOpen: true) == .openScenes)
        #expect(KeyRule.show(key(1, "s"), settingsOpen: true) == .openSettings)
    }

    @Test func rBeginsTheSceneAfresh() {
        #expect(KeyRule.show(key(15, "r"), settingsOpen: false) == .restartScene)
        #expect(KeyRule.show(key(15, "R"), settingsOpen: false) == .restartScene)
        #expect(KeyRule.show(key(15, "r", command: true), settingsOpen: false) == .swallow)
        #expect(KeyRule.show(key(15, "r", isRepeat: true), settingsOpen: false) == .swallow)
    }

    @Test func theQuitAndCloseChordsAreSwallowed() {
        #expect(KeyRule.show(key(12, "q", command: true), settingsOpen: false) == .swallow)
        #expect(KeyRule.show(key(13, "w", command: true), settingsOpen: false) == .swallow)
        #expect(KeyRule.show(key(36, "\r"), settingsOpen: false) == .swallow)
    }

    /// P-997-2: Esc closes the panel and the show goes on; a second Esc closes the show.
    @Test func theFirstEscClosesThePaneTheSecondEndsTheShow() {
        #expect(KeyRule.show(key(KeyRule.escape), settingsOpen: true) == .closeSettings)
        #expect(KeyRule.pane(key(KeyRule.escape)) == .closeSettings)
        #expect(KeyRule.show(key(KeyRule.escape), settingsOpen: false) == .endShow)
    }

    /// A held key never acts twice — only ↑ and ↓ repeat, bare, so holding one climbs the steps.
    @Test func aHeldKeyNeverActsTwiceButTheSpeedKeysRepeat() {
        for code in UInt16(0)...127 {
            for (cmd, ctl, opt) in Self.modifierSets {
                for chars in Self.characterSets {
                    let got = KeyRule.show(key(code, chars, command: cmd, control: ctl, option: opt, isRepeat: true), settingsOpen: false)
                    let bare = !cmd && !ctl && !opt
                    let expected: KeyAction = bare && code == KeyRule.upArrow ? .faster
                        : bare && code == KeyRule.downArrow ? .slower : .swallow
                    #expect(got == expected, "held key \(code) '\(chars)'")
                }
            }
        }
        #expect(KeyRule.pane(key(KeyRule.escape, isRepeat: true)) == .swallow)
    }

    @Test func thePaneKeepsItsOwnTyping() {
        for chars in ["s", "g", "r", "1", " ", "\t"] {
            #expect(KeyRule.pane(key(1, chars)) == .passToPane)
        }
        #expect(KeyRule.pane(key(KeyRule.space, " ")) == .passToPane)
        #expect(KeyRule.pane(key(KeyRule.tab, "\t")) == .passToPane)
        #expect(KeyRule.pane(key(KeyRule.upArrow)) == .passToPane)
        #expect(KeyRule.pane(key(KeyRule.leftArrow)) == .passToPane)
        #expect(KeyRule.pane(key(9, "v", command: true)) == .passToPane)
        #expect(KeyRule.pane(key(13, "w", command: true)) == .closeSettings)
        #expect(KeyRule.pane(key(12, "q", command: true)) == .swallow) // only Esc ends the show
        #expect(KeyRule.pane(key(43, ",", command: true)) == .openSettings) // its Settings tab
        #expect(KeyRule.pane(key(43, ",", command: true, isRepeat: true)) == .swallow)
        #expect(KeyRule.pane(key(12, "q")) == .passToPane)
    }
}

/// The speed keys' steps: ½× 1× 2× 4× 8× 16× 32×, one step at a time, clamped at the ends, never the
/// wrong way.
@Suite struct SpeedStepTests {
    @Test func upAndDownWalkTheSteps() {
        let steps = SpeedSteps.steps
        #expect(steps == [0.5, 1, 2, 4, 8, 16, 32])
        for (i, s) in steps.enumerated() {
            #expect(SpeedSteps.up(from: s) == steps[min(i + 1, steps.count - 1)])
            #expect(SpeedSteps.down(from: s) == steps[max(i - 1, 0)])
        }
    }

    @Test func fromBetweenTheStepsToTheNeighbours() {
        #expect(SpeedSteps.up(from: 3) == 4)
        #expect(SpeedSteps.down(from: 3) == 2)
        #expect(SpeedSteps.up(from: 0.75) == 1)
        #expect(SpeedSteps.down(from: 0.75) == 0.5)
        #expect(SpeedSteps.up(from: 31) == 32)
        #expect(SpeedSteps.down(from: 31) == 16)
    }

    @Test func atTheEndsAndBeyondTheyStayAndNeverGoTheWrongWay() {
        #expect(SpeedSteps.up(from: 32) == 32)
        #expect(SpeedSteps.down(from: 0.5) == 0.5)
        // ¼× is a speed a config may ask for, below the steps: ↑ climbs onto them, ↓ leaves it be.
        #expect(SpeedSteps.up(from: 0.25) == 0.5)
        #expect(SpeedSteps.down(from: 0.25) == 0.25)
        // Read as the show runs it: clamped, and 1 for anything not a number.
        #expect(SpeedSteps.up(from: 100) == 32)
        #expect(SpeedSteps.down(from: 100) == 16)
        #expect(SpeedSteps.up(from: .nan) == 2)
        #expect(SpeedSteps.down(from: .infinity) == 0.5)
        #expect(SpeedSteps.down(from: 0) == 0.25)
    }

    @Test func theWordsForASpeed() {
        #expect(SpeedSteps.number(8) == "8")
        #expect(SpeedSteps.number(0.5) == "0.5")
        #expect(SpeedSteps.number(1) == "1")
        #expect(SpeedSteps.label(0.5) == "½×")
        #expect(SpeedSteps.label(1) == "1×")
        #expect(SpeedSteps.label(32) == "32×")
        #expect(SpeedSteps.label(0.25) == "¼×")
    }
}
