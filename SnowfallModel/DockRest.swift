// The Dock's resting frame, for hiding the ground snow behind it: shared with the tests.

import CoreGraphics

/// The frames of the Dock's platters while nothing is magnified.
///
/// While the pointer magnifies the Dock, the Dock's list frame (from Accessibility)
/// widens: measured 990 → 1098 pt, 54 pt past each end, while the platter you see
/// stays put. Hiding the ground snow behind that wider frame made the drifts next to
/// the Dock shrink and grow back as it magnified. The ground is hidden behind the
/// resting frame instead, which only changes when the Dock really changes (apps
/// added or removed, a new Dock size, another screen).
struct DockRest: Equatable, Sendable {
    private(set) var frames: [String: CGRect] = [:]

    /// The Dock is magnified while its items aren't all the same height.
    static func isMagnified(itemHeights: [CGFloat]) -> Bool {
        guard let lo = itemHeights.min(), let hi = itemHeights.max() else { return false }
        return hi - lo > 1
    }

    /// Takes the Dock's current surfaces (key → list frame). Frames seen while it's
    /// magnified are ignored; a Dock that's gone is forgotten.
    mutating func update(_ dock: [String: CGRect], itemHeights: [CGFloat]) {
        frames = frames.filter { dock[$0.key] != nil }
        guard !Self.isMagnified(itemHeights: itemHeights) else { return }
        frames = dock
    }

    /// The frame to hide the ground behind: the resting one, or `live` if none was seen yet.
    func frame(_ key: String, live: CGRect) -> CGRect { frames[key] ?? live }
}

/// What hides the ground snow at the bottom edge `bottom`: the rects in front, with
/// anything reaching down near the bottom (the Dock floats a few points above it,
/// windows may end just short) extended down to it.
func groundOccluders(_ front: [CGRect], bottom: CGFloat) -> [CGRect] {
    front.map { r in
        r.maxY > bottom - 24 && r.minY < bottom
            ? CGRect(x: r.minX, y: r.minY, width: r.width, height: bottom + 1 - r.minY) : r
    }
}
