import Foundation

// The billboard: an LED board on a roof that tells the time and, when the host knows it, the
// temperature outside — and between times runs its little ads. Every showing of the time lands a few
// pixels from the last and alternates with the temperature (or the date) and with the ads, and the
// board scrolls from one panel to the next, so nothing bright holds one place for long.

/// What the board has to say, worked out when the minute or the temperature changes (not per frame).
struct CityBoardText: Equatable {
    var time = "12:00", ampm: String? = nil, date = "", greeting = "", temperature: String? = nil

    init() {}

    init(clock: CityClock, twelveHour: Bool, temperature: String?) {
        (time, ampm) = CityBillboard.timeText(clock, twelveHour: twelveHour)
        date = CityBillboard.dateText(clock)
        greeting = CityBillboard.greeting(clock)
        self.temperature = temperature
    }
}

struct CityBillboard {
    enum Panel: Equatable { case time, temperature, date, ad(Int) }

    static let adCount = 7
    static let timeSeconds = 6.0, secondSeconds = 4.5, adSeconds = 8.0, scrollSeconds = 0.45

    /// The running order: the time, then the temperature (or the date), then an ad; round again.
    var slot = 0
    var slotAge = 0.0
    var adCursor = 0
    var ads: [Int]
    /// Where this showing's text sits, nudged afresh each time.
    var jitter = (x: 0, y: 0)
    var lastJitter = (x: 0, y: 0)
    var colour = 0
    var lastColour = 0
    /// The city's season (0 spring … 3 winter) and whether the winter lights are up: the ads follow them.
    var season = 2
    var festive = false

    init(rng: inout SplitMix64) {
        var order = Array(0..<CityBillboard.adCount)
        for i in stride(from: order.count - 1, to: 0, by: -1) { order.swapAt(i, rng.int(0, i)) }
        ads = order
        slot = rng.int(3, 5)
        slotAge = rng.range(0, 3)
        jitter = (rng.int(-12, 12), rng.int(-3, 3))
    }

    func panel(hasTemperature: Bool) -> Panel { panel(at: slot, adCursor: adCursor, hasTemperature: hasTemperature) }

    private func panel(at slot: Int, adCursor: Int, hasTemperature: Bool) -> Panel {
        switch ((slot % 3) + 3) % 3 {
        case 0: return .time
        case 1: return hasTemperature ? .temperature : .date
        default: return .ad(ads[((adCursor % ads.count) + ads.count) % ads.count])
        }
    }

    func duration(of p: Panel) -> Double {
        switch p {
        case .time: return CityBillboard.timeSeconds
        case .temperature, .date: return CityBillboard.secondSeconds
        case .ad: return CityBillboard.adSeconds
        }
    }

    mutating func update(_ dt: Double, hasTemperature: Bool, rng: inout SplitMix64) {
        slotAge += dt
        if slotAge >= duration(of: panel(hasTemperature: hasTemperature)) { advance(&rng) }
    }

    /// On to the next panel (a click on the board does this too).
    mutating func advance(_ rng: inout SplitMix64) {
        if slot % 3 == 2 { adCursor += 1 }
        slot += 1
        slotAge = 0
        lastJitter = jitter
        // Never the same place twice running, and wandering across the whole face.
        var j = (rng.int(-12, 12), rng.int(-3, 3))
        if abs(j.0 - lastJitter.x) < 5 { j.0 = j.0 > 0 ? j.0 - 12 : j.0 + 12 }
        jitter = (clamp(j.0, -12, 12), j.1)
        lastColour = colour
        colour = rng.int(0, 3)
    }

    // MARK: Words

    static let months = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    static let days = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]

    /// "4:41" and "PM" on a 12-hour clock, "16:41" and nil on a 24-hour one.
    static func timeText(_ clock: CityClock, twelveHour: Bool) -> (String, String?) {
        let mm = clock.minute < 10 ? "0\(clock.minute)" : "\(clock.minute)"
        if twelveHour {
            let h = clock.hour % 12 == 0 ? 12 : clock.hour % 12
            return ("\(h):\(mm)", clock.hour < 12 ? "AM" : "PM")
        }
        return ("\(clock.hour):\(mm)", nil)
    }

    static func dateText(_ clock: CityClock) -> String {
        "\(days[clock.weekday]) \(months[clock.month - 1]) \(clock.day)"
    }

    static func greeting(_ clock: CityClock) -> String {
        switch clock.hour {
        case 5..<12: return "MORNING"
        case 12..<17: return "AFTERNOON"
        case 17..<22: return "EVENING"
        default: return "NIGHT"
        }
    }

    /// The LED colours: amber, warm white, cyan, rose.
    /// A heart, 9 × 8, bit 0 the leftmost column.
    static let heart: [UInt16] = [0b011000110, 0b111101111, 0b111111111, 0b111111111, 0b011111110, 0b001111100,
                                  0b000111000, 0b000010000]

    static let leds: [RGB] = [RGB(hex: 0xFFB238), RGB(hex: 0xFFF2D8), RGB(hex: 0x58E6FF), RGB(hex: 0xFF6AA8)]
    static let ledDim: [RGB] = [RGB(hex: 0x6A4410), RGB(hex: 0x6A6458), RGB(hex: 0x1A5A6A), RGB(hex: 0x6A2A44)]

    // MARK: Drawing

    /// The panel now on the board, and where its main line sits — the tests read the face against it.
    func mainLine(_ text: CityBoardText, face f: CityRect) -> (text: String, x: Int, y: Int, scale: Int)? {
        let p = panel(hasTemperature: text.temperature != nil)
        let big = CityFont.big
        switch p {
        case .time:
            let t = text.time, ampm = text.ampm
            let w = big.width(of: t, scale: 2) + (ampm != nil ? 3 + big.width(of: ampm!) : 0)
            return (t, f.x + (f.w - w) / 2 + jitter.x, f.y + 5 + jitter.y, 2)
        case .temperature:
            let t = text.temperature ?? ""
            let w = big.width(of: t, scale: 2) + 14
            return (t, f.x + (f.w - w) / 2 + 14 + jitter.x, f.y + 5 + jitter.y, 2)
        case .date, .ad: return nil
        }
    }

    func draw(into c: ColorCanvas, face f: CityRect, text: CityBoardText, weather: CityWeather.Kind, time: Double) {
        let p = panel(hasTemperature: text.temperature != nil)
        // The board's own faint LED grain (it moves with the scroll, a row a step).
        let scrollT = min(1, slotAge / CityBillboard.scrollSeconds)
        let offset = Int(((1 - scrollT) * Double(f.h)).rounded())
        let grain = RGB(hex: 0x16191E)
        var yy = f.y + 1 + ((offset + Int(time * 2)) & 1)
        while yy < f.maxY {
            var xx = f.x + 1 + (yy & 2) / 2
            while xx < f.maxX { c.plot(xx, yy, grain); xx += 2 }
            yy += 2
        }
        if offset > 0 {
            // The previous panel scrolls up and out as this one comes in from below.
            let prev = previous(hasTemperature: text.temperature != nil)
            drawPanel(prev.panel, into: c, face: f, dy: offset - f.h, jitter: lastJitter, colour: prev.colour,
                      text: text, weather: weather, time: time, age: 99)
        }
        drawPanel(p, into: c, face: f, dy: offset, jitter: jitter, colour: colour, text: text, weather: weather,
                  time: time, age: slotAge)
    }

    /// The panel before this one (it scrolls out as this one comes in).
    private func previous(hasTemperature: Bool) -> (panel: Panel, colour: Int) {
        // Leaving an ad moved the cursor on, so the ad just shown is the one before it.
        let cursor = ((slot % 3) + 3) % 3 == 0 ? adCursor - 1 : adCursor
        return (panel(at: slot - 1, adCursor: cursor, hasTemperature: hasTemperature), lastColour)
    }

    private func drawPanel(_ p: Panel, into c: ColorCanvas, face f: CityRect, dy: Int, jitter j: (x: Int, y: Int), colour: Int,
                           text: CityBoardText, weather: CityWeather.Kind, time: Double, age: Double) {
        let big = CityFont.big, small = CityFont.small
        let led = CityBillboard.leds[colour % 4], dim = CityBillboard.ledDim[colour % 4]
        let clip = f
        switch p {
        case .time:
            let t = text.time, ampm = text.ampm
            let w = big.width(of: t, scale: 2) + (ampm != nil ? 3 + big.width(of: ampm!) : 0)
            let x = f.x + (f.w - w) / 2 + j.x, y = f.y + 5 + j.y + dy
            let end = big.draw(t, into: c, x: x, y: y, led, scale: 2, clip: clip)
            if let ampm { big.draw(ampm, into: c, x: end + 3, y: y + 7, led, clip: clip) }
            let d = text.date
            small.draw(d, into: c, x: f.x + (f.w - small.width(of: d)) / 2 - j.x / 2, y: y + 18, dim, clip: clip)
        case .temperature:
            let t = text.temperature ?? ""
            let w = big.width(of: t, scale: 2) + 14
            let x = f.x + (f.w - w) / 2 + j.x, y = f.y + 5 + j.y + dy
            drawWeatherIcon(c, weather: weather, x: x, y: y + 2, led: led, dim: dim, time: time, clip: clip)
            big.draw(t, into: c, x: x + 14, y: y, led, scale: 2, clip: clip)
            let word = CityBillboard.weatherWord(weather)
            small.draw(word, into: c, x: f.x + (f.w - small.width(of: word)) / 2 + j.x / 2, y: y + 18, dim, clip: clip)
        case .date:
            let top = "GOOD", word = text.greeting
            let y = f.y + 4 + j.y / 2 + dy
            big.draw(top, into: c, x: f.x + (f.w - big.width(of: top)) / 2 + j.x, y: y, dim, clip: clip)
            big.draw(word, into: c, x: f.x + (f.w - big.width(of: word)) / 2 - j.x, y: y + 10, led, clip: clip)
            let d = text.date
            small.draw(d, into: c, x: f.x + (f.w - small.width(of: d)) / 2 + j.x / 2, y: y + 21, dim, clip: clip)
        case .ad(let n):
            drawAd(n, into: c, face: f, dy: dy, jitter: j, led: led, dim: dim, time: time, age: age)
        }
    }

    static func weatherWord(_ k: CityWeather.Kind) -> String {
        switch k {
        case .clear: return "CLEAR"
        case .fair: return "FAIR"
        case .cloudy: return "CLOUDY"
        case .rain: return "RAIN"
        case .storm: return "STORMS"
        case .snow: return "SNOW"
        case .fog: return "FOG"
        }
    }

    private func drawWeatherIcon(_ c: ColorCanvas, weather: CityWeather.Kind, x: Int, y: Int, led: RGB, dim: RGB,
                                 time: Double, clip: CityRect) {
        @inline(__always) func p(_ px: Int, _ py: Int, _ col: RGB) { if clip.contains(px, py) { c.plot(px, py, col) } }
        switch weather {
        case .clear, .fair:
            for dy in -2...2 { for dx in -2...2 where dx * dx + dy * dy <= 5 { p(x + 4 + dx, y + 4 + dy, led) } }
            let spin = Int(time * 2) & 1
            for k in 0..<8 where k & 1 == spin {
                let a = Double(k) * .pi / 4
                p(x + 4 + Int((cos(a) * 4.4).rounded()), y + 4 + Int((sin(a) * 4.4).rounded()), led)
            }
            if weather == .fair { for dx in 0..<6 { p(x + 4 + dx, y + 8, dim); p(x + 5 + dx, y + 7, dim) } }
        case .cloudy, .rain, .storm, .snow, .fog:
            for dx in 1..<9 { p(x + dx, y + 5, led); p(x + dx, y + 4, led) }
            for dx in 2..<7 { p(x + dx, y + 3, led) }
            for dx in 3..<6 { p(x + dx, y + 2, led) }
            if weather != .cloudy, weather != .fog {
                let fall = Int(time * 6) % 3
                for k in 0..<3 {
                    let col = weather == .snow ? RGB(hex: 0xF0F4FF) : CityBillboard.leds[2]
                    p(x + 2 + k * 3, y + 7 + (fall + k) % 3, col)
                }
            }
            if weather == .storm, Int(time * 3) % 4 == 0 { p(x + 5, y + 7, led); p(x + 4, y + 8, led); p(x + 5, y + 9, led) }
        }
    }

    /// Each ad is laid out from an origin: centred on the face, then moved by this showing's jitter as
    /// far as its width allows, so no part of it lands in the same place every time.
    private func drawAd(_ n: Int, into c: ColorCanvas, face f: CityRect, dy: Int, jitter j: (x: Int, y: Int),
                        led: RGB, dim: RGB, time: Double, age: Double) {
        let big = CityFont.big, small = CityFont.small
        let clip = f
        @inline(__always) func p(_ px: Int, _ py: Int, _ col: RGB) { if clip.contains(px, py) { c.plot(px, py, col) } }
        let second = CityBillboard.leds[(colour + 1) % 4]
        let widths = [60, 66, 56, 0, 0, 64, 58]
        let cw = n < widths.count ? widths[n] : 60
        let slack = max(0, (f.w - cw) / 2 - 2)
        let ox = f.x + (f.w - cw) / 2 + clamp(j.x, -slack, slack)
        let oy = f.y + dy + j.y
        switch n {
        case 0 where season == 1: // summer's iced tea: a tall glass, ice bobbing, a straw
            let gx = ox + 1, gy = oy + 8
            for yy in 0..<14 {
                p(gx + (yy * 1) / 7, gy + yy, led); p(gx + 9 - (yy * 1) / 7, gy + yy, led)
                if yy > 2 { for xx in (2 + yy / 7)..<(8 - yy / 7) where (xx + yy) & 1 == 0 { p(gx + xx, gy + yy, dim) } }
            }
            for xx in 1..<9 { p(gx + xx, gy + 13, led) }
            for k in 0..<2 {
                let bob = Int((sin(time * 2.2 + Double(k) * 2) * 1).rounded())
                let ix = gx + 2 + k * 3, iy = gy + 4 + k * 3 + bob
                p(ix, iy, second); p(ix + 1, iy, second); p(ix, iy + 1, second); p(ix + 1, iy + 1, second)
            }
            for k in 0..<7 { p(gx + 6 + k / 2, gy + 6 - k, second) }
            big.draw("ICED", into: c, x: ox + 24, y: oy + 7, led, clip: clip)
            big.draw("TEA", into: c, x: ox + 24, y: oy + 17, second, clip: clip)
        case 0: // hot coffee: a cup that steams
            let cx = ox, cy = oy + 12
            for yy in 0..<9 { for xx in 0..<11 where !(yy == 8 && (xx == 0 || xx == 10)) { p(cx + xx, cy + yy, led) } }
            for yy in 2..<6 { p(cx + 12, cy + yy, led); p(cx + 13, cy + 1 + yy / 2, led) }
            for k in 0..<3 {
                for s in 0..<6 {
                    let wob = Int((sin(time * 3 + Double(s) * 0.9 + Double(k) * 2) * 1.2).rounded())
                    if (s + Int(time * 5)) % 3 != 0 { p(cx + 2 + k * 3 + wob, cy - 2 - s, dim) }
                }
            }
            big.draw("HOT", into: c, x: ox + 24, y: oy + 7, led, clip: clip)
            big.draw("COFFEE", into: c, x: ox + 24, y: oy + 17, second, clip: clip)
        case 1: // noodles: a bowl, chopsticks dipping
            let bx = ox, by = oy + 16
            for yy in 0..<7 { for xx in yy..<(18 - yy) { p(bx + xx, by + yy, led) } }
            for xx in 1..<17 { p(bx + xx, by - 1, second) }
            let dip = Int(age * 2) & 1
            for k in 0..<10 { p(bx + 10 + k, by - 3 - k + dip, dim); p(bx + 12 + k, by - 3 - k + dip, dim) }
            big.draw("NOODLES", into: c, x: ox + 25, y: oy + 7, led, clip: clip)
            small.draw("OPEN LATE", into: c, x: ox + 28, y: oy + 19, second, clip: clip)
        case 2: // a marquee that scrolls across
            let text = season == 0 ? "SPRING IS IN THE AIR \u{2665}" : season == 1 ? "SUMMER NIGHTS \u{2665}"
                : season == 3 ? (festive ? "HAPPY HOLIDAYS \u{2665}" : "STAY WARM \u{2665}") : "THE CITY NEVER SLEEPS \u{2665}"
            let w = big.width(of: text, scale: 2)
            let x = f.maxX - Int(age * 26) % (w + f.w)
            big.draw(text, into: c, x: x, y: oy + 10, led, scale: 2, clip: clip)
        case 3: // a sale, the two words in turn, sparkles about
            let word = Int(age / 1.6) & 1 == 0 ? "SALE" : "50%OFF"
            // The season's name over it, small and dim, wandering with the rest.
            let name = season == 0 ? "SPRING" : season == 1 ? "SUMMER" : season == 3 ? "WINTER" : "AUTUMN"
            small.draw(name, into: c, x: f.x + (f.w - small.width(of: name)) / 2 - j.x / 2, y: oy + 3, dim, clip: clip)
            let w = big.width(of: word, scale: 2)
            let s2 = max(0, (f.w - w) / 2 - 2)
            big.draw(word, into: c, x: f.x + (f.w - w) / 2 + clamp(j.x, -s2, s2), y: oy + 10, led, scale: 2, clip: clip)
            for k in 0..<6 {
                let h = CityHash.u32(UInt32(k), UInt32(Int(age * 3)))
                let sx = f.x + 2 + Int(h % UInt32(f.w - 4)), sy = f.y + dy + 2 + Int((h >> 8) % UInt32(f.h - 4))
                p(sx, sy, second); p(sx - 1, sy, dim); p(sx + 1, sy, dim); p(sx, sy - 1, dim); p(sx, sy + 1, dim)
            }
        case 4: // a heart that beats
            let beat = sin(age * 6) > 0.3
            let hx = ox + 8, hy = oy + 9
            let rose = CityBillboard.leds[3]
            for (row, bits) in CityBillboard.heart.enumerated() {
                for col in 0..<9 where bits & (1 << col) != 0 {
                    let px = hx + col * 2, py = hy + row * 2
                    p(px, py, rose); p(px + 1, py, rose); p(px, py + 1, rose); p(px + 1, py + 1, rose)
                }
            }
            if beat { // a ring of dim light round it on the beat
                for (row, bits) in CityBillboard.heart.enumerated() {
                    for col in 0..<9 where bits & (1 << col) != 0 {
                        let left = col == 0 || bits & (1 << (col - 1)) == 0, right = col == 8 || bits & (1 << (col + 1)) == 0
                        if left { p(hx + col * 2 - 1, hy + row * 2, dim); p(hx + col * 2 - 1, hy + row * 2 + 1, dim) }
                        if right { p(hx + col * 2 + 2, hy + row * 2, dim); p(hx + col * 2 + 2, hy + row * 2 + 1, dim) }
                    }
                }
            }
            big.draw("I", into: c, x: ox, y: oy + 13, led, clip: clip)
            big.draw("THIS", into: c, x: ox + 32, y: oy + 7, led, clip: clip)
            big.draw("CITY", into: c, x: ox + 32, y: oy + 17, second, clip: clip)
        case 5: // jazz tonight, a note bobbing
            let bob = Int((sin(age * 4) * 2).rounded())
            let nx = ox, ny = oy + 8 + bob
            for yy in 0..<10 { p(nx + 4, ny + yy, led) }
            for xx in 0..<4 { p(nx + 5 + xx, ny + xx / 2, led) }
            for yy in 0..<3 { for xx in 0..<4 { p(nx + 1 + xx, ny + 9 + yy, led) } }
            big.draw("JAZZ", into: c, x: ox + 18, y: oy + 6, led, scale: 2, clip: clip)
            small.draw(season == 1 ? "IN THE PARK" : "TONIGHT 9PM", into: c, x: ox + 18, y: oy + 23, second, clip: clip)
        default: // a plane across, trailing its banner
            let px = f.x - 30 + Int(age * 18) % (f.w + 60)
            let py = oy + 9
            for xx in 0..<9 { p(px + xx, py + 3, led) }
            for k in 0..<4 { p(px + 3 - k / 2, py + 3 - k, led); p(px + 3 - k / 2, py + 3 + k, led) }
            p(px, py + 2, led); p(px, py + 1, led)
            p(px + 9, py + 3, second)
            small.draw("FLY", into: c, x: ox, y: oy + 18, dim, clip: clip)
            big.draw("SUNAIR", into: c, x: ox + 16, y: oy + 16, led, clip: clip)
        }
    }
}
