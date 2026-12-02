import Foundation

// The one place a still of a scene is made (notes/vx-1035-plan.md §3): the Scenes browser's thumbnails
// and `AmbientRender --thumb`. No window, no Director: the scene built at the size asked, stepped as the
// Director steps it, drawn once, and turned into pixels as the Director would show them.

public enum Thumbnail {
    /// The scene `type` built at `size` from `seed`, advanced `seconds` simulated seconds (in slices of at
    /// most 1/15 s, the Director's rule), drawn once: one `0xFFRRGGBB` per pixel, row-major — a 1-bit
    /// scene ordered-dithered to black and white exactly as on screen, a colour scene as painted. The same
    /// arguments give the same pixels (a scene that reads the time of day reads
    /// `AmbientEnvironment.shared.now`, so pin it for that). Build it at a size the show itself reaches
    /// and scale the picture down for the browser: some scenes cannot be laid out far below the show's
    /// sizes (the city at 64 × 40). It shares nothing of its own, so it may run off the main thread: what a
    /// scene shares is the lock-guarded environment and lookup tables built once and only read (as of
    /// VX-1035; a scene that adds shared state it writes must keep this true).
    public static func render(type: any AmbientScene.Type, size: PixelSize, seed: UInt64, seconds: Double) -> [UInt32] {
        let scene = type.init(size: size, seed: seed)
        Director.advance(scene, seconds.isFinite ? max(0, seconds) : 0)
        var out = [UInt32](repeating: 0xFF00_0000, count: size.count)
        out.withUnsafeMutableBufferPointer { frame in
            if type.isColor {
                let canvas = ColorCanvas(size: size)
                canvas.clear(.black)
                scene.draw(into: canvas)
                canvas.copy(into: frame)
            } else {
                let canvas = Canvas(size: size)
                canvas.clear()
                scene.draw(into: canvas)
                canvas.dither(into32: frame)
            }
        }
        return out
    }
}
