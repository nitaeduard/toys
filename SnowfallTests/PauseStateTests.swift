import Testing

/// How the pause reasons combine, and the stored on/off switch.
struct PauseStateTests {
    @Test func runsWithNoReasons() {
        #expect(RunState(reasons: []) == .running)
        #expect(!RunState.running.isStopped)
    }

    @Test(arguments: PauseReason.allCases.filter { $0 != .turnedOff })
    func anyOtherReasonPauses(_ reason: PauseReason) {
        #expect(RunState(reasons: [reason]) == .paused)
        #expect(RunState.paused.isStopped)
    }

    @Test func turnedOffWinsOverEveryOtherReason() {
        #expect(RunState(reasons: [.turnedOff]) == .off)
        #expect(RunState(reasons: Set(PauseReason.allCases)) == .off)
        #expect(RunState.off.isStopped)
    }

    /// Waking the screens or unlocking while the snow is off must not start it.
    @Test func otherReasonsEndingDontRestartIt() {
        var reasons: Set<PauseReason> = [.turnedOff, .screenLocked, .screensAsleep]
        reasons.remove(.screenLocked)
        reasons.remove(.screensAsleep)
        #expect(RunState(reasons: reasons) == .off)
    }

    /// Turning it back on while the screen is locked only pauses it, overlays up.
    @Test func turningOnWhileLockedPauses() {
        #expect(RunState(reasons: [.screenLocked]) == .paused)
    }

    @Test func statusSaysWhyItsPaused() {
        #expect(pauseStatus(reasons: [.battery]) == "Paused: on battery power")
        #expect(pauseStatus(reasons: [.screensAsleep, .lowPower]) == "Paused: Low Power Mode, screens asleep")
    }

    @Test func noStatusWhenRunningOrOff() {
        #expect(pauseStatus(reasons: []) == nil)
        #expect(pauseStatus(reasons: [.turnedOff, .battery]) == nil)
    }

    @Test(arguments: PauseReason.allCases.filter { $0 != .turnedOff })
    func everyPauseReasonIsExplained(_ reason: PauseReason) {
        #expect(pauseStatus(reasons: [reason]) != nil)
    }

    @Test func switchIsOnUnlessStoredOff() {
        #expect(SnowSwitch.read(nil))
        #expect(SnowSwitch.read(true))
        #expect(!SnowSwitch.read(false))
        #expect(SnowSwitch.read("no"))   // wrong type keeps the default
    }
}
