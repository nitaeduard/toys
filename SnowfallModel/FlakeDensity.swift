// How many flakes to keep falling, so the snow looks the same whatever the screens.

import CoreGraphics

/// The snow was tuned with 350 flakes over the built-in display (1512 x 982 pt) next to
/// two 2560 x 1440 pt monitors: a 6632 x 1440 pt desktop.
let referenceFlakeCount = 350
let referenceDesktopArea: CGFloat = 6632 * 1440
/// Upper limit, so a wall of monitors doesn't cost too much per frame.
let maxFlakeCount = 2000

/// Flakes for a desktop of this size (the bounding box of all screens, which is where
/// flakes are spread), at the reference density. With a fixed count, unplugging the
/// external monitors packed all the flakes onto the one small screen (6x as dense),
/// so it snowed much harder and the piles grew several times faster.
/// `multiplier` scales the density (the snow amount setting, day and night); the
/// result is still capped at `maxFlakeCount`.
func flakeCount(forDesktop size: CGSize, multiplier: CGFloat = 1) -> Int {
    let area = max(0, size.width) * max(0, size.height)
    let m = multiplier.isFinite ? max(0, multiplier) : 1
    let count = (CGFloat(referenceFlakeCount) * m * area / referenceDesktopArea).rounded()
    return min(maxFlakeCount, Int(count))
}
