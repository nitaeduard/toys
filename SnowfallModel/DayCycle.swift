// Day and night: when it's daytime (fixed hours, or sunrise to sunset), how warm it
// is for the thaw, and how hard it snows. Shared with the tests.

import CoreGraphics
import Foundation

/// Daytime in local hours since midnight, start < end (end may pass 24).
struct DayWindow: Equatable, Sendable {
    var start: Double
    var end: Double
}

/// Melting speed of loose snow at the warmest time of day, points per second
/// (about 1 pt a minute: a full window pile is gone in a quarter of an hour).
let peakThawRate: CGFloat = 1.2 / 60
/// Ice melts this much slower than loose snow.
let iceThawFactor: CGFloat = 0.35

/// Hours since local midnight.
func localHour(of date: Date, in timeZone: TimeZone) -> Double {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    let c = cal.dateComponents([.hour, .minute, .second], from: date)
    return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60 + Double(c.second ?? 0) / 3600
}

/// `hour` moved into [start, start + 24) so it compares against a window that may pass midnight.
private func unwrap(_ hour: Double, after start: Double) -> Double {
    var h = hour
    while h < start { h += 24 }
    while h >= start + 24 { h -= 24 }
    return h
}

/// 0 at night, 1 by day, easing in and out over `ramp` hours around sunrise and sunset.
func daylight(atHour hour: Double, window: DayWindow?, ramp: Double = 0.5) -> Double {
    guard let w = window, w.end > w.start else { return 0 }
    if w.end - w.start >= 24 { return 1 }
    // Distance into the day from the nearer edge, negative at night.
    let h = unwrap(hour, after: w.start - 12)
    let inside = min(h - w.start, w.end - h)
    let x = min(1, max(0, (inside + ramp / 2) / ramp))
    return x * x * (3 - 2 * x)   // smoothstep
}

/// How warm it is for the thaw, 0...1: nothing at night, rising to its peak in the
/// middle of the day and falling again towards evening.
func warmth(atHour hour: Double, window: DayWindow?) -> Double {
    guard let w = window, w.end > w.start else { return 0 }
    if w.end - w.start >= 24 { return 1 }
    let h = unwrap(hour, after: w.start - 12)
    guard h > w.start, h < w.end else { return 0 }
    return sin(.pi * (h - w.start) / (w.end - w.start))
}

/// Snowfall relative to the chosen amount: heavier at night, lighter by day.
func snowfallFactor(daylight: Double) -> CGFloat {
    CGFloat(1.3 - 0.7 * min(1, max(0, daylight)))
}

// MARK: Sunrise and sunset

/// The sun on a given day at a given place.
enum SunDay: Equatable, Sendable {
    case window(DayWindow)
    case polarDay     // the sun doesn't set
    case polarNight   // the sun doesn't rise

    var daytime: DayWindow? {
        switch self {
        case .window(let w): w
        case .polarDay: DayWindow(start: 0, end: 24)
        case .polarNight: nil
        }
    }
}

/// Sunrise and sunset in local hours (the "Almanac for Computers" algorithm, accurate
/// to a few minutes, plenty to decide when snow melts).
func sunDay(on date: Date, latitude: Double, longitude: Double, timeZone: TimeZone) -> SunDay {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    let n = Double(cal.ordinality(of: .day, in: .year, for: date) ?? 1)
    let rad = Double.pi / 180
    let lngHour = longitude / 15
    let zenith = 90.833   // the sun's upper edge on the horizon, with refraction

    enum Event { case time(Double), never(rises: Bool) }
    func event(rising: Bool) -> Event {
        let t = n + ((rising ? 6 : 18) - lngHour) / 24
        let m = 0.9856 * t - 3.289                                       // mean anomaly
        var l = m + 1.916 * sin(m * rad) + 0.020 * sin(2 * m * rad) + 282.634   // true longitude
        l = l.truncatingRemainder(dividingBy: 360); if l < 0 { l += 360 }
        var ra = atan(0.91764 * tan(l * rad)) / rad                      // right ascension
        ra = ra.truncatingRemainder(dividingBy: 360); if ra < 0 { ra += 360 }
        ra += (floor(l / 90) - floor(ra / 90)) * 90                      // same quadrant as l
        ra /= 15
        let sinDec = 0.39782 * sin(l * rad)
        let cosDec = cos(asin(sinDec))
        let cosH = (cos(zenith * rad) - sinDec * sin(latitude * rad)) / (cosDec * cos(latitude * rad))
        if cosH > 1 { return .never(rises: false) }
        if cosH < -1 { return .never(rises: true) }
        let hAngle = (rising ? 360 - acos(cosH) / rad : acos(cosH) / rad) / 15
        let localMean = hAngle + ra - 0.06571 * t - 6.622
        var ut = (localMean - lngHour).truncatingRemainder(dividingBy: 24)
        if ut < 0 { ut += 24 }
        return .time(ut)
    }

    let offset = Double(timeZone.secondsFromGMT(for: date)) / 3600
    switch (event(rising: true), event(rising: false)) {
    case (.time(let rise), .time(let set)):
        var start = (rise + offset).truncatingRemainder(dividingBy: 24); if start < 0 { start += 24 }
        var end = (set + offset).truncatingRemainder(dividingBy: 24); if end < 0 { end += 24 }
        if end <= start { end += 24 }
        return .window(DayWindow(start: start, end: end))
    case (.never(let rises), _), (_, .never(let rises)):
        return rises ? .polarDay : .polarNight
    }
}
