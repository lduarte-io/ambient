import AmbientKit
import AppKit

// MARK: Log and state (the coordinator reads both; stage.log is Tools/stage's alone)

final class Journal {
    let log: URL
    let state: URL
    private let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return f
    }()

    init(log: URL, state: URL) {
        self.log = log
        self.state = state
        try? FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
    }

    func line(_ text: String) {
        let entry = "\(stamp.string(from: Date()))  \(text)\n"
        if let h = try? FileHandle(forWritingTo: log) {
            h.seekToEndOfFile()
            h.write(Data(entry.utf8))
            try? h.close()
        } else {
            try? Data(entry.utf8).write(to: log)
        }
    }

    func writeState(pid: pid_t, scene: String, since: Date, window: Int, speed: Double) {
        let text = StateFile.contents(pid: pid, scene: scene, since: since, window: window, speed: speed)
        try? Data(text.utf8).write(to: state, options: .atomic)
    }

    /// Only when the file names this process (StateFile): a second instance's refusal never takes the
    /// running show's file away.
    func clearState() { StateFile.clear(at: state, ownPID: ProcessInfo.processInfo.processIdentifier) }

    /// VX-1001: this process is refusing to start and is still here (an alert waiting for her OK), so the
    /// road's name fallback must not take it for the show (`RefusalMark`, beside the state file).
    func markRefusing() {
        let text = RefusalMark.contents(pid: ProcessInfo.processInfo.processIdentifier)
        try? Data(text.utf8).write(to: RefusalMark.url(besideState: state), options: .atomic)
    }

    /// The mark goes with the process — only while it names this one.
    func clearRefusing() {
        StateFile.clear(at: RefusalMark.url(besideState: state), ownPID: ProcessInfo.processInfo.processIdentifier)
    }
}

@MainActor
func builtInScreen() -> NSScreen? {
    let builtIn = NSScreen.screens.first { s in
        guard let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
        return CGDisplayIsBuiltin(CGDirectDisplayID(n.uint32Value)) != 0
    }
    return builtIn ?? NSScreen.screens.first
}

@MainActor
func displayID(_ screen: NSScreen) -> CGDirectDisplayID {
    (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? CGMainDisplayID()
}
