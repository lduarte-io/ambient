// The web build's stand-in for Foundation (VX-1099). The scenes use very little of Foundation — a date, a
// fixed-offset zone, the hour cycle, a lock, one string replace and libc's maths — and linking the real
// one costs the WebAssembly module tens of megabytes (ICU). `Web/build.sh` compiles Ambient's sources
// with `import Foundation` read as `import AmbientShim`, so this file is everything the web build knows
// of Foundation: what is here is exactly what the carried scenes need, with Foundation's names and
// meaning (a `Date` is seconds from 2001-01-01 UTC, as Foundation's is), and nothing else.
//
// The module is single-threaded (WASI preview 1 has no threads), so the lock locks nothing.

#if os(WASI)
@_exported import WASILibc
#else
@_exported import Darwin
#endif

public typealias TimeInterval = Double

// MARK: Date

public struct Date: Comparable, Hashable, Sendable {
    /// Seconds between 1970-01-01 and 2001-01-01, UTC (Foundation's constant).
    public static let timeIntervalBetween1970AndReferenceDate: TimeInterval = 978_307_200

    public var timeIntervalSinceReferenceDate: TimeInterval

    public init(timeIntervalSinceReferenceDate t: TimeInterval) { timeIntervalSinceReferenceDate = t }

    public init(timeIntervalSince1970 t: TimeInterval) {
        timeIntervalSinceReferenceDate = t - Date.timeIntervalBetween1970AndReferenceDate
    }

    /// Now, by the machine's clock (WASI's realtime clock: the page's `Date.now()`).
    public init() {
        var tv = timeval()
        gettimeofday(&tv, nil)
        self.init(timeIntervalSince1970: Double(tv.tv_sec) + Double(tv.tv_usec) / 1_000_000)
    }

    public var timeIntervalSince1970: TimeInterval {
        timeIntervalSinceReferenceDate + Date.timeIntervalBetween1970AndReferenceDate
    }

    public func addingTimeInterval(_ t: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: timeIntervalSinceReferenceDate + t)
    }

    public func timeIntervalSince(_ other: Date) -> TimeInterval {
        timeIntervalSinceReferenceDate - other.timeIntervalSinceReferenceDate
    }

    public static func < (a: Date, b: Date) -> Bool { a.timeIntervalSinceReferenceDate < b.timeIntervalSinceReferenceDate }
    public static func + (a: Date, t: TimeInterval) -> Date { a.addingTimeInterval(t) }
    public static func - (a: Date, t: TimeInterval) -> Date { a.addingTimeInterval(-t) }
    public static func - (a: Date, b: Date) -> TimeInterval { a.timeIntervalSince(b) }
}

// MARK: TimeZone

/// A zone at a fixed offset from UTC (all the page knows of the visitor's zone; the engine sets it).
public struct TimeZone: Hashable, Sendable {
    private let offset: Int

    /// Like Foundation's: nil beyond ±18 hours.
    public init?(secondsFromGMT seconds: Int) {
        guard abs(seconds) <= 18 * 3600 else { return nil }
        offset = seconds
    }

    public static let gmt = TimeZone(secondsFromGMT: 0)!

    /// The machine's zone: UTC. The page's own reaches the scenes through `AmbientEnvironment.timeZone`,
    /// which the web glue sets for every call.
    public static var current: TimeZone { gmt }

    public func secondsFromGMT(for date: Date = Date()) -> Int { offset }

    /// A fixed-offset zone keeps no summer time.
    public func daylightSavingTimeOffset(for date: Date = Date()) -> TimeInterval { 0 }
}

// MARK: Locale

public struct Locale: Sendable {
    public enum HourCycle: Sendable, Hashable {
        case zeroToEleven, oneToTwelve, zeroToTwentyThree, oneToTwentyFour
    }

    public let hourCycle: HourCycle

    /// 12-hour, the page's default until the engine says the visitor's (`AmbientEnvironment` carries it).
    public static var current: Locale { Locale(hourCycle: .oneToTwelve) }
}

// MARK: NSLock

public final class NSLock: @unchecked Sendable {
    public init() {}
    public func lock() {}
    public func unlock() {}
    public func withLock<R>(_ body: () throws -> R) rethrows -> R { try body() }
}

// MARK: String

extension StringProtocol {
    /// Every occurrence of `target` replaced by `replacement` (non-overlapping, left to right, by
    /// Unicode scalars — enough for the scene titles, the one use).
    public func replacingOccurrences<T: StringProtocol, R: StringProtocol>(of target: T, with replacement: R) -> String {
        let s = Array(String(self).unicodeScalars), t = Array(String(target).unicodeScalars)
        guard !t.isEmpty, s.count >= t.count else { return String(self) }
        var out = String.UnicodeScalarView()
        var i = 0
        while i < s.count {
            if i + t.count <= s.count, Array(s[i..<(i + t.count)]) == t {
                out.append(contentsOf: String(replacement).unicodeScalars)
                i += t.count
            } else {
                out.append(s[i])
                i += 1
            }
        }
        return String(out)
    }
}
