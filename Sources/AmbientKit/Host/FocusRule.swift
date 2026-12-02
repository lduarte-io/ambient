import Foundation

// When losing the keyboard ends the show. Only Esc ends it on purpose (R-997-2), but the show covers the
// whole screen: when another app really takes the keyboard (⌘Tab, Spotlight, a click on a notification),
// staying up would hide whatever she is now typing into, so the show goes and leaves focus there. Its
// own settings pane is one of its own windows and never counts, and neither does a moment's flicker:
// the host decides a beat after the app resigned, from what is true then.

public enum FocusRule {
    /// How long the host waits after resigning active before it decides.
    public static let settleSeconds = 0.3

    /// A beat after the app resigned active: does the show end? Only when the app is still not active
    /// and the frontmost app is some other process. `frontPID` nil = the system could not say; that is
    /// not a reason to stay over an app we cannot see.
    public static func lostFocusEndsShow(stillActive: Bool, frontPID: Int32?, ownPID: Int32) -> Bool {
        if stillActive { return false }
        if let frontPID, frontPID == ownPID { return false }
        return true
    }

    /// Whether the show, going, hands the keyboard back to the app that was in front when it came up.
    /// Only when she (or the coordinator for her) ended it AND no one else is taking the stage at that
    /// moment: `stage` is the claim as read at the exit itself. A stage claim means a walk or a test is
    /// taking the screen and its app has just come forward — and Variorum's stage hook ends the show
    /// with TERM, the same signal as `off`, so a claim standing (or being written, or unreadable) at
    /// the exit leaves focus where it is whatever ended the show (plan §11.2, F2b). Another app taking
    /// the keyboard is where she went: focus stays there too.
    public static func handsFocusBack(after exit: ShowExit, stage: StageVerdict) -> Bool {
        switch exit {
        case .asked: stage.permitsAmbient
        case .stageClaim, .lostFocus: false
        }
    }
}

/// Why the show is ending, as far as the keyboard is concerned.
public enum ShowExit: Sendable, Equatable {
    /// Esc, `bin/ambient off` or another signal (Variorum's stage hook sends TERM too), a quit request
    /// (a logout or restart).
    case asked
    /// A stage claim whose reason is not `HOLD:` (rail 2).
    case stageClaim
    /// Another app took the keyboard (`lostFocusEndsShow`).
    case lostFocus
}
