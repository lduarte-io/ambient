import Foundation

// The pointer, as the host hands it to the Director: where it is in scene pixels. Pure, so it can be
// pinned without a window. (When a still pointer counts as gone is the Director's own rule.)

public enum PointerMap {
    /// A point in the show's view (screen points, y up, origin bottom-left) as scene pixels (y down,
    /// origin top-left). `layerOrigin` is where the picture's bottom-left corner sits in the view right
    /// now, burn-in orbit included. nil when the point is outside the picture.
    public static func scenePoint(viewX: Double, viewY: Double, layerOriginX: Double, layerOriginY: Double,
                                  pixelScale: Double, size: PixelSize) -> (x: Double, y: Double)? {
        guard pixelScale > 0, viewX.isFinite, viewY.isFinite else { return nil }
        let x = (viewX - layerOriginX) / pixelScale
        let fromBottom = (viewY - layerOriginY) / pixelScale
        let y = Double(size.height) - fromBottom
        guard x >= 0, y >= 0, x < Double(size.width), y < Double(size.height) else { return nil }
        return (x, y)
    }
}
