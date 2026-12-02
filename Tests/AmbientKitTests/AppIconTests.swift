import Testing
@testable import AmbientKit

/// The app icon, drawn from code: the shape a Mac icon has, the koi in it, the same pixels every time.
@Suite struct AppIconTests {
    func pixel(_ bytes: [UInt8], _ size: Int, _ x: Int, _ y: Int) -> (r: Int, g: Int, b: Int, a: Int) {
        let o = (y * size + x) * 4
        return (Int(bytes[o]), Int(bytes[o + 1]), Int(bytes[o + 2]), Int(bytes[o + 3]))
    }

    @Test func everyIconsetSizeComesOutWhole() {
        #expect(AppIcon.iconset.count == 10)
        for size in Set(AppIcon.iconset.map(\.size)) where size <= 256 {
            #expect(AppIcon.render(size: size).count == size * size * 4)
        }
    }

    @Test func itIsTheRoundedSquareOfAMacIcon() {
        let size = 256, img = AppIcon.render(size: size)
        #expect(pixel(img, size, 0, 0).a == 0)          // the corners are clear
        #expect(pixel(img, size, size - 1, 0).a == 0)
        #expect(pixel(img, size, 30, 30).a == 0)        // and the rounding, not just the margin
        #expect(pixel(img, size, size / 2, size / 2).a == 255)
        #expect(pixel(img, size, size / 2, 27).a == 255) // the top edge, just inside
        #expect(pixel(img, size, size / 2, 22).a == 0)   // and just outside
        for i in stride(from: 0, to: img.count, by: 4) { // premultiplied: no channel above its alpha
            #expect(img[i] <= img[i + 3] && img[i + 1] <= img[i + 3] && img[i + 2] <= img[i + 3])
        }
    }

    @Test func thereIsAKoiAndARippleInThePond() {
        let pic = AppIcon.picture()
        var colours: Set<UInt32> = []
        for y in 0..<AppIcon.grid {
            for x in 0..<AppIcon.grid {
                let c = pic.color(x, y)
                colours.insert(UInt32(c.r) << 16 | UInt32(c.g) << 8 | UInt32(c.b))
            }
        }
        func has(_ c: RGB) -> Bool { colours.contains(UInt32(c.r) << 16 | UInt32(c.g) << 8 | UInt32(c.b)) }
        #expect(has(AppIcon.red) && has(AppIcon.white) && has(AppIcon.outline)) // a kohaku, outlined
        #expect(has(AppIcon.ring))
        #expect(has(AppIcon.fin))
        #expect(colours.count <= 32) // pixel art: a small palette
        // The koi curls round the ripple's centre, never over it.
        #expect(pic.color(Int(AppIcon.center.x), Int(AppIcon.center.y)) != AppIcon.white)
    }

    @Test func theSamePixelsEveryTime() {
        #expect(AppIcon.render(size: 64) == AppIcon.render(size: 64))
        #expect(AppIcon.render(size: 16) == AppIcon.render(size: 16))
        #expect(AppIcon.render(size: 16).contains { $0 > 0 }) // the smallest still has a picture
    }
}
