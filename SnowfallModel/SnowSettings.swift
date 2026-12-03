// The user's settings as plain values, shared with the tests: defaults, clamping,
// and reading/writing them as UserDefaults-style key/value pairs.

import CoreGraphics
import Foundation

/// How hard it snows, relative to the tuned density.
enum SnowAmount: String, CaseIterable, Sendable {
    case light, normal, heavy, blizzard

    var multiplier: CGFloat {
        switch self {
        case .light: 0.4
        case .normal: 1
        case .heavy: 2
        case .blizzard: 3.5
        }
    }

    var title: String { rawValue.capitalized }
}

/// What counts as daytime, for the thaw and for day/night snowfall.
enum DaytimeSource: String, CaseIterable, Sendable {
    case fixedHours, sun

    var title: String {
        switch self {
        case .fixedHours: "Fixed hours"
        case .sun: "Sunrise to sunset"
        }
    }
}

/// The characters that come to clear the snow off the bottom of a screen.
enum Helper: String, CaseIterable, Sendable {
    case elf, snowplough, penguin, snowblower, reindeer, snowmanBuilder

    var title: String {
        switch self {
        case .elf: "Elf with a shovel"
        case .snowplough: "Snowplough"
        case .penguin: "Penguin"
        case .snowblower: "Kid with a snowblower"
        case .reindeer: "Reindeer"
        case .snowmanBuilder: "Snowman builder"
        }
    }

    /// Seconds for one pass across a screen, whatever its width.
    var passTime: CGFloat {
        switch self {
        case .elf, .snowblower: 10
        case .snowplough: 9
        case .penguin: 5
        case .reindeer: 7
        case .snowmanBuilder: 12
        }
    }

    /// How far in front of its feet (or wheels) it clears the snow, in points.
    var reach: CGFloat {
        switch self {
        case .elf: 22
        case .snowplough: 30
        case .penguin: 14
        case .snowblower: 22
        case .reindeer: 18
        case .snowmanBuilder: 14
        }
    }
}

/// Picks the helper for the next visit: one of the enabled ones, at random.
func pickHelper(from enabled: Set<Helper>, random: () -> Double = { .random(in: 0..<1) }) -> Helper? {
    let list = Helper.allCases.filter(enabled.contains)
    guard !list.isEmpty else { return nil }
    return list[min(list.count - 1, Int(random() * Double(list.count)))]
}

struct SnowSettings: Equatable, Sendable {
    var amount = SnowAmount.normal
    var iceEnabled = true
    /// How fast snow packs into ice and icicles grow, relative to the default.
    var iceSpeed: Double = 1
    var thaw = true
    var dayNightSnowfall = false
    var daytime = DaytimeSource.fixedHours
    /// Daytime for `.fixedHours`, whole local hours: start 0...23, end start+1...24.
    var dayStartHour = 8
    var dayEndHour = 18
    var helpers: Set<Helper> = Set(Helper.allCases)
    var helpersComeOnTheirOwn = true
    var shakeOnFocus = true
    var pauseOnBattery = false

    static let iceSpeedRange: ClosedRange<Double> = 0.25...4

    init() {}

    /// Values kept in range: an out-of-range or hand-edited default can't break the snow.
    func clamped() -> SnowSettings {
        var s = self
        s.iceSpeed = s.iceSpeed.isFinite
            ? min(Self.iceSpeedRange.upperBound, max(Self.iceSpeedRange.lowerBound, s.iceSpeed)) : 1
        s.dayStartHour = min(23, max(0, s.dayStartHour))
        s.dayEndHour = min(24, max(s.dayStartHour + 1, s.dayEndHour))
        return s
    }

    /// Ice growth, or nil when ice is off.
    var iceRate: IceRate? { iceEnabled ? IceRate(speed: iceSpeed) : nil }

    // MARK: Storage

    private enum Key {
        static let amount = "settings.amount", iceEnabled = "settings.ice", iceSpeed = "settings.iceSpeed"
        static let thaw = "settings.thaw", dayNight = "settings.dayNightSnowfall"
        static let daytime = "settings.daytime", dayStart = "settings.dayStartHour", dayEnd = "settings.dayEndHour"
        static let helpers = "settings.helpers", helpersAuto = "settings.helpersComeOnTheirOwn"
        static let shake = "settings.shakeOnFocus", battery = "settings.pauseOnBattery"
    }

    /// Reads stored values; anything missing or of the wrong type keeps its default.
    init(read: (String) -> Any?) {
        self.init()
        if let v = (read(Key.amount) as? String).flatMap(SnowAmount.init) { amount = v }
        if let v = read(Key.iceEnabled) as? Bool { iceEnabled = v }
        if let v = read(Key.iceSpeed) as? Double { iceSpeed = v }
        if let v = read(Key.thaw) as? Bool { thaw = v }
        if let v = read(Key.dayNight) as? Bool { dayNightSnowfall = v }
        if let v = (read(Key.daytime) as? String).flatMap(DaytimeSource.init) { daytime = v }
        if let v = read(Key.dayStart) as? Int { dayStartHour = v }
        if let v = read(Key.dayEnd) as? Int { dayEndHour = v }
        if let v = read(Key.helpers) as? [String] { helpers = Set(v.compactMap(Helper.init)) }
        if let v = read(Key.helpersAuto) as? Bool { helpersComeOnTheirOwn = v }
        if let v = read(Key.shake) as? Bool { shakeOnFocus = v }
        if let v = read(Key.battery) as? Bool { pauseOnBattery = v }
        self = clamped()
    }

    func write(_ set: (String, Any) -> Void) {
        set(Key.amount, amount.rawValue)
        set(Key.iceEnabled, iceEnabled)
        set(Key.iceSpeed, iceSpeed)
        set(Key.thaw, thaw)
        set(Key.dayNight, dayNightSnowfall)
        set(Key.daytime, daytime.rawValue)
        set(Key.dayStart, dayStartHour)
        set(Key.dayEnd, dayEndHour)
        set(Key.helpers, Helper.allCases.filter(helpers.contains).map(\.rawValue))
        set(Key.helpersAuto, helpersComeOnTheirOwn)
        set(Key.shake, shakeOnFocus)
        set(Key.battery, pauseOnBattery)
    }
}
