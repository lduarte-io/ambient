import Foundation

// The icon door's one alert when the show cannot start (rail 2; the live look's V1-3, where the alert
// stayed behind the terminal and waited for a click, so a walk or a capture could sit under it). It comes
// to the front and takes the keyboard, so Return or Esc dismisses it, and it goes by itself after about
// twenty seconds, saying so. Only on the icon door: the command road has a terminal to read, shows
// nothing and so takes no focus (rail 7: a refusal hands focus back only where it took it). While it is
// up the process still marks itself refusing, and it exits with the refusal's code (VX-1001).

public enum RefusalAlert {
    /// How long it waits for her before it goes by itself.
    public static let closesAfterSeconds = 20.0
    /// The line it ends with, so nobody wonders why it went.
    public static let closingLine = "This closes by itself in a moment."

    /// Whether a refusal shows the alert: on the icon door, but never for "already running" (code 5),
    /// which needs no words. Never on the command road.
    public static func shows(door: Door, code: Int32) -> Bool { door == .icon && code != 5 }

    /// What it says: the stage's words when a claim forbids the show (`Door.alert`), else the reason as a
    /// sentence; then the closing line.
    public static func words(stage: StageVerdict?, reason: String) -> (title: String, text: String) {
        let said = stage.flatMap(Door.alert(for:)) ?? (title: "Ambient can't start", text: sentence(reason))
        return (said.title, said.text + "\n\n" + closingLine)
    }

    static func sentence(_ why: String) -> String { why.prefix(1).uppercased() + why.dropFirst() + "." }

    /// The keys that dismiss it: Return, Enter or Esc, pressed alone (a held key's repeats are not a press).
    public static func dismisses(_ key: KeyPress) -> Bool {
        guard !key.command, !key.control, !key.option, !key.isRepeat else { return false }
        return key.keyCode == returnKey || key.keyCode == enterKey || key.keyCode == KeyRule.escape
    }

    public static let returnKey: UInt16 = 36
    public static let enterKey: UInt16 = 76

    /// Whether it is time for it to go by itself, `seconds` after it came up. A clock that makes no sense
    /// sends it at once: it never stays for good.
    public static func isDue(openFor seconds: Double) -> Bool { !seconds.isFinite || seconds >= closesAfterSeconds }

    /// How it went, for the log.
    public enum Closing: String, Sendable {
        case pressed = "dismissed"
        case byItself = "closed by itself"
    }
}
