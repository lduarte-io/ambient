import AmbientKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// AmbientIcon — writes the app icon (AmbientKit's AppIcon) headlessly. It never opens a window, and its
// own name keeps it apart from the show ("Ambient"). `bin/ambient` runs it, then `iconutil`.
//
//   AmbientIcon DIR.iconset          every size an .iconset holds (iconutil -c icns DIR.iconset)
//   AmbientIcon --png FILE [SIZE]    one PNG to look at (default 1024)

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("AmbientIcon: \(message)\n".utf8))
    exit(2)
}

func writePNG(size: Int, to url: URL) {
    let bytes = AppIcon.render(size: size)
    guard let provider = CGDataProvider(data: Data(bytes) as CFData),
          let space = CGColorSpace(name: CGColorSpace.sRGB),
          let image = CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4,
                              space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                              provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
          let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { fail("could not make \(url.path)") }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fail("could not write \(url.path)") }
}

let args = Array(CommandLine.arguments.dropFirst())
if args.first == "--png" {
    guard args.count >= 2 else { fail("--png wants a file") }
    let size = args.count >= 3 ? (Int(args[2]) ?? 1024) : 1024
    writePNG(size: size, to: URL(fileURLWithPath: args[1]))
    print("wrote \(args[1]) (\(size) px)")
} else if let dir = args.first, args.count == 1 {
    let url = URL(fileURLWithPath: dir, isDirectory: true)
    do { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) } catch { fail("\(error)") }
    for (file, size) in AppIcon.iconset { writePNG(size: size, to: url.appendingPathComponent(file)) }
    print("wrote \(AppIcon.iconset.count) images to \(url.path)")
} else {
    fail("usage: AmbientIcon DIR.iconset | --png FILE [SIZE]")
}
