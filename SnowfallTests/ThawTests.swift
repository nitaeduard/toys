import CoreGraphics
import Testing

/// Ice settings and the daytime thaw on a pile (only the icicles melt).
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

    @Test func thawLeavesTheSnowAlone() {
        let p = pile()
        fill(p)
        p.drape = p.drape.map { _ in 10 }
        for _ in 0..<300 { p.freeze(dt: 2) }
        let h = p.h, drape = p.drape, ice = p.ice, version = p.snowVersion
        for _ in 0..<1000 { p.thaw(dt: 2, rate: peakThawRate) }
        #expect(p.h == h && p.drape == drape && p.ice == ice)
        #expect(p.snowVersion == version)   // nothing to redraw
    }

    @Test func noThawAtNight() {
        let p = pile()
        p.addWater(side: 0, 100)
        let length = p.icicleLength[0]
        p.thaw(dt: 600, rate: 0)
        #expect(p.icicleLength[0] == length)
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

    @Test func dripsComeOnlyFromIcicleTips() {
        let p = pile()
        p.drape = p.drape.map { _ in 6 }
        #expect(p.dripSpots().isEmpty)                  // the overhanging snow doesn't drip
        p.addWater(side: 1, 50)
        let tips = p.icicles().map { CGPoint(x: $0.x + $0.width * 0.1, y: $0.top + $0.length) }
        #expect(!tips.isEmpty)
        #expect(p.dripSpots() == tips)
    }
}
