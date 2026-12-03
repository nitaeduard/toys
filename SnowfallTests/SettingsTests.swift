import CoreGraphics
import Foundation
import Testing

/// The settings: defaults, clamping, storage, and how they feed the snow.
struct SettingsTests {
    @Test func defaultsKeepTodaysSnow() {
        let s = SnowSettings()
        #expect(s.amount == .normal)
        #expect(s.iceEnabled && s.iceSpeed == 1)
        #expect(s.iceRate == .normal)
        #expect(s.shakeOnFocus)
        #expect(!s.pauseOnBattery)
        #expect(s.helpers == Set(Helper.allCases))
        #expect(s.helpersComeOnTheirOwn)
        #expect(s.daytime == .fixedHours)
        #expect(s.dayStartHour < s.dayEndHour)
    }

    @Test func emptyStoreGivesTheDefaults() {
        #expect(SnowSettings(read: { _ in nil }) == SnowSettings())
    }

    @Test func roundTripsThroughStorage() {
        var s = SnowSettings()
        s.amount = .blizzard
        s.iceEnabled = false
        s.iceSpeed = 2.5
        s.thaw = false
        s.dayNightSnowfall = true
        s.daytime = .sun
        s.dayStartHour = 6
        s.dayEndHour = 21
        s.helpers = [.penguin, .reindeer]
        s.helpersComeOnTheirOwn = false
        s.shakeOnFocus = false
        s.pauseOnBattery = true
        var store: [String: Any] = [:]
        s.write { store[$0] = $1 }
        #expect(SnowSettings(read: { store[$0] }) == s)
    }

    @Test func noHelpersIsKeptAsNone() {
        var s = SnowSettings()
        s.helpers = []
        var store: [String: Any] = [:]
        s.write { store[$0] = $1 }
        #expect(SnowSettings(read: { store[$0] }).helpers.isEmpty)
    }

    @Test func badStoredValuesFallBackOrAreClamped() {
        let store: [String: Any] = [
            "settings.amount": "hurricane",          // unknown → default
            "settings.ice": "yes",                   // wrong type → default
            "settings.iceSpeed": 50.0,               // too fast → clamped
            "settings.dayStartHour": 30,             // → 23
            "settings.dayEndHour": 3,                // before the start → start + 1
            "settings.helpers": ["elf", "dragon"],   // unknown helper dropped
        ]
        let s = SnowSettings(read: { store[$0] })
        #expect(s.amount == .normal)
        #expect(s.iceEnabled)
        #expect(s.iceSpeed == SnowSettings.iceSpeedRange.upperBound)
        #expect(s.dayStartHour == 23 && s.dayEndHour == 24)
        #expect(s.helpers == [.elf])
    }

    @Test func clampingFixesNonsense() {
        var s = SnowSettings()
        s.iceSpeed = .nan
        s.dayStartHour = -4
        s.dayEndHour = 0
        let c = s.clamped()
        #expect(c.iceSpeed == 1)
        #expect(c.dayStartHour == 0 && c.dayEndHour == 1)
    }

    @Test func iceOffMeansNoIceRate() {
        var s = SnowSettings()
        s.iceEnabled = false
        #expect(s.iceRate == nil)
    }

    @Test func fasterIceStartsSoonerAndFreezesQuicker() {
        let fast = IceRate(speed: 2), slow = IceRate(speed: 0.5)
        #expect(fast.start == Pile.iceStart / 2 && fast.timeConstant == Pile.iceTimeConstant / 2)
        #expect(slow.start == Pile.iceStart * 2)
        #expect(IceRate(speed: 100) == IceRate(speed: 4))
    }

    // MARK: Snow amount

    @Test func amountsGrowFromLightToBlizzard() {
        let m = SnowAmount.allCases.map(\.multiplier)
        #expect(m == m.sorted())
        #expect(SnowAmount.normal.multiplier == 1)
    }

    @Test func amountScalesTheFlakeCount() {
        let desk = CGSize(width: 6632, height: 1440)
        #expect(flakeCount(forDesktop: desk, multiplier: SnowAmount.normal.multiplier) == 350)
        #expect(flakeCount(forDesktop: desk, multiplier: 2) == 700)
        #expect(flakeCount(forDesktop: desk, multiplier: 0.4) == 140)
        #expect(flakeCount(forDesktop: desk, multiplier: 0) == 0)
        #expect(flakeCount(forDesktop: desk, multiplier: -1) == 0)
        #expect(flakeCount(forDesktop: desk, multiplier: .nan) == 350)
    }

    @Test func blizzardIsStillCapped() {
        let huge = CGSize(width: 12000, height: 3000)
        #expect(flakeCount(forDesktop: huge, multiplier: SnowAmount.blizzard.multiplier) == maxFlakeCount)
    }

    // MARK: Helpers

    @Test func pickHelperChoosesOnlyEnabledOnes() {
        #expect(pickHelper(from: []) == nil)
        #expect(pickHelper(from: [.penguin]) == .penguin)
        for _ in 0..<100 {
            let h = pickHelper(from: [.elf, .reindeer])
            #expect(h == .elf || h == .reindeer)
        }
    }

    @Test func pickHelperCoversAllOfThem() {
        let all = Set(Helper.allCases)
        let n = Double(Helper.allCases.count)
        let picked = (0..<Helper.allCases.count).compactMap { i in pickHelper(from: all) { (Double(i) + 0.5) / n } }
        #expect(Set(picked) == all)
        #expect(pickHelper(from: all) { 0.999999 } == Helper.allCases.last)
    }

    @Test func everyHelperHasATitleAndCrossesInSeconds() {
        for h in Helper.allCases {
            #expect(!h.title.isEmpty)
            #expect(h.passTime >= 3 && h.passTime <= 20)
            #expect(h.reach > 0)
        }
    }
}
