import AmbientKit
import Foundation

/// The one part of Ambient that touches the network (P-997-1), and only while she has weather turned
/// on with a spot: the temperature at that rounded spot, asked for at most every fifteen minutes (the
/// last ask is remembered on disk, so relaunching never asks sooner). What to ask, how to read the
/// answer, when to ask again and what to show are AmbientKit's pure rules (WeatherRule); this only
/// carries them out and tells the scenes through `AmbientEnvironment.shared.temperatureText`.
@MainActor
final class WeatherService {
    private(set) var settings: WeatherSettings
    private(set) var memory: WeatherMemory
    private(set) var asking = false
    /// The pane listens while it is open.
    var onChange: ((WeatherService) -> Void)?

    private let settingsFile: URL
    private let memoryFile: URL
    private let journal: Journal
    /// Bumped whenever the question changes or the show ends, so an answer to an older question is
    /// dropped.
    private var generation = 0
    private var stopped = false
    private lazy var session: URLSession = {
        let c = URLSessionConfiguration.ephemeral // no cookies, no cache, nothing kept
        c.timeoutIntervalForRequest = 15
        c.timeoutIntervalForResource = 20
        c.waitsForConnectivity = false
        c.httpCookieStorage = nil
        c.urlCache = nil
        // The headers are the request's own (OpenMeteo.request): a fixed language and the bare name.
        return URLSession(configuration: c)
    }()

    init(settingsFile: URL, memoryFile: URL, journal: Journal) {
        self.settingsFile = settingsFile
        self.memoryFile = memoryFile
        self.journal = journal
        let usesFahrenheit = Locale.current.measurementSystem == .us
        settings = WeatherSettings.load(from: settingsFile, defaultUnit: usesFahrenheit ? .fahrenheit : .celsius)
        memory = WeatherMemory.load(from: memoryFile)
    }

    /// The pane's one line.
    var status: String { WeatherRule.status(settings, memory, asking: asking, now: Date()) }

    /// Her choices changed in the pane: keep them and show at once what is true now (a unit change
    /// needs no new request). A changed spot, or weather turned off, drops a question in flight; a new
    /// one goes only when the fifteen-minute rule allows.
    func adopt(_ new: WeatherSettings) {
        guard new != settings else { return }
        let questionChanged = new.enabled != settings.enabled || new.coordinates != settings.coordinates
        settings = new
        do {
            try settings.save(to: settingsFile)
        } catch {
            journal.line("WEATHER could not save \(settingsFile.path) (\(error.localizedDescription))")
        }
        if questionChanged {
            generation += 1
            asking = false
            journal.line(settings.enabled ? "WEATHER on" : "WEATHER off")
        }
        tick()
    }

    /// The show is ending: nothing more is asked, and nothing in flight is heard.
    func stop() {
        stopped = true
        generation += 1
        if asking { session.invalidateAndCancel() }
        asking = false
        AmbientEnvironment.shared.temperatureText = nil
    }

    /// Called every half minute while the show is up, and whenever her choices change.
    func tick(now: Date = Date()) {
        guard !stopped else { return }
        publish(now: now)
        guard !asking, WeatherRule.mayAsk(settings, memory, now: now), let spot = settings.coordinates else {
            onChange?(self)
            return
        }
        ask(spot, now: now)
    }

    private func ask(_ spot: Coordinates, now: Date) {
        memory.askedAt = now
        remember()
        asking = true
        onChange?(self)
        let request = OpenMeteo.request(spot)
        let mine = generation
        Task { @MainActor in
            let celsius = (try? await session.data(for: request)).flatMap { OpenMeteo.celsius(from: $0.0) }
            guard mine == generation, !stopped else { return }
            asking = false
            if let celsius {
                memory.reading = WeatherReading(celsius: celsius, at: Date(), spot: spot)
                remember()
                journal.line("WEATHER \(OpenMeteo.text(celsius: celsius, unit: settings.unit)) at \(spot.text)")
            } else {
                journal.line("WEATHER no answer from Open-Meteo")
            }
            publish(now: Date())
            onChange?(self)
        }
    }

    private func publish(now: Date) {
        AmbientEnvironment.shared.temperatureText = WeatherRule.shown(settings, memory, now: now)
    }

    private func remember() {
        do {
            try memory.save(to: memoryFile)
        } catch {
            journal.line("WEATHER could not save \(memoryFile.path) (\(error.localizedDescription))")
        }
    }
}
