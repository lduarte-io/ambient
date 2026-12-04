import AmbientKit
import AppKit
import QuartzCore

// The first-open line on the screen (FirstOpenLine's look, FirstOpen's rule): a layer of its own above the
// picture, never drawn into the Director's frame. It takes no click and no key and nothing waits on it; its
// fades are Core Animation's, so the frame clock does nothing for it. The showing is spent — the owed mark
// removed — only once it has fully faded in; a show that ends before then leaves the mark for the next open
// from the icon. Under the self-test aid `--first-open-line` no mark is read or written.

extension Host {
    func showFirstOpenLine() {
        guard firstOpenLayer == nil, let view = window?.contentView, let parent = view.layer,
              let image = FirstOpenLine.image() else { return }
        let raster = FirstOpenLine.raster()
        let line = CALayer()
        line.contents = image
        line.magnificationFilter = .nearest
        line.minificationFilter = .nearest
        line.contentsGravity = .resize
        line.actions = ["contents": NSNull(), "position": NSNull(), "bounds": NSNull(), "opacity": NSNull()]
        let picture = ShowGeometry.pictureFrame(screenWidth: screenFrame.width, screenHeight: screenFrame.height,
                                                pixelScale: config.pixelScale)
        line.frame = FirstOpenLine.frame(picture: picture, pixelScale: config.pixelScale, raster: raster)
        line.opacity = 0
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        let (values, keyTimes) = FirstOpenLine.keyframes
        fade.values = values
        fade.keyTimes = keyTimes.map { NSNumber(value: $0) }
        fade.beginTime = line.convertTime(CACurrentMediaTime(), from: nil) + FirstOpenLine.delay
        fade.duration = FirstOpenLine.gone - FirstOpenLine.delay
        fade.fillMode = .both
        fade.isRemovedOnCompletion = false
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        parent.addSublayer(line) // above the picture's layer
        line.add(fade, forKey: "first-open")
        CATransaction.commit()
        firstOpenLayer = line

        DispatchQueue.main.asyncAfter(deadline: .now() + FirstOpenLine.fullyIn) { [weak self] in
            guard let self, !self.finished, self.firstOpenLayer != nil else { return }
            if self.options.firstOpenLine {
                self.journal.line("HINT    first open: shown (--first-open-line: no mark read or written)")
            } else {
                FirstOpen.spend(home: FileManager.default.homeDirectoryForCurrentUser)
                self.journal.line("HINT    first open: shown")
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + FirstOpenLine.gone) { [weak self] in
            guard let self, let line = self.firstOpenLayer else { return }
            line.removeFromSuperlayer()
            self.firstOpenLayer = nil
        }
    }
}
