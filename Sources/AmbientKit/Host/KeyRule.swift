import Foundation

// Rail 5 as she ruled it (R-997-2), with the second edition's keys (notes/vx-1035-plan.md §4.2): ONLY
// Esc ends the show. Space and → dissolve to the next scene (the queue first, then the order), ← to the
// one before; ↑ and ↓ step the speed along `SpeedSteps`, and `1` puts it back to 1×; Tab and G open the
// panel on its Scenes tab, ⌘, and S on its Settings tab; R begins the scene on screen afresh. Every other
// key is swallowed without a sound, so nothing she types lands in an app hidden behind the show.
// Brightness, volume and the other media keys never arrive here at all: they are system-defined events
// the system handles before any app, and the host installs nothing that could see or stop them.
// The decision is this pure rule; the host only feeds it key-downs and acts on the answer.

public struct KeyPress: Equatable, Sendable {
    /// The hardware key code (`NSEvent.keyCode`).
    public var keyCode: UInt16
    /// `charactersIgnoringModifiers`, as typed on her layout.
    public var characters: String
    public var command: Bool
    public var control: Bool
    public var option: Bool
    /// A key held down: the system's auto-repeat, not a fresh press.
    public var isRepeat: Bool

    public init(keyCode: UInt16, characters: String = "", command: Bool = false, control: Bool = false,
                option: Bool = false, isRepeat: Bool = false) {
        self.keyCode = keyCode
        self.characters = characters
        self.command = command
        self.control = control
        self.option = option
        self.isRepeat = isRepeat
    }
}

public enum KeyAction: Equatable, Sendable {
    /// Esc with nothing open: the show ends.
    case endShow
    /// Space or →: dissolve to the next scene (`Director.next()`).
    case nextScene
    /// ←: dissolve to the scene before (`Director.previous()`).
    case previousScene
    /// ↑: one step faster along `SpeedSteps`.
    case faster
    /// ↓: one step slower along `SpeedSteps`.
    case slower
    /// `1`: back to 1×.
    case normalSpeed
    /// R: the scene on screen begins afresh (`Director.restart()`).
    case restartScene
    /// Tab or G: the panel, on its Scenes tab.
    case openScenes
    /// `⌘,` or `S`: the panel, on its Settings tab (P-997-2).
    case openSettings
    /// Esc (or ⌘W) with the panel open: the panel goes, the show stays.
    case closeSettings
    /// Everything else that reaches the show: eaten, silently.
    case swallow
    /// A key for the panel's own fields and buttons: left alone.
    case passToPane
}

public enum KeyRule {
    public static let escape: UInt16 = 53
    public static let space: UInt16 = 49
    public static let tab: UInt16 = 48
    public static let leftArrow: UInt16 = 123
    public static let rightArrow: UInt16 = 124
    public static let downArrow: UInt16 = 125
    public static let upArrow: UInt16 = 126

    /// A key-down that reached the show's window. `settingsOpen`: the panel is up, whichever window has
    /// the keyboard — the first Esc always closes the panel, and only a second one ends the show. (While
    /// the panel has the keyboard the show's keys never come here: the panel's own keys are `pane`'s.)
    public static func show(_ key: KeyPress, settingsOpen: Bool) -> KeyAction {
        let bare = !key.command && !key.control && !key.option
        // A held key never acts twice — holding Esc to close the panel must not also end the show — but
        // the speed keys may repeat: holding ↑ climbs the steps.
        if key.isRepeat {
            guard bare else { return .swallow }
            switch key.keyCode {
            case upArrow: return .faster
            case downArrow: return .slower
            default: return .swallow
            }
        }
        if key.keyCode == escape { return settingsOpen ? .closeSettings : .endShow }
        if key.command, !key.control, !key.option, key.characters == "," { return .openSettings }
        guard bare else { return .swallow }
        switch key.keyCode {
        case space, rightArrow: return .nextScene
        case leftArrow: return .previousScene
        case upArrow: return .faster
        case downArrow: return .slower
        case tab: return .openScenes
        default: break
        }
        switch key.characters.lowercased() {
        case "s": return .openSettings
        case "g": return .openScenes
        case "r": return .restartScene
        case "1": return .normalSpeed
        default: return .swallow
        }
    }

    /// A key-down that reached the panel. Esc and ⌘W dismiss it; ⌘, turns it to its Settings tab; ⌘Q
    /// does nothing (only Esc ends the show); the rest is the panel's own typing.
    public static func pane(_ key: KeyPress) -> KeyAction {
        if key.keyCode == escape { return key.isRepeat ? .swallow : .closeSettings }
        if key.command, !key.control, !key.option {
            switch key.characters.lowercased() {
            case "w": return .closeSettings
            case ",": return key.isRepeat ? .swallow : .openSettings
            case "q": return .swallow
            default: break
            }
        }
        return .passToPane
    }
}

/// The speed keys' steps (notes/vx-1035-plan.md §4.2): ½× 1× 2× 4× 8× 16× 32×. From any speed, ↑ goes to
/// the next step above it and ↓ to the next step below it; at either end it stays. A speed between two
/// steps (a hand-edited config's 3×) goes to its neighbours; one outside the steps (a config may ask for
/// ¼×) is never pushed the wrong way — ↑ from ¼× is ½×, ↓ from ¼× stays ¼×.
public enum SpeedSteps {
    public static let steps: [Double] = [0.5, 1, 2, 4, 8, 16, 32]

    /// The step above `speed`, or `speed` itself (as the show runs it) at the top.
    public static func up(from speed: Double) -> Double {
        let s = AmbientConfig.clampedSpeed(speed)
        return steps.first { $0 > s } ?? s
    }

    /// The step below `speed`, or `speed` itself (as the show runs it) at the bottom.
    public static func down(from speed: Double) -> Double {
        let s = AmbientConfig.clampedSpeed(speed)
        return steps.last { $0 < s } ?? s
    }

    /// "8" or "0.5" — the number as the log, the state file and `bin/ambient status` write it (with an
    /// "x" after it there: `SPEED 8x`, `speed=8x`).
    public static func number(_ speed: Double) -> String {
        String(format: "%g", AmbientConfig.clampedSpeed(speed))
    }

    /// "½×", "1×", "8×" — what the panel shows.
    public static func label(_ speed: Double) -> String {
        let s = AmbientConfig.clampedSpeed(speed)
        switch s {
        case 0.5: return "½×"
        case 0.25: return "¼×"
        default: return "\(number(s))×"
        }
    }
}
