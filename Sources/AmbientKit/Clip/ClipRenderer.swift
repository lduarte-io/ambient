import Foundation

/// Renders a whole clip from a frame source. It knows nothing of the Director: `frames(i)` advances the
/// caller's show by the plan's step and returns movie frame `i`'s scene frame. Synchronous — run it off
/// the main thread (MovieWriter.swift's header says how).
public enum ClipRenderer {
    public struct Progress: Sendable, Equatable {
        public let framesDone: Int
        public let framesTotal: Int
        public var fraction: Double { framesTotal > 0 ? Double(framesDone) / Double(framesTotal) : 1 }
        public init(framesDone: Int, framesTotal: Int) {
            self.framesDone = framesDone
            self.framesTotal = framesTotal
        }
    }

    /// What `progress` answers.
    public enum Answer: Sendable, Equatable { case keepGoing, cancel }

    /// Writes `plan.frameCount` frames to `destination`. `progress` hears 0 of N before the first frame
    /// and again after every frame; answering `.cancel` stops at once and throws `ClipError.cancelled`
    /// with nothing left behind. Any other failure (a frame of the wrong size, the encoder, the disk)
    /// throws its `ClipError`, also leaving nothing. Returns `destination` on success.
    @discardableResult
    public static func render(plan: ClipPlan, to destination: URL, overwrite: Bool = false,
                              frames: (Int) throws -> UnsafeBufferPointer<UInt32>,
                              progress: (Progress) -> Answer = { _ in .keepGoing }) throws -> URL {
        let writer = try MovieWriter(plan: plan, destination: destination, overwrite: overwrite)
        do {
            let total = plan.frameCount
            if progress(Progress(framesDone: 0, framesTotal: total)) == .cancel { throw ClipError.cancelled }
            for i in 0..<total {
                // A pool per frame: AVFoundation's autoreleased objects would otherwise pile up for the
                // whole render on a thread with no run loop.
                try autoreleasepool {
                    try writer.append(frame32: try frames(i))
                }
                if progress(Progress(framesDone: i + 1, framesTotal: total)) == .cancel { throw ClipError.cancelled }
            }
            return try writer.finish()
        } catch {
            writer.cancel()
            throw error
        }
    }
}
