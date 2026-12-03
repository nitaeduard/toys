import CoreGraphics
import Testing

/// Ice settings and the daytime thaw on a pile.
struct ThawTests {
    private func pile(depth: CGFloat = 16, maxDrape: CGFloat = 36) -> Pile {
        Pile(Surface(key: "t", rect: CGRect(x: 0, y: 100, width: 300, height: 200),
                     radius: 0, depth: depth, maxDrape: maxDrape))
    }

    private func fill(_ p: Pile, _ amount: CGFloat = 8) {
        p.h = p.h.indices.map { min(p.capH[$0], amount) }
    }

    @Test func noIceFormsWhenIceIsOff() {
        let p = pile()
        fill(p)
        for _ in 0..<600 { p.freeze(dt: 2, rate: nil) }
        #expect(p.ice.allSatisfy { $0 == 0 })
    }

    @Test func turningIceOffRemovesIt() {
        let p = pile()
        fill(p)
        for _ in 0..<300 { p.freeze(dt: 2) }
        #expect(p.ice.contains { $0 > 0 })
        p.freeze(dt: 2, rate: nil)
        #expect(p.ice.allSatisfy { $0 == 0 })
    }

    @Test func fasterIceStartsSooner() {
        let normal = pile(), fast = pile()
        fill(normal); fill(fast)
        var t: CGFloat = 0
        while t < Pile.iceStart * 0.75 {
            normal.freeze(dt: 2); fast.freeze(dt: 2, rate: IceRate(speed: 2)); t += 2
        }
        #expect(normal.ice.allSatisfy { $0 == 0 })
        #expect(fast.ice.contains { $0 > 0 })
    }

    @Test func thawSinksThePileSlowly() {
        let p = pile()
        fill(p)
        let before = p.h.reduce(0, +)
        p.thaw(dt: 60, rate: peakThawRate)            // a minute at midday: about 1 pt
        let after = p.h.reduce(0, +)
        let perColumn = (before - after) / CGFloat(p.h.count)
        #expect(perColumn >= 0.5 && perColumn <= 1.5)
    }

    @Test func thawChangesInCoarseSteps() {
        let p = pile()
        fill(p)
        let version = p.snowVersion
        p.thaw(dt: 2, rate: peakThawRate)              // 0.04 pt: below a step
        #expect(p.snowVersion == version)
    }

    @Test func thawEventuallyClearsEverything() {
        let p = pile()
        fill(p)
        p.drape = p.drape.map { _ in 10 }
        for _ in 0..<1000 { p.thaw(dt: 2, rate: peakThawRate) }
        #expect(p.h.allSatisfy { $0 == 0 })
        #expect(p.drape.allSatisfy { $0 == 0 })
    }

    @Test func iceMeltsSlowerThanSnow() {
        let icy = pile(), loose = pile()
        fill(icy, 6); fill(loose, 6)
        for _ in 0..<2000 { icy.freeze(dt: 2) }           // all ice now
        let iceBefore = icy.h.reduce(0, +), looseBefore = loose.h.reduce(0, +)
        for _ in 0..<60 { icy.thaw(dt: 2, rate: peakThawRate); loose.thaw(dt: 2, rate: peakThawRate) }
        #expect(iceBefore - icy.h.reduce(0, +) < (looseBefore - loose.h.reduce(0, +)) * 0.6)
    }

    @Test func noThawAtNight() {
        let p = pile()
        fill(p)
        let h = p.h
        p.thaw(dt: 600, rate: 0)
        #expect(p.h == h)
    }

    @Test func iciclesShortenAndGo() {
        let p = pile()
        p.addWater(side: 0, 100)
        let start = p.icicleLength[0]
        #expect(start > 5)
        for _ in 0..<120 { p.thaw(dt: 2, rate: peakThawRate) }   // 4 minutes
        #expect(p.icicleLength[0] < start)
        for _ in 0..<5000 { p.thaw(dt: 2, rate: peakThawRate) }
        #expect(p.icicleLength[0] == 0)
        #expect(p.icicles().isEmpty)
    }

    @Test func dripsComeFromDrapeTipsAndIcicles() {
        let p = pile()
        #expect(p.dripSpots().isEmpty)
        p.drape = p.drape.map { _ in 6 }
        let spots = p.dripSpots()
        #expect(!spots.isEmpty)
        #expect(spots.allSatisfy { $0.y == p.frame.minY + 6 })
        p.addWater(side: 1, 50)
        #expect(p.dripSpots().count == spots.count + p.icicles().count)
    }
}
