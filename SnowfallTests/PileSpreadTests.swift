import CoreGraphics
import Testing

/// Snow landing at one spot should make a heap there, not spread far around it.
struct PileSpreadTests {
    /// A flat surface `width` pt wide holding up to `depth` of snow.
    private func flat(width: CGFloat = 600, depth: CGFloat) -> Pile {
        Pile(Surface(key: "test", rect: CGRect(x: 0, y: 200, width: width, height: 200),
                     radius: 0, depth: depth, maxDrape: 36))
    }

    /// Drops `count` flakes at column `at`, each adding what a flake of radius 1...3.2 adds
    /// (`f.r * 0.35`, in a fixed pseudo-random order). Returns the snow dropped.
    @discardableResult
    private func drop(_ count: Int, on pile: Pile, at i: Int) -> CGFloat {
        var seed: UInt64 = 42, total: CGFloat = 0
        for _ in 0..<count {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let r = 1 + 2.2 * CGFloat(seed >> 33) / CGFloat(1 << 31)
            _ = pile.add(at: i, r * 0.35)
            total += r * 0.35
        }
        return total
    }

    /// The run of columns around `i` with visible snow (> 0.3 pt, what the renderer
    /// draws): its width in points, how many columns it reaches left and right of
    /// `i`, and its peak.
    private func heap(_ pile: Pile, around i: Int) -> (width: CGFloat, left: Int, right: Int, peak: CGFloat) {
        var lo = i, hi = i
        while lo > 0, pile.h[lo - 1] > 0.3 { lo -= 1 }
        while hi < pile.h.count - 1, pile.h[hi + 1] > 0.3 { hi += 1 }
        return (CGFloat(hi - lo + 1) * bucketW, i - lo, hi - i, pile.h[lo...hi].max() ?? 0)
    }

    // Before the fix (snow slid on while a neighbour was 1.2 pt lower, about 22°):
    //   40 flakes on a window:  27 pt wide, 6.3 pt high (4.3x as wide as high)
    //   200 flakes on the ground: 57 pt wide, 15.2 pt high (3.8x)
    // After (2.4 pt, about 39°, in 1 pt grains): 18 pt / 8.6 pt and 45 pt / 19.6 pt (2.3x).
    @Test(arguments: [(16, 40, 18), (56, 200, 45)] as [(CGFloat, Int, CGFloat)])
    func aHeapStaysWhereTheSnowLanded(depth: CGFloat, flakes: Int, maxWidth: CGFloat) {
        let pile = flat(depth: depth)
        let mid = pile.h.count / 2
        let dropped = drop(flakes, on: pile, at: mid)
        let heap = heap(pile, around: mid)
        print("SPREAD depth \(depth) flakes \(flakes): width \(heap.width) pt, peak \(heap.peak) pt")
        #expect(heap.width <= maxWidth)
        #expect(heap.width <= 2.7 * heap.peak, "about 39° sides, not a wide low mound")
        #expect(abs(heap.left - heap.right) <= 1, "it doesn't lean to one side")
        #expect(abs(pile.h.reduce(0, +) - dropped) < 0.001, "no snow lost below the cap")
    }

    @Test func aHeapStillHasGentleSlopes() {
        let pile = flat(depth: 56)
        let mid = pile.h.count / 2
        drop(200, on: pile, at: mid)
        for i in 1..<pile.h.count {
            #expect(abs(pile.h[i] - pile.h[i - 1]) <= Pile.snowSlide + 1.2,
                    "no cliffs: neighbours differ by at most the repose step plus one flake")
        }
    }

    @Test func aBigClumpSettlesAsASmallMound() {
        let pile = flat(depth: 16)
        let mid = pile.h.count / 2
        _ = pile.add(at: mid, clumpSnow(2.6))   // 4.2 pt of snow
        let heap = heap(pile, around: mid)
        #expect(heap.width <= 3 * bucketW)
        #expect(heap.peak < clumpSnow(2.6), "not a one-column spike")
        #expect(abs(pile.h.reduce(0, +) - clumpSnow(2.6)) < 0.001)
    }

    @Test func snowStillSlidesOffGentlyCurvedCorners() {
        // Radius 16: column 3's surface is 1.46 pt above column 2's, less than the
        // repose step on flat snow but enough to slide off the curve.
        let pile = Pile(Surface(key: "test", rect: CGRect(x: 0, y: 200, width: 300, height: 200),
                                radius: 16, depth: 16, maxDrape: 36))
        _ = pile.add(at: 3, 0.5)
        #expect(pile.h[3] == 0)
        #expect(pile.h[0..<3].reduce(0, +) <= 0.5)
    }

    @Test func overflowStillDrapesFromBigClumps() {
        let pile = flat(width: 30, depth: 16)
        for i in pile.h.indices { pile.h[i] = pile.capH[i] }
        _ = pile.add(at: 5, 4)
        #expect(pile.drape.reduce(0, +) > 0)
    }
}
