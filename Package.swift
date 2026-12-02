// swift-tools-version: 6.2
//
// Ambient (VX-997) — living pixel scenes for the Mac's built-in screen: an app she opens from an icon,
// and the stage coordinator's `bin/ambient`. Grown from Variorum's stage ambient (VX-458) into its own
// repo; never part of the Variorum app. Apple frameworks only. README.md is the contract; the headless
// tests are `swift test`.
import PackageDescription

let package = Package(
    name: "Ambient",
    platforms: [.macOS(.v26)],
    targets: [
        // Everything testable without a window: the canvases, the scene system, the scenes, the stage
        // rule, the clip writer, and the host's pure decisions (keys, pointer, the panel, weather).
        .target(name: "AmbientKit"),
        // The AppKit host: the window, the frame clock, keys and pointer, the stage watch, the panel. The
        // show is the process ~/.variorum/ambient.state names: a process called "Ambient" can also be one
        // of this package's own test stand-ins for a few seconds (README, rail 1).
        .executableTarget(name: "Ambient", dependencies: ["AmbientKit"]),
        // The offscreen dev aids (GIFs, stills, bench, list, the play order, thumbnails, gallery), under
        // their own name — and the clip helper: `--render-movie`, which the app runs from inside its bundle
        // (Contents/MacOS/AmbientRender) and `bin/ambient clip` runs directly.
        .executableTarget(name: "AmbientRender", dependencies: ["AmbientKit"]),
        // The app icon, written headlessly for `bin/ambient` (then iconutil), under its own name.
        .executableTarget(name: "AmbientIcon", dependencies: ["AmbientKit"]),
        .testTarget(name: "AmbientKitTests", dependencies: ["AmbientKit"]),
    ]
)
