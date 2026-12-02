import Foundation

// The temperature outside (P-997-1). Off until she turns it on in Settings and types her spot as a
// latitude and longitude. When on, the host asks Open-Meteo (no key, no account) for the current
// temperature at that spot rounded to one decimal of a degree (about ten kilometres), never more often
// than every fifteen minutes — counted across launches, because the coordinator turns the show on and
// off many times a night. The request carries the rounded latitude and longitude, a fixed language and
// the bare name "Ambient", and nothing else about her or the Mac: not a place name, not her languages,
// not even her unit (the answer comes in °C and is turned into °F here). Like any request, it comes from
// her internet address. Everything in this file is pure: the request, the parsing, the wording, when to
// ask and what to show. The one thing that touches the network is the host's fetcher
// (Sources/Ambient/WeatherService.swift).

public enum TemperatureUnit: String, Codable, Sendable, CaseIterable {
    case fahrenheit, celsius

    public var symbol: String { self == .fahrenheit ? "°F" : "°C" }
}

public struct Coordinates: Equatable, Sendable {
    public var latitude: Double
    public var longitude: Double

    public init?(latitude: Double, longitude: Double) {
        guard latitude.isFinite, longitude.isFinite, abs(latitude) <= 90, abs(longitude) <= 180 else { return nil }
        self.latitude = latitude
        self.longitude = longitude
    }

    /// One decimal of a degree: all that ever leaves the Mac.
    public var rounded: Coordinates {
        Coordinates(latitude: (latitude * 10).rounded() / 10, longitude: (longitude * 10).rounded() / 10)!
    }

    /// "40.7, -74.0"
    public var text: String { String(format: "%.1f, %.1f", rounded.latitude, rounded.longitude) }

    /// Coordinates typed by hand: "40.7, -74.0", "40.7 -74", "40.7N 74.0W", "40.7° N, 74° W". nil for
    /// anything else.
    public static func parse(_ typed: String) -> Coordinates? {
        var text = typed.uppercased()
        for (from, to) in [("°", " "), (",", " "), (";", " "), ("−", "-")] { text = text.replacingOccurrences(of: from, with: to) }
        let number = #"([+-]?\d+(?:\.\d+)?)\s*([NSEW])?"#
        guard let pattern = try? NSRegularExpression(pattern: "^\\s*\(number)\\s+\(number)\\s*$"),
              let m = pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        func group(_ i: Int) -> String? { Range(m.range(at: i), in: text).map { String(text[$0]) } }
        guard let a = group(1).flatMap(Double.init), let b = group(3).flatMap(Double.init) else { return nil }
        func signed(_ value: Double, _ hemisphere: String?) -> Double {
            switch hemisphere {
            case "S", "W": -abs(value)
            case "N", "E": abs(value)
            default: value
            }
        }
        var lat = (a, group(2)), lon = (b, group(4))
        // "74W 40.7N": the hemispheres say which is which.
        if lat.1 == "E" || lat.1 == "W" || lon.1 == "N" || lon.1 == "S" { swap(&lat, &lon) }
        if lat.1 == "E" || lat.1 == "W" || lon.1 == "N" || lon.1 == "S" { return nil }
        return Coordinates(latitude: signed(lat.0, lat.1), longitude: signed(lon.0, lon.1))
    }
}

public enum OpenMeteo {
    /// The one request: the current temperature at a rounded spot. Nothing else rides along.
    public static func forecastURL(_ place: Coordinates) -> URL {
        let p = place.rounded
        var c = URLComponents()
        c.scheme = "https"
        c.host = "api.open-meteo.com"
        c.path = "/v1/forecast"
        c.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.1f", p.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.1f", p.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m"),
        ]
        return c.url!
    }

    /// The language the request names, always: left to itself URLSession would send the Mac's own
    /// preferred languages as Accept-Language.
    public static let acceptLanguage = "en"
    /// What the request calls itself: the bare name, no version, no system.
    public static let userAgent = "Ambient"

    /// The one request, whole, as Ambient builds it: `forecastURL`, a GET with no body, cookies off, and
    /// exactly two headers of its own — a fixed language and its bare name — so her languages do not ride
    /// along (pinned: `WeatherTests.theRequestNamesAFixedLanguageAndItsBareNameAndNothingElse`). What
    /// URLSession adds as it sends the request is the system's, and nothing here pins it.
    public static func request(_ place: Coordinates) -> URLRequest {
        var r = URLRequest(url: forecastURL(place))
        r.httpMethod = "GET"
        r.httpShouldHandleCookies = false
        r.setValue(acceptLanguage, forHTTPHeaderField: "Accept-Language")
        r.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        return r
    }

    /// `{"current": {"temperature_2m": 12.4}}` → 12.4 °C. Open-Meteo answers in °C unless asked
    /// otherwise; an answer whose `current_units` says °F is turned back to °C. nil for anything else
    /// (an error body, nonsense, a temperature no weather has).
    public static func celsius(from data: Data) -> Double? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let current = root["current"] as? [String: Any],
              let value = current["temperature_2m"] as? NSNumber,
              CFGetTypeID(value) != CFBooleanGetTypeID() else { return nil }
        let unit = (root["current_units"] as? [String: Any])?["temperature_2m"] as? String
        var c = value.doubleValue
        if unit == "°F" { c = (c - 32) * 5 / 9 }
        guard c.isFinite, c > -100, c < 70 else { return nil }
        return c
    }

    /// "54°F" / "12°C": whole degrees, never "-0".
    public static func text(celsius: Double, unit: TemperatureUnit) -> String {
        let degrees = unit == .fahrenheit ? celsius * 9 / 5 + 32 : celsius
        let whole = Int(degrees.rounded())
        return "\(whole)\(unit.symbol)"
    }
}

/// Her weather choices, as the settings pane edits them. They live in their own small file beside her
/// config (the config is the engine's struct, written whole), and start off: until she turns this on,
/// nothing leaves the Mac.
public struct WeatherSettings: Codable, Equatable, Sendable {
    public var enabled = false
    /// What the field shows: a spot as it is used ("40.7, -73.9"), or what she typed when it is not one.
    public var place = ""
    /// The spot the temperature is asked for, already rounded; nil while what she typed is not a
    /// latitude and longitude.
    public var latitude: Double?
    public var longitude: Double?
    public var unit: TemperatureUnit = .fahrenheit

    public init(unit: TemperatureUnit = .fahrenheit) { self.unit = unit }

    enum CodingKeys: String, CodingKey { case enabled, place, latitude, longitude, unit }

    /// Anything missing or wrong keeps its default, so a damaged file reads as "off". Unknown keys are
    /// ignored. The spot is always what the typed place says (rounded), so the two can never disagree.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = (try? c.decodeIfPresent(Bool.self, forKey: .enabled)) ?? false
        unit = (try? c.decodeIfPresent(TemperatureUnit.self, forKey: .unit)) ?? .fahrenheit
        setPlace((try? c.decodeIfPresent(String.self, forKey: .place)) ?? "")
    }

    public var coordinates: Coordinates? {
        guard let latitude, let longitude else { return nil }
        return Coordinates(latitude: latitude, longitude: longitude)
    }

    /// What she typed becomes the spot when it reads as a latitude and longitude, rounded at once — and
    /// the field then shows the rounded spot, so nothing finer is ever kept. Anything else is kept as
    /// typed, leaves no spot, and nothing is asked.
    public mutating func setPlace(_ typed: String) {
        let spot = Coordinates.parse(typed)?.rounded
        place = spot?.text ?? typed
        latitude = spot?.latitude
        longitude = spot?.longitude
    }

    /// Beside her config: `~/Library/Application Support/Ambient/weather.json`.
    public static var fileURL: URL {
        AmbientConfig.userConfigURL.deletingLastPathComponent().appendingPathComponent("weather.json")
    }

    /// A missing or unreadable file is the defaults: off.
    public static func load(from url: URL = WeatherSettings.fileURL, defaultUnit: TemperatureUnit = .fahrenheit) -> WeatherSettings {
        guard let data = try? Data(contentsOf: url),
              let s = try? JSONDecoder().decode(WeatherSettings.self, from: data) else { return WeatherSettings(unit: defaultUnit) }
        return s
    }

    public func save(to url: URL = WeatherSettings.fileURL) throws {
        try writeJSON(self, to: url)
    }
}

/// One answer: the temperature at a spot, and when.
public struct WeatherReading: Codable, Equatable, Sendable {
    public var celsius: Double
    public var at: Date
    public var latitude: Double
    public var longitude: Double

    public init(celsius: Double, at: Date, spot: Coordinates) {
        self.celsius = celsius
        self.at = at
        latitude = spot.rounded.latitude
        longitude = spot.rounded.longitude
    }

    public func isFor(_ spot: Coordinates?) -> Bool {
        guard let spot = spot?.rounded else { return false }
        return spot.latitude == latitude && spot.longitude == longitude
    }
}

/// What the fetcher remembers between asks: when it last asked and the last answer. Kept in its own
/// file beside her settings so the fifteen-minute rule and the last reading survive a relaunch.
public struct WeatherMemory: Codable, Equatable, Sendable {
    public var askedAt: Date?
    public var reading: WeatherReading?

    public init(askedAt: Date? = nil, reading: WeatherReading? = nil) {
        self.askedAt = askedAt
        self.reading = reading
    }

    /// `~/Library/Application Support/Ambient/weather-reading.json`.
    public static var fileURL: URL {
        AmbientConfig.userConfigURL.deletingLastPathComponent().appendingPathComponent("weather-reading.json")
    }

    /// A missing or damaged file is no memory: the next ask may go at once.
    public static func load(from url: URL = WeatherMemory.fileURL) -> WeatherMemory {
        guard let data = try? Data(contentsOf: url) else { return WeatherMemory() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(WeatherMemory.self, from: data)) ?? WeatherMemory()
    }

    public func save(to url: URL = WeatherMemory.fileURL) throws {
        try writeJSON(self, to: url)
    }
}

/// When to ask, what the scenes are shown, and the pane's one line.
public enum WeatherRule {
    /// Never more often than this, whether the last ask worked or not.
    public static let interval = 15.0 * 60
    /// An answer older than this is no longer the temperature outside: the scenes show the time alone.
    public static let staleAfter = 90.0 * 60

    /// May the fetcher ask now? Only while she has it on with a spot, and only fifteen minutes after
    /// the last ask (a clock set backwards must not silence it for good).
    public static func mayAsk(_ settings: WeatherSettings, _ memory: WeatherMemory, now: Date) -> Bool {
        guard settings.enabled, settings.coordinates != nil else { return false }
        guard let asked = memory.askedAt else { return true }
        let since = now.timeIntervalSince(asked)
        return since >= interval || since < 0
    }

    /// Seconds until the next ask may go (0 = now).
    public static func secondsUntilNextAsk(_ memory: WeatherMemory, now: Date) -> Double {
        guard let asked = memory.askedAt else { return 0 }
        let since = now.timeIntervalSince(asked)
        return since < 0 ? 0 : max(0, interval - since)
    }

    /// What `AmbientEnvironment.temperatureText` should say: the last answer, in her unit, while she
    /// has weather on, the answer is for the spot she chose, and it is fresh. Else nil (time alone).
    public static func shown(_ settings: WeatherSettings, _ memory: WeatherMemory, now: Date) -> String? {
        guard settings.enabled, let reading = memory.reading, reading.isFor(settings.coordinates) else { return nil }
        let age = now.timeIntervalSince(reading.at)
        guard age >= 0, age < staleAfter else { return nil }
        return OpenMeteo.text(celsius: reading.celsius, unit: settings.unit)
    }

    /// The pane's one calm line under the weather choices.
    public static func status(_ settings: WeatherSettings, _ memory: WeatherMemory, asking: Bool, now: Date) -> String {
        guard settings.enabled else { return "Off. Nothing leaves this Mac." }
        let typed = settings.place.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let spot = settings.coordinates else {
            return typed.isEmpty ? "Type a latitude and longitude, like 40.7, -74.0."
                : "That doesn't read as a latitude and longitude. Try something like 40.7, -74.0."
        }
        if let text = shown(settings, memory, now: now) { return "\(text) at \(spot.text)." }
        if asking || mayAsk(settings, memory, now: now) { return "Asking for the temperature at \(spot.text)…" }
        let minutes = max(1, Int((secondsUntilNextAsk(memory, now: now) / 60).rounded(.up)))
        return "No reading yet. Ambient asks again in about \(minutes) minute\(minutes == 1 ? "" : "s")."
    }
}

private func writeJSON<T: Encodable>(_ value: T, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    encoder.dateEncodingStrategy = .iso8601
    var data = try encoder.encode(value)
    data.append(0x0A)
    try data.write(to: url, options: .atomic)
}
