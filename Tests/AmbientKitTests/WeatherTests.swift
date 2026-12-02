import Foundation
import Testing
@testable import AmbientKit

/// P-997-1, against fixture strings only: nothing here touches the network.
@Suite struct WeatherTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func on(_ place: String = "40.678, -73.944", unit: TemperatureUnit = .fahrenheit) -> WeatherSettings {
        var w = WeatherSettings(unit: unit)
        w.enabled = true
        w.setPlace(place)
        return w
    }

    // MARK: The request

    @Test func theRequestCarriesOnlyARoundedSpot() throws {
        let home = try #require(Coordinates(latitude: 40.678178, longitude: -73.944158))
        let url = OpenMeteo.forecastURL(home)
        #expect(url.absoluteString == "https://api.open-meteo.com/v1/forecast?latitude=40.7&longitude=-73.9&current=temperature_2m")
        let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        #expect(items.map(\.name) == ["latitude", "longitude", "current"]) // not her unit, not a name
    }

    /// Ladder round 1, F12: the request's own headers are fixed, so nothing about her Mac rides along —
    /// left to itself, URLSession names her preferred languages in Accept-Language.
    @Test func theRequestNamesAFixedLanguageAndItsBareNameAndNothingElse() throws {
        let home = try #require(Coordinates(latitude: 40.678178, longitude: -73.944158))
        let request = OpenMeteo.request(home)
        #expect(request.url == OpenMeteo.forecastURL(home))
        #expect(request.httpMethod == "GET")
        #expect(request.allHTTPHeaderFields == ["Accept-Language": "en", "User-Agent": "Ambient"])
        #expect(!request.httpShouldHandleCookies)
        #expect(request.httpBody == nil)
    }

    @Test func roundingKeepsOneDecimal() throws {
        let c = try #require(Coordinates(latitude: -33.8688, longitude: 151.2093))
        #expect(c.rounded == Coordinates(latitude: -33.9, longitude: 151.2))
        #expect(c.text == "-33.9, 151.2")
        #expect(Coordinates(latitude: 91, longitude: 0) == nil)
        #expect(Coordinates(latitude: 0, longitude: .nan) == nil)
        #expect(OpenMeteo.forecastURL(c).absoluteString.contains("latitude=-33.9&longitude=151.2&"))
    }

    @Test(arguments: [
        ("40.7, -74.0", 40.7, -74.0),
        ("40.7 -74", 40.7, -74.0),
        ("  40.7,-74  ", 40.7, -74.0),
        ("40.7N 74.0W", 40.7, -74.0),
        ("40.7° N, 74° W", 40.7, -74.0),
        ("74W 40.7N", 40.7, -74.0),
        ("33.9 S, 151.2 E", -33.9, 151.2),
        ("−33.9, 151.2", -33.9, 151.2),
    ])
    func typedCoordinatesParse(_ typed: String, _ lat: Double, _ lon: Double) throws {
        let c = try #require(Coordinates.parse(typed))
        #expect(abs(c.latitude - lat) < 1e-9)
        #expect(abs(c.longitude - lon) < 1e-9)
    }

    @Test(arguments: ["Brooklyn", "", "40.7", "40.7, -74, 3", "New York 10001", "40.7N 74N", "95, 10", "N 5"])
    func anythingElseIsNoSpot(_ typed: String) {
        #expect(Coordinates.parse(typed) == nil)
        var w = on(typed)
        #expect(w.coordinates == nil)
        #expect(!WeatherRule.mayAsk(w, WeatherMemory(), now: t0)) // a name is never sent anywhere
        w.setPlace("40.7, -74")
        #expect(WeatherRule.mayAsk(w, WeatherMemory(), now: t0))
    }

    // MARK: The answer

    static let forecastC = #"""
    {"latitude":40.710335,"longitude":-73.99307,"generationtime_ms":0.02,"utc_offset_seconds":0,"timezone":"GMT","timezone_abbreviation":"GMT","elevation":32.0,"current_units":{"time":"iso8601","interval":"seconds","temperature_2m":"°C"},"current":{"time":"2026-11-15T20:45","interval":900,"temperature_2m":12.4}}
    """#
    static let forecastF = #"""
    {"current_units":{"temperature_2m":"°F"},"current":{"time":"2026-11-15T20:45","interval":900,"temperature_2m":54.3}}
    """#

    @Test func theAnswerParsesInCelsiusAndReadsInHerUnit() throws {
        let c = try #require(OpenMeteo.celsius(from: Data(Self.forecastC.utf8)))
        #expect(c == 12.4)
        #expect(OpenMeteo.text(celsius: c, unit: .celsius) == "12°C")
        #expect(OpenMeteo.text(celsius: c, unit: .fahrenheit) == "54°F")
        let f = try #require(OpenMeteo.celsius(from: Data(Self.forecastF.utf8)))
        #expect(abs(f - 12.3889) < 1e-3)
        #expect(OpenMeteo.text(celsius: -0.2, unit: .celsius) == "0°C")
        #expect(OpenMeteo.text(celsius: -7.6, unit: .celsius) == "-8°C")
        #expect(OpenMeteo.text(celsius: -40, unit: .fahrenheit) == "-40°F")
        #expect(OpenMeteo.text(celsius: 100, unit: .fahrenheit) == "212°F")
    }

    @Test(arguments: [
        #"{"error":true,"reason":"Latitude must be in range of -90 to 90°. Given: 400.0."}"#,
        #"{"current":{"temperature_2m":"warm"}}"#,
        #"{"current":{"temperature_2m":true}}"#,
        #"{"current":{"temperature_2m":9999}}"#,
        #"{"current":{}}"#,
        "<html>gateway timeout</html>",
        "",
    ])
    func anythingElseIsNoTemperature(_ body: String) {
        #expect(OpenMeteo.celsius(from: Data(body.utf8)) == nil)
    }

    // MARK: When to ask, what to show

    @Test func itAsksOnlyWhileOnWithASpot() {
        var off = on()
        off.enabled = false
        #expect(!WeatherRule.mayAsk(off, WeatherMemory(), now: t0))
        #expect(!WeatherRule.mayAsk(on(""), WeatherMemory(), now: t0))
        #expect(WeatherRule.mayAsk(on(), WeatherMemory(), now: t0))
    }

    @Test func itAsksAtMostEveryFifteenMinutesWhateverChanges() {
        let asked = WeatherMemory(askedAt: t0)
        #expect(!WeatherRule.mayAsk(on(), asked, now: t0 + 14 * 60 + 59)) // a failed ask waits too
        #expect(!WeatherRule.mayAsk(on("51.5, -0.1"), asked, now: t0 + 60)) // a new spot waits its turn
        #expect(!WeatherRule.mayAsk(on(unit: .celsius), asked, now: t0 + 60))
        #expect(WeatherRule.mayAsk(on(), asked, now: t0 + 15 * 60))
        #expect(WeatherRule.secondsUntilNextAsk(asked, now: t0 + 5 * 60) == 10 * 60)
        #expect(WeatherRule.secondsUntilNextAsk(asked, now: t0 + 20 * 60) == 0)
        // A clock set backwards must not silence it for good.
        #expect(WeatherRule.mayAsk(on(), asked, now: t0 - 60))
    }

    @Test func theScenesSeeAFreshAnswerForHerSpotInHerUnit() throws {
        let spot = try #require(Coordinates(latitude: 40.7, longitude: -73.9))
        let memory = WeatherMemory(askedAt: t0, reading: WeatherReading(celsius: 12.4, at: t0, spot: spot))
        #expect(WeatherRule.shown(on(), memory, now: t0 + 60) == "54°F")
        #expect(WeatherRule.shown(on(unit: .celsius), memory, now: t0 + 60) == "12°C") // no request needed
        #expect(WeatherRule.shown(on(), memory, now: t0 + 89 * 60) == "54°F")
        #expect(WeatherRule.shown(on(), memory, now: t0 + 90 * 60) == nil) // stale: the time alone
        #expect(WeatherRule.shown(on(), memory, now: t0 - 60) == nil)
        #expect(WeatherRule.shown(on("51.5, -0.1"), memory, now: t0 + 60) == nil) // another spot's answer
        var off = on()
        off.enabled = false
        #expect(WeatherRule.shown(off, memory, now: t0 + 60) == nil)
    }

    @Test func thePaneSaysWhatIsTrueInOneCalmLine() throws {
        let spot = try #require(Coordinates(latitude: 40.7, longitude: -73.9))
        var off = on()
        off.enabled = false
        #expect(WeatherRule.status(off, WeatherMemory(), asking: false, now: t0) == "Off. Nothing leaves this Mac.")
        #expect(WeatherRule.status(on(""), WeatherMemory(), asking: false, now: t0) == "Type a latitude and longitude, like 40.7, -74.0.")
        #expect(WeatherRule.status(on("Brooklyn"), WeatherMemory(), asking: false, now: t0).hasPrefix("That doesn't read as a latitude"))
        #expect(WeatherRule.status(on(), WeatherMemory(askedAt: t0), asking: true, now: t0) == "Asking for the temperature at 40.7, -73.9…")
        #expect(WeatherRule.status(on(), WeatherMemory(askedAt: t0), asking: false, now: t0 + 3 * 60)
            == "No reading yet. Ambient asks again in about 12 minutes.")
        let read = WeatherMemory(askedAt: t0, reading: WeatherReading(celsius: 12.4, at: t0, spot: spot))
        #expect(WeatherRule.status(on(), read, asking: false, now: t0 + 60) == "54°F at 40.7, -73.9.")
    }

    // MARK: Her files

    @Test func itStartsOffAndAMissingOrDamagedFileIsOff() throws {
        #expect(!WeatherSettings().enabled)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-weather-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("weather.json")
        #expect(WeatherSettings.load(from: file, defaultUnit: .celsius) == WeatherSettings(unit: .celsius))
        try Data("not json".utf8).write(to: file)
        #expect(!WeatherSettings.load(from: file).enabled)
        try Data(#"{"enabled":"yes","unit":"kelvin","latitude":40.7,"longitude":-74,"place":7}"#.utf8).write(to: file)
        let odd = WeatherSettings.load(from: file)
        #expect(!odd.enabled)
        #expect(odd.unit == .fahrenheit)
        #expect(odd.coordinates == nil) // the spot is only ever what the typed place says
        #expect(WeatherMemory.load(from: dir.appendingPathComponent("none.json")) == WeatherMemory())
    }

    @Test func whatSheSetsReadsBackAndOnlyARoundedSpotIsKept() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-weather-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("weather.json")
        let w = on("40.6501, -73.94958", unit: .celsius)
        #expect(w.coordinates == Coordinates(latitude: 40.7, longitude: -73.9))
        try w.save(to: file)
        #expect(w.place == "40.7, -73.9") // the field shows the spot as it is used
        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(text.contains("\"latitude\" : 40.7"))
        #expect(!text.contains("40.65") && !text.contains("73.94")) // nothing finer is kept
        #expect(WeatherSettings.load(from: file) == w)

        let spot = try #require(w.coordinates)
        let memory = WeatherMemory(askedAt: t0, reading: WeatherReading(celsius: 12.4, at: t0 + 2, spot: spot))
        let memoryFile = dir.appendingPathComponent("weather-reading.json")
        try memory.save(to: memoryFile)
        #expect(WeatherMemory.load(from: memoryFile) == memory)
    }
}
