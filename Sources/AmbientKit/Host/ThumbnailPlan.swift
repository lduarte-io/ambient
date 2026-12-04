import Foundation

/// How the Scenes tab's thumbnails are made (notes/vx-1035-plan.md §4.1): `Thumbnail.render` off the main
/// thread, one scene at a time, at the picture size the pane's largest pixel size gives on this screen —
/// the smallest picture the show itself reaches, so a size every scene is tested at (`SceneSizeTests`),
/// never smaller — from a fixed seed, about forty simulated seconds in. Shown nearest-neighbour at a
/// whole-number fraction of the screen's own pixels, so every pixel shown is a pixel of the scene.
public enum ThumbnailPlan {
    public static let seed: UInt64 = 1
    public static let seconds = 40.0
    /// The widest a thumbnail is shown, in points.
    public static let widestPoints = 110.0

    /// The picture size a thumbnail is made at, for a screen this many points across.
    public static func size(screenWidth: Double, screenHeight: Double) -> PixelSize {
        ShowGeometry.sceneSize(screenWidth: screenWidth, screenHeight: screenHeight,
                               pixelScale: AmbientConfig.panePixelScales.upperBound)
    }

    /// How many of the thumbnail's pixels go to one of the screen's (1 = every one shown): the least
    /// whole number that keeps it within `widestPoints` on a screen of `backingScale` pixels a point.
    public static func divisor(pixelsWide: Int, backingScale: Double) -> Int {
        let scale = backingScale.isFinite && backingScale > 0 ? backingScale : 1
        let points = Double(max(1, pixelsWide)) / scale
        return max(1, Int((points / widestPoints).rounded(.up)))
    }

    /// The thumbnail's size on screen, in points.
    public static func displaySize(_ size: PixelSize, backingScale: Double) -> (width: Double, height: Double) {
        let scale = backingScale.isFinite && backingScale > 0 ? backingScale : 1
        let k = Double(divisor(pixelsWide: size.width, backingScale: scale))
        return (Double(size.width) / scale / k, Double(size.height) / scale / k)
    }

    /// The Scenes tab's row pitch, in whole points: the thumbnail and a little room above and below it,
    /// never less than `shortestRow`. Every folded row is this tall (a row whose caption is open is taller:
    /// `CaptionFold`, `ListPitch`), and a lift's arithmetic reads the pitch alone, so where a lifted row
    /// lands is a matter of arithmetic (`BrowserRules.landingIndex`, `RowLift`).
    public static let shortestRow = 44.0

    public static func rowHeight(_ size: PixelSize, backingScale: Double) -> Double {
        max(shortestRow, (displaySize(size, backingScale: backingScale).height + 12).rounded(.up))
    }
}
