import AmbientKit
import AppKit
import SwiftUI

// The Scenes tab's still pictures (notes/vx-1035-plan.md §4.1): each made by `Thumbnail.render` off the
// main thread, one scene at a time, at the size ThumbnailPlan names, from a fixed seed, about forty
// simulated seconds in; kept in memory for the session. They must never slow the show: one at a time,
// on a serial queue at utility QoS (below the show's own work, which runs on the main thread at the
// user-interactive level), and only while the panel is open — closing it lets the one being made
// finish and starts no other.

@MainActor
final class ThumbnailStore: ObservableObject {
    @Published private(set) var images: [String: CGImage] = [:]
    /// The picture size every thumbnail is made at.
    let size: PixelSize
    private var pending: [String] = []
    private var making = false
    private var wanted = false
    private let queue = DispatchQueue(label: "io.lduarte.Ambient.thumbnails", qos: .utility)

    init(size: PixelSize) { self.size = size }

    /// The panel is open: make whatever is not made yet, in this order (the play order).
    func resume(order: [String]) {
        wanted = true
        pending = order.filter { images[$0] == nil }
        makeNext()
    }

    /// The panel has gone: start no more.
    func pause() {
        wanted = false
        pending.removeAll()
    }

    private func makeNext() {
        guard wanted, !making, !pending.isEmpty else { return }
        let name = pending.removeFirst()
        guard images[name] == nil else { return makeNext() }
        making = true
        let size = self.size
        queue.async { [weak self] in
            let image = ThumbnailStore.make(name, size: size)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.making = false
                    if let image { self.images[name] = image }
                    self.makeNext()
                }
            }
        }
    }

    /// One scene's still as an image, exactly as the Director would show it (the same pixel layout as
    /// the show's frames: premultiplied-first, 32-bit little-endian, sRGB).
    nonisolated static func make(_ name: String, size: PixelSize) -> CGImage? {
        guard let type = SceneRegistry.type(named: name) else { return nil }
        let pixels = Thumbnail.render(type: type, size: size, seed: ThumbnailPlan.seed, seconds: ThumbnailPlan.seconds)
        let data = pixels.withUnsafeBufferPointer { Data(buffer: $0) }
        guard let provider = CGDataProvider(data: data as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: size.width, height: size.height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: size.width * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

/// One scene's thumbnail, or a quiet placeholder until it arrives; nearest-neighbour, at a whole-number
/// fraction of the screen's pixels (ThumbnailPlan).
struct ThumbnailView: View {
    @ObservedObject var store: ThumbnailStore
    let name: String
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let shown = ThumbnailPlan.displaySize(store.size, backingScale: displayScale)
        Group {
            if let image = store.images[name] {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.none)
            } else {
                Rectangle().fill(Color.white.opacity(0.06))
            }
        }
        .frame(width: shown.width, height: shown.height)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color.white.opacity(0.08)))
    }
}
