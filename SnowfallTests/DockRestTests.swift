import CoreGraphics
import Testing

/// The ground snow next to the Dock must not change while the Dock magnifies.
struct DockRestTests {
    // Measured on a 2560 x 1440 screen: the Dock's list frame at rest and while the
    // pointer magnifies it (items grow from 50 to 78 pt high, the list 54 pt each side).
    let rest = CGRect(x: 785, y: 1380, width: 990, height: 50)
    let magnified = CGRect(x: 731, y: 1380, width: 1098, height: 50)
    let restHeights: [CGFloat] = Array(repeating: 50, count: 27)
    let magnifiedHeights: [CGFloat] = Array(repeating: 50, count: 24) + [62, 78, 62]

    @Test func magnifiedWhileItemsDifferInHeight() {
        #expect(!DockRest.isMagnified(itemHeights: restHeights))
        #expect(DockRest.isMagnified(itemHeights: magnifiedHeights))
        #expect(!DockRest.isMagnified(itemHeights: []))
    }

    @Test func keepsTheRestingFrameWhileMagnified() {
        var dock = DockRest()
        dock.update(["dock0": rest], itemHeights: restHeights)
        dock.update(["dock0": magnified], itemHeights: magnifiedHeights)
        #expect(dock.frame("dock0", live: magnified) == rest)
    }

    @Test func followsARealChangeInSize() {
        var dock = DockRest()
        dock.update(["dock0": rest], itemHeights: restHeights)
        let bigger = CGRect(x: 700, y: 1360, width: 1160, height: 70)   // Dock size slider
        dock.update(["dock0": bigger], itemHeights: Array(repeating: 70, count: 27))
        #expect(dock.frame("dock0", live: bigger) == bigger)
    }

    @Test func usesTheLiveFrameUntilItHasSeenOneAtRest() {
        var dock = DockRest()
        dock.update(["dock0": magnified], itemHeights: magnifiedHeights)
        #expect(dock.frame("dock0", live: magnified) == magnified)
    }

    @Test func forgetsADockThatsGone() {
        var dock = DockRest()
        dock.update(["dock0": rest], itemHeights: restHeights)
        dock.update([:], itemHeights: [])
        #expect(dock.frame("dock0", live: magnified) == magnified)
    }

    /// The ground along the bottom of that screen, with snow everywhere.
    private func ground() -> Pile {
        let pile = Pile(Surface(key: "ground0", rect: CGRect(x: 0, y: 1440, width: 2560, height: 40),
                                radius: 0, depth: 56, maxDrape: 0))
        for i in pile.h.indices { pile.h[i] = 20 }
        return pile
    }

    @Test func groundBesideTheDockStaysVisibleWhileItMagnifies() {
        var dock = DockRest()
        dock.update(["dock0": rest], itemHeights: restHeights)
        let atRest = ground()
        atRest.updateVisibility(front: groundOccluders([rest], bottom: 1440)[...])

        dock.update(["dock0": magnified], itemHeights: magnifiedHeights)
        let hovering = ground()
        hovering.updateVisibility(front: groundOccluders([dock.frame("dock0", live: magnified)], bottom: 1440)[...])
        #expect(hovering.visible == atRest.visible)

        // What it did before: the live, magnified frame hid 36 more columns (108 pt).
        let before = ground()
        before.updateVisibility(front: groundOccluders([magnified], bottom: 1440)[...])
        let lost = zip(atRest.visible, before.visible).filter { $0 && !$1 }.count
        #expect(lost == 36)
    }

    @Test func theDockHidesTheGroundBehindIt() {
        let pile = ground()
        pile.updateVisibility(front: groundOccluders([rest], bottom: 1440)[...])
        let middle = Int(rest.midX / bucketW)
        #expect(!pile.visible[middle])
        #expect(pile.visible[Int((rest.minX - 10) / bucketW)])
        #expect(pile.visible[Int((rest.maxX + 10) / bucketW)])
    }
}
