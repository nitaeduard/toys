import CoreGraphics
import Testing

/// The number of flakes follows the desktop area, so the snow is equally dense
/// whatever screens are connected.
struct FlakeDensityTests {
    @Test func referenceDesktopKeepsTodaysCount() {
        #expect(flakeCount(forDesktop: CGSize(width: 6632, height: 1440)) == 350)
    }

    @Test func builtInDisplayAloneGetsItsShareOfTheFlakes() {
        // 1512 x 982 is about 15.5 % of the reference desktop.
        #expect(flakeCount(forDesktop: CGSize(width: 1512, height: 982)) == 54)
    }

    @Test func densityIsTheSameForAnySize() {
        let sizes = [CGSize(width: 1512, height: 982), CGSize(width: 1920, height: 1080),
                     CGSize(width: 3432, height: 1080), CGSize(width: 6632, height: 1440)]
        let reference = CGFloat(referenceFlakeCount) / referenceDesktopArea
        for s in sizes {
            let density = CGFloat(flakeCount(forDesktop: s)) / (s.width * s.height)
            #expect(abs(density / reference - 1) < 0.02)
        }
    }

    @Test func noScreensMeansNoFlakes() {
        #expect(flakeCount(forDesktop: .zero) == 0)
        #expect(flakeCount(forDesktop: CGSize(width: -10, height: 500)) == 0)
    }

    @Test func hugeDesktopsAreCapped() {
        #expect(flakeCount(forDesktop: CGSize(width: 30000, height: 5000)) == maxFlakeCount)
    }
}
