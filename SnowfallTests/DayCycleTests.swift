import CoreGraphics
import Foundation
import Testing

/// Daytime, warmth for the thaw, day/night snowfall, and sunrise/sunset.
struct DayCycleTests {
    let day = DayWindow(start: 8, end: 18)

    @Test func daylightIsZeroAtNightAndOneByDay() {
        #expect(daylight(atHour: 3, window: day) == 0)
        #expect(daylight(atHour: 23, window: day) == 0)
        #expect(daylight(atHour: 13, window: day) == 1)
        #expect(daylight(atHour: 8, window: day) == 0.5)   // halfway through the ramp at sunrise
        #expect(daylight(atHour: 18, window: day) == 0.5)
        #expect(daylight(atHour: 12, window: nil) == 0)
        #expect(daylight(atHour: 0, window: DayWindow(start: 0, end: 24)) == 1)
    }

    @Test func daylightRampsSmoothly() {
        var last = -1.0
        for k in 0...20 {
            let v = daylight(atHour: 7.5 + Double(k) * 0.05, window: day)
            #expect(v >= last)
            last = v
        }
    }

    @Test func warmthPeaksAtMiddayAndIsZeroAtNight() {
        #expect(warmth(atHour: 13, window: day) == 1)
        #expect(warmth(atHour: 8, window: day) == 0)
        #expect(warmth(atHour: 18, window: day) == 0)
        #expect(warmth(atHour: 2, window: day) == 0)
        #expect(warmth(atHour: 10, window: day) < warmth(atHour: 12, window: day))
        #expect(warmth(atHour: 12, window: nil) == 0)
    }

    @Test func dayWindowsPastMidnightWork() {
        let late = DayWindow(start: 20, end: 26)   // 20:00 to 02:00
        #expect(daylight(atHour: 23, window: late) == 1)
        #expect(daylight(atHour: 1, window: late) == 1)
        #expect(daylight(atHour: 12, window: late) == 0)
        #expect(warmth(atHour: 23, window: late) == 1)
    }

    @Test func snowsHarderAtNight() {
        #expect(snowfallFactor(daylight: 0) > 1)
        #expect(snowfallFactor(daylight: 1) < 1)
        #expect(snowfallFactor(daylight: 5) == snowfallFactor(daylight: 1))
    }

    @Test func localHourFollowsTheTimeZone() {
        let utcNoon = Date(timeIntervalSince1970: 12 * 3600)   // 1 Jan 1970 12:00 UTC
        #expect(localHour(of: utcNoon, in: TimeZone(identifier: "UTC")!) == 12)
        #expect(localHour(of: utcNoon, in: TimeZone(identifier: "Europe/Copenhagen")!) == 13)
    }

    // MARK: Sun

    private func date(_ y: Int, _ m: Int, _ d: Int, _ tz: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }


    @Test func copenhagenMidsummerAndMidwinter() throws {
        let tz = TimeZone(identifier: "Europe/Copenhagen")!
        // Published times: 21 Jun 04:25–21:57 (CEST), 21 Dec 08:37–15:38 (CET).
        let summer = try #require(sunDay(on: date(2026, 6, 21, tz), latitude: 55.676, longitude: 12.568, timeZone: tz).daytime)
        #expect(abs(summer.start - (4 + 25.0 / 60)) < 0.1)
        #expect(abs(summer.end - (21 + 57.0 / 60)) < 0.1)
        let winter = try #require(sunDay(on: date(2026, 12, 21, tz), latitude: 55.676, longitude: 12.568, timeZone: tz).daytime)
        #expect(abs(winter.start - (8 + 37.0 / 60)) < 0.1)
        #expect(abs(winter.end - (15 + 38.0 / 60)) < 0.1)
    }

    @Test func equatorHasTwelveHourDays() throws {
        let tz = TimeZone(identifier: "UTC")!
        let d = try #require(sunDay(on: date(2026, 3, 20, tz), latitude: 0, longitude: 0, timeZone: tz).daytime)
        #expect(abs((d.end - d.start) - 12.1) < 0.2)
        #expect(abs((d.start + d.end) / 2 - 12.1) < 0.2)   // solar noon, with the equation of time
    }

    @Test func farNorthHasPolarDayAndNight() {
        let tz = TimeZone(identifier: "Europe/Oslo")!
        #expect(sunDay(on: date(2026, 6, 21, tz), latitude: 78.2, longitude: 15.6, timeZone: tz) == .polarDay)
        #expect(sunDay(on: date(2026, 12, 21, tz), latitude: 78.2, longitude: 15.6, timeZone: tz) == .polarNight)
        #expect(SunDay.polarNight.daytime == nil)
        #expect(SunDay.polarDay.daytime == DayWindow(start: 0, end: 24))
    }

    @Test func westernHemisphereWorks() throws {
        let tz = TimeZone(identifier: "America/New_York")!
        // 21 Dec, New York: about 07:17–16:32.
        let d = try #require(sunDay(on: date(2026, 12, 21, tz), latitude: 40.71, longitude: -74.0, timeZone: tz).daytime)
        #expect(abs(d.start - (7 + 17.0 / 60)) < 0.1)
        #expect(abs(d.end - (16 + 32.0 / 60)) < 0.1)
    }
}
