import Foundation

/// What can go wrong saving a clip, each in a plain sentence (`message`), fit to show her as it is.
public enum ClipError: Error, Equatable, Sendable, LocalizedError, CustomStringConvertible {
    /// A file is already where the movie would go, and the caller did not ask to replace it.
    case destinationExists(path: String)
    /// The folder the movie would go in cannot be made or written to.
    case cannotWriteFolder(path: String, reason: String)
    /// The movie writer would not start (the settings, the encoder or the file).
    case cannotStart(reason: String)
    /// A frame was not the plan's scene size.
    case wrongFrameSize(expected: Int, got: Int)
    /// Writing stopped part way (the encoder or the disk).
    case writeFailed(reason: String)
    /// The render was cancelled; nothing was left behind.
    case cancelled
    /// The movie was already finished or cancelled; nothing more can be written to it.
    case notWriting

    public var message: String {
        switch self {
        case let .destinationExists(path): "There is already a file at \(path)."
        case let .cannotWriteFolder(path, reason): "Can't save a movie in \(path): \(reason)"
        case let .cannotStart(reason): "The movie could not be started: \(reason)"
        case let .wrongFrameSize(expected, got): "A frame had \(got) pixels where the scene has \(expected)."
        case let .writeFailed(reason): "The movie could not be written: \(reason)"
        case .cancelled: "The movie was cancelled; nothing was saved."
        case .notWriting: "The movie is already finished or cancelled."
        }
    }

    public var errorDescription: String? { message }
    public var description: String { message }
}
