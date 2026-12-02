import Foundation

// What the settings pane may do to the config, as pure rules: turn a scene on or off (never the last
// one), give it its own minutes or hand it back to the default. The pane edits an `AmbientConfig`, the
// host assigns it to the Director (it applies at once) and saves it as her file.

public extension AmbientConfig {
    func isOn(_ name: String) -> Bool { isOn(name, in: .registered) }
    /// The last scene left on cannot be turned off: the show always has something to show.
    func canTurnOff(_ name: String) -> Bool { canTurnOff(name, in: .registered) }
    /// Turns a scene on (at `onWeight`, the weight the default config gives it) or off. Its minutes stay.
    /// Turning off the last scene left on is refused.
    mutating func setOn(_ name: String, _ on: Bool, onWeight: Double = 1) { setOn(name, on, onWeight: onWeight, in: .registered) }
    /// A scene's own minutes on screen; nil hands it back to the default. Its weight stays.
    mutating func setMinutes(_ name: String, _ minutes: Double?) { setMinutes(name, minutes, in: .registered) }
}

extension AmbientConfig {
    /// The longest a scene may be asked to stay, in minutes (a day).
    public static let longestMinutes = 24.0 * 60

    func entry(_ name: String, in catalog: SceneCatalog) -> SceneWeight? {
        roster(in: catalog).first { $0.name == name }
    }

    func isOn(_ name: String, in catalog: SceneCatalog) -> Bool {
        (entry(name, in: catalog)?.weight ?? 0) > 0
    }

    func canTurnOff(_ name: String, in catalog: SceneCatalog) -> Bool {
        roster(in: catalog).contains { $0.weight > 0 && $0.name != name }
    }

    mutating func setOn(_ name: String, _ on: Bool, onWeight: Double, in catalog: SceneCatalog) {
        guard var e = entry(name, in: catalog) else { return }
        if !on, !canTurnOff(name, in: catalog) { return }
        e.weight = on ? (onWeight > 0 ? onWeight : 1) : 0
        set(e)
    }

    mutating func setMinutes(_ name: String, _ minutes: Double?, in catalog: SceneCatalog) {
        guard var e = entry(name, in: catalog) else { return }
        e.minutes = minutes.flatMap { $0.isFinite && $0 >= 0 ? min($0, Self.longestMinutes) : nil }
        set(e)
    }
}

/// The two doors into the one binary: the icon (Finder, no arguments) and the coordinator's command.
public enum Door: Equatable, Sendable {
    case icon, command

    /// `bin/ambient on` says `--command`; anything else is her opening the app.
    public static func from(arguments: [String]) -> Door {
        arguments.dropFirst().contains("--command") ? .command : .icon
    }

    /// What the icon door says when the stage forbids the show (rail 2). One plain alert, then it exits.
    public static func alert(for stage: StageVerdict) -> (title: String, text: String)? {
        switch stage {
        case .free, .hold, .allowed: nil
        case .foreign(let who, let reason):
            ("The stage is in use", "\(who) holds the stage: \(reason)\n\nAmbient stays off until the stage is free.")
        case .pending:
            ("The stage is being claimed", "Someone is taking the stage right now. Ambient stays off until the stage is free.")
        case .unreadable:
            ("The stage claim can't be read", "There is a stage claim Ambient can't read, so it is staying off to be safe.")
        }
    }
}
