import Foundation

// Whether another show is already running, which a launch must not double (the icon door then refuses
// "already running" in silence, code 5). LaunchServices lists every process inside the app's bundle under
// the app's bundle id — the clip helper too (`Contents/MacOS/AmbientRender`, ClipHelper), which it names
// "Ambient" as a UI element — so a process with that id is not yet the show: only one whose executable is
// the app's own is (ladder round 1, n8: while `bin/ambient clip` wrote a clip from the installed bundle, a
// click on the icon did nothing).

public enum InstanceRule {
    /// One process LaunchServices lists under the app's bundle id: its pid and its executable's file name
    /// (nil when it could not be read).
    public struct Listed: Equatable, Sendable {
        public var pid: Int32
        public var executable: String?

        public init(pid: Int32, executable: String?) {
            self.pid = pid
            self.executable = executable
        }
    }

    /// Whether `listed` holds another instance of the show: a process other than this one (`ownPID`)
    /// whose executable is the app's own (`appExecutable`, "Ambient"). The clip helper — or anything else
    /// in the bundle under another name — never counts. One whose executable could not be read counts, as
    /// every listed process did before: two shows would fight over one state file, which is worse than a
    /// launch refused in silence.
    public static func anotherShowIsRunning(_ listed: [Listed], ownPID: Int32, appExecutable: String) -> Bool {
        listed.contains { $0.pid != ownPID && ($0.executable == nil || $0.executable == appExecutable) }
    }
}
