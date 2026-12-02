import Foundation

/// One run of the clip helper (VX-1035, X2b): the process started, its stdout read line by line as it comes
/// (`heard`, for each FRAME and SAVED — ClipLine) and its stderr to the end, each on a queue of its own;
/// once both pipes are done and the helper has exited, `ended` hears its exit status and what it said on
/// stderr. `stop()` sends TERM (the helper then removes its partial file). The panel's ClipStore drives the
/// helper through this, so ClipHelperRunTests can drive the real tool exactly as the panel does.
///
/// The handlers run on the reading queues, never the main thread: a caller hops to its own (they are
/// `@Sendable`, so no actor isolation is assumed of them — a main-actor handler run on another queue would
/// trap at Swift's executor check).
public final class ClipHelperRun: @unchecked Sendable {
    private let process = Process()
    public var pid: Int32 { process.processIdentifier }
    public var isRunning: Bool { process.isRunning }

    /// Starts `helper` with `arguments` at `quality` (utility by default: below the show's own frames).
    /// Throws when it cannot be started; then no handler is ever called.
    public init(helper: URL, arguments: [String], quality: QualityOfService = .utility,
                heard: @escaping @Sendable (ClipLine.Event) -> Void,
                ended: @escaping @Sendable (_ status: Int32, _ standardError: String) -> Void) throws {
        process.executableURL = helper
        process.arguments = arguments
        process.qualityOfService = quality
        process.standardInput = FileHandle.nullDevice
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        try process.run()
        let process = self.process
        let outRead = out.fileHandleForReading, errRead = err.fileHandleForReading
        let said = Said()
        let errorsDone = DispatchGroup()
        errorsDone.enter()
        DispatchQueue.global(qos: .utility).async {
            said.text = String(decoding: errRead.readDataToEndOfFile(), as: UTF8.self)
            errorsDone.leave()
        }
        DispatchQueue.global(qos: .utility).async {
            var pending = Data()
            while true {
                let chunk = outRead.availableData
                if chunk.isEmpty { break }
                pending.append(chunk)
                while let newline = pending.firstIndex(of: 0x0A) {
                    let line = String(decoding: pending[pending.startIndex..<newline], as: UTF8.self)
                    pending.removeSubrange(pending.startIndex...newline)
                    if let event = ClipLine.parse(line) { heard(event) }
                }
            }
            errorsDone.wait()
            process.waitUntilExit()
            ended(process.terminationStatus, said.text)
        }
    }

    /// TERM: the helper stops at its next frame and leaves nothing.
    public func stop() {
        if process.isRunning { process.terminate() }
    }

    /// What the helper said on stderr (written once on its queue, read once after it).
    private final class Said: @unchecked Sendable {
        private let lock = NSLock()
        private var value = ""
        var text: String {
            get { lock.withLock { value } }
            set { lock.withLock { value = newValue } }
        }
    }
}
