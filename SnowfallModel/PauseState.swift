// Why the snow isn't running, and what that means for the app: shared with the tests.

/// One reason to stop the snow. Any one of them stops it; it runs again only when none is left.
enum PauseReason: String, CaseIterable, Sendable {
    /// The user turned the snow off from the menu or Settings.
    case turnedOff
    case screensAsleep, sessionInactive, screenLocked
    case lowPower, battery
}

/// What the app does about its pause reasons.
enum RunState: Equatable, Sendable {
    /// Animating and polling.
    case running
    /// Nobody can see the snow, or power is short: frames and polling stop, the
    /// overlays stay up, and the snow stays where it is.
    case paused
    /// Turned off by the user: as paused, and the overlays are hidden too.
    case off

    init(reasons: Set<PauseReason>) {
        if reasons.contains(.turnedOff) { self = .off }
        else if reasons.isEmpty { self = .running }
        else { self = .paused }
    }

    /// Frames and polling stop in both states that aren't running.
    var isStopped: Bool { self != .running }
}

extension PauseReason {
    /// Why the snow is paused, for the menu. Nil for `.turnedOff`: the menu's on/off item already says so.
    var explanation: String? {
        switch self {
        case .turnedOff: nil
        case .lowPower: "Low Power Mode"
        case .battery: "on battery power"
        case .screenLocked: "screen locked"
        case .screensAsleep: "screens asleep"
        case .sessionInactive: "switched to another user"
        }
    }
}

/// The menu's status line while the snow is paused, or nil when it's running or turned off.
/// Names every reason, the ones you can act on first, e.g. "Paused: on battery power, Low Power Mode".
func pauseStatus(reasons: Set<PauseReason>) -> String? {
    guard RunState(reasons: reasons) == .paused else { return nil }
    let order: [PauseReason] = [.battery, .lowPower, .screenLocked, .screensAsleep, .sessionInactive]
    let text = order.filter(reasons.contains).compactMap(\.explanation)
    return text.isEmpty ? nil : "Paused: " + text.joined(separator: ", ")
}

/// The on/off switch in UserDefaults; on when it was never set.
enum SnowSwitch {
    static let key = "snowOn"
    static func read(_ value: Any?) -> Bool { value as? Bool ?? true }
}
