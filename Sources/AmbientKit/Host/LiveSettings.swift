import Foundation

// Frame rate and pixel size, changed in the settings pane while the show is up (R-997-9: "frame rate
// and pixel size sohuld be changable"): the values the pane offers, how big the picture is at a pixel
// size, and what a new config asks of the running show. Pure, so the host only carries them out.

public extension AmbientConfig {
    /// The frame rates the pane offers, in frames a second.
    static let paneFrameRates: ClosedRange<Double> = 8...30
    /// The pixel sizes the pane offers, in screen points per scene pixel.
    static let panePixelScales: ClosedRange<Double> = 2...6

    /// The pane's frame rate: whole frames a second, inside `paneFrameRates`.
    mutating func setFrameRate(_ fps: Double) {
        guard fps.isFinite else { return }
        self.fps = clamp(fps.rounded(), Self.paneFrameRates.lowerBound, Self.paneFrameRates.upperBound)
    }

    /// The pane's pixel size: whole points a pixel, inside `panePixelScales`.
    mutating func setPixelScale(_ points: Double) {
        guard points.isFinite else { return }
        pixelScale = clamp(points.rounded(), Self.panePixelScales.lowerBound, Self.panePixelScales.upperBound)
    }
}

/// The picture on the show's screen.
public enum ShowGeometry {
    /// The scene's size for a screen this many points across at `pixelScale` points a pixel: enough
    /// whole pixels to cover it, rounding up (the Pro's 1728 × 1117 at 3 points is 576 × 373).
    public static func sceneSize(screenWidth: Double, screenHeight: Double, pixelScale: Double) -> PixelSize {
        let scale = pixelScale.isFinite && pixelScale > 0 ? pixelScale : 1
        return PixelSize(width: Int((screenWidth / scale).rounded(.up)), height: Int((screenHeight / scale).rounded(.up)))
    }

    /// Where the picture sits in the show's view at rest, before the burn-in orbit: centred, on whole
    /// points, covering the screen (it overhangs by less than one scene pixel where the screen is not a
    /// whole number of pixels across).
    public static func pictureFrame(screenWidth: Double, screenHeight: Double, pixelScale: Double) -> CGRect {
        let scale = pixelScale.isFinite && pixelScale > 0 ? pixelScale : 1
        let size = sceneSize(screenWidth: screenWidth, screenHeight: screenHeight, pixelScale: scale)
        let w = Double(size.width) * scale, h = Double(size.height) * scale
        return CGRect(x: ((screenWidth - w) / 2).rounded(.down), y: ((screenHeight - h) / 2).rounded(.down), width: w, height: h)
    }

    /// "576 × 373".
    public static func text(_ size: PixelSize) -> String { "\(size.width) × \(size.height)" }
}

/// What a new config asks of the running show beyond handing it to the Director (which takes the
/// scenes and timing itself).
public struct LiveChange: Equatable, Sendable {
    /// The frame rate changed: the frame clock is retimed. (The simulation steps by the real time
    /// between frames, so no scene runs faster or slower for it.)
    public var retimeClock: Bool
    /// The pixel size changed: a new Director at the new scene size, keeping the scene on screen by
    /// name (from a new seed, at its place in its year and its hour: `Director.rebuilt`), swapped into
    /// the same window — the show never ends for it.
    public var rebuildPicture: Bool

    public init(retimeClock: Bool, rebuildPicture: Bool) {
        self.retimeClock = retimeClock
        self.rebuildPicture = rebuildPicture
    }

    public static func between(_ old: AmbientConfig, _ new: AmbientConfig) -> LiveChange {
        LiveChange(retimeClock: old.fps != new.fps, rebuildPicture: old.pixelScale != new.pixelScale)
    }
}
