import AppKit

/// One helper crossing the bottom of a screen to clear its ground snow.
struct HelperVisit {
    enum Stage {
        case clearing    // crossing the screen, clearing the snow ahead
        case returning   // the penguin waddling back after its slide
        case building    // the snowman builder turning its snowball into a snowman
        case leaving     // the snowman builder walking off afterwards
    }
    let kind: Helper
    let ground: String   // key of the ground pile it clears
    var x: CGFloat       // feet (or wheels), global x
    var dir: CGFloat     // +1 moving right, -1 left
    var phase: CGFloat = 0   // walk cycle
    var stage = Stage.clearing
    /// Snow pushed along so far (the plough's mound, the snowball), in points of depth summed over columns.
    var load: CGFloat = 0
    var timer: CGFloat = 0

    /// Radius of the snowball the snowman builder rolls.
    static func ballRadius(_ load: CGFloat) -> CGFloat { min(16, 3 + sqrt(max(0, load)) * 0.45) }
    /// Radius of the snow mound in front of the plough's blade.
    static func moundRadius(_ load: CGFloat) -> CGFloat { min(26, 4 + sqrt(max(0, load)) * 0.5) }

    /// Where it clears the snow, relative to x along `dir`.
    var reach: CGFloat {
        kind == .snowmanBuilder ? kind.reach + 2 * Self.ballRadius(load) : kind.reach
    }
}

/// A snowman standing on the ground, left by the snowman builder. It stays until the
/// snow is cleared, melts in the thaw, or is replaced by newer ones.
struct Snowman {
    let ground: String
    let x: CGFloat
    var size: CGFloat    // 1 = about 58 pt tall
    let lean: CGFloat    // radians
}

extension World {
    /// At most this many snowmen per screen; the oldest crumbles when another is built.
    static let snowmenPerGround = 2

    /// Sends a helper to every ground (menu command): one of the checked ones, or
    /// the elf when none are.
    func sendHelpers(only kind: Helper? = nil) {
        let pool = kind.map { [$0] } ?? (enabledHelpers.isEmpty ? [.elf] : enabledHelpers)
        for key in order where key.hasPrefix("ground") { sendHelper(to: key, from: pool) }
    }

    /// Height of the Dock on the screen whose bottom edge is `ground`, or on any
    /// screen if it's elsewhere, or a typical height if it isn't known.
    private func dockHeight(near ground: CGRect) -> CGFloat {
        let docks = axSurfaces.dock.map(\.rect)
        let here = docks.first { $0.minX < ground.maxX && $0.maxX > ground.minX && abs($0.maxY - ground.minY) < 200 }
        return (here ?? docks.first)?.height ?? World.defaultDockHeight
    }

    private func sendHelper(to key: String, from pool: Set<Helper>) {
        guard let pile = piles[key], !helpers.contains(where: { $0.ground == key }),
              let kind = pickHelper(from: pool) else { return }
        let dir: CGFloat = -(lastHelperDir[key] ?? -1)   // alternate sides, first from the left
        lastHelperDir[key] = dir
        let x = dir > 0 ? pile.frame.minX - 40 : pile.frame.maxX + 40
        helpers.append(HelperVisit(kind: kind, ground: key, x: x, dir: dir))
        NSLog("%@", "Helper: \(kind.rawValue) clears \(key)")
    }

    func updateHelpers(dt: CGFloat) {
        helperCheck += dt
        if helperCheck > 1 {
            helperCheck = 0
            snowmen.removeAll { piles[$0.ground] == nil }
            if helpersComeOnTheirOwn, !enabledHelpers.isEmpty {
                for key in order where key.hasPrefix("ground") {
                    guard let pile = piles[key], !helpers.contains(where: { $0.ground == key }) else { continue }
                    // Half the Dock's height, but never more than the ground can hold.
                    let depthLimit = min(dockHeight(near: pile.frame) / 2, World.groundDepth * 0.7)
                    let depth = pile.maxDepth, covered = pile.coveredFraction()
                    if depth > depthLimit || covered > World.elfWidthThreshold {
                        NSLog("%@", "Helper to \(key): deepest \(Int(depth)) pt (limit \(Int(depthLimit))), covered \(Int(covered * 100))%")
                        sendHelper(to: key, from: enabledHelpers)
                    }
                }
            }
        }
        helpers = helpers.compactMap { v in
            guard let pile = piles[v.ground] else { return nil }
            var v = v
            return advance(&v, pile: pile, dt: dt) ? v : nil
        }
        meltSnowmen(dt: dt)
        if clumps.count > 8000 { clumps.removeFirst(clumps.count - 8000) }
    }

    /// Moves a helper on and lets it clear the snow. Returns false once it has left.
    private func advance(_ v: inout HelperVisit, pile: Pile, dt: CGFloat) -> Bool {
        let f = pile.frame
        func gone() -> Bool { v.dir > 0 ? v.x > f.maxX + 50 : v.x < f.minX - 50 }
        v.phase += dt * (v.kind == .reindeer ? 10 : v.kind == .elf ? 8 : 6)
        // From 40 pt off one edge to 50 pt past the other in the helper's pass time.
        let speed = (f.width + 90) / v.kind.passTime

        switch v.stage {
        case .clearing, .leaving:
            let oldBlade = v.x + v.dir * v.reach
            v.x += v.dir * speed * dt
            let newBlade = v.x + v.dir * v.reach
            let cols = pile.columns(from: min(oldBlade, newBlade), to: max(oldBlade, newBlade))
            clear(pile, key: v.ground, columns: cols, by: &v)
            if v.kind == .snowmanBuilder, v.stage == .clearing {
                let ballX = v.x + v.dir * (v.kind.reach + HelperVisit.ballRadius(v.load))
                if v.dir > 0 ? ballX >= f.maxX - 70 : ballX <= f.minX + 70 {
                    v.stage = .building
                    v.timer = 0
                }
            }
            if gone() {
                guard v.kind == .penguin, v.stage == .clearing else { return false }
                v.stage = .returning
                v.dir = -v.dir
            }
        case .returning:
            v.x += v.dir * 110 * dt
            if gone() { return false }
        case .building:
            v.timer += dt
            if v.timer > 2.5 {
                let r = HelperVisit.ballRadius(v.load)
                buildSnowman(on: v.ground, x: v.x + v.dir * (v.kind.reach + r), size: min(1.3, max(0.6, r / 12)))
                v.load = 0
                v.stage = .leaving
            }
        }
        return true
    }

    /// Clears these ground columns the helper's way.
    private func clear(_ pile: Pile, key: String, columns: Range<Int>, by v: inout HelperVisit) {
        let groundY = pile.frame.minY
        for b in columns where pile.h[b] > 0.3 {
            let h = pile.h[b]
            pile.h[b] = 0
            guard pile.visible[b], v.stage == .clearing else { continue }
            let x = pile.frame.minX + (CGFloat(b) + 0.5) * bucketW
            func toss(_ p: CGPoint, _ dx: ClosedRange<CGFloat>, _ dy: ClosedRange<CGFloat>, r: ClosedRange<CGFloat> = 1.8...3.2) {
                clumps.append(Clump(p: p, v: CGVector(dx: .random(in: dx), dy: .random(in: dy)),
                                    r: .random(in: r), from: key, lands: false))
            }
            switch v.kind {
            case .elf:
                // Shovelled back over its shoulder.
                for _ in 0..<min(3, 1 + Int(h / 12)) {
                    let away = -v.dir
                    toss(CGPoint(x: x, y: groundY - h * .random(in: 0.3...1)),
                         away > 0 ? 30...130 : -130 ... -30, -330 ... -160)
                }
            case .snowblower:
                // Blown high out of the chute, which points up and back.
                let chute = CGPoint(x: v.x + v.dir * 16, y: groundY - 24)
                for _ in 0..<min(4, 1 + Int(h / 8)) {
                    toss(chute, v.dir > 0 ? -90 ... -20 : 20...90, -430 ... -280, r: 1.4...2.6)
                }
            case .reindeer:
                // Kicked aside, low, either way.
                for _ in 0..<min(2, 1 + Int(h / 15)) {
                    let side: CGFloat = Bool.random() ? 1 : -1
                    toss(CGPoint(x: x, y: groundY - h * 0.5), side > 0 ? 40...120 : -120 ... -40, -180 ... -80, r: 1.4...2.6)
                }
            case .penguin:
                // A little spray ahead of the sliding belly.
                if CGFloat.random(in: 0..<1) < 0.5 {
                    toss(CGPoint(x: x, y: groundY - h * 0.6), v.dir > 0 ? 20...80 : -80 ... -20, -110 ... -40, r: 1.2...2.2)
                }
            case .snowplough:
                // Pushed ahead into a growing mound; some tumbles off its top.
                v.load += h
                let r = HelperVisit.moundRadius(v.load)
                if r > 12, CGFloat.random(in: 0..<1) < 0.15 {
                    toss(CGPoint(x: v.x + v.dir * (v.kind.reach + r), y: groundY - r * 1.1),
                         v.dir > 0 ? 10...60 : -60 ... -10, -120 ... -40, r: 1.6...3)
                }
            case .snowmanBuilder:
                v.load += h   // rolled into the snowball
            }
        }
    }

    private func buildSnowman(on ground: String, x: CGFloat, size: CGFloat) {
        let here = snowmen.indices.filter { snowmen[$0].ground == ground }
        if here.count >= World.snowmenPerGround, let oldest = here.first {
            crumble(snowmen.remove(at: oldest))
        }
        snowmen.append(Snowman(ground: ground, x: x, size: size, lean: .random(in: -0.06...0.06)))
        NSLog("%@", "Snowman built on \(ground) at x \(Int(x)), size \(String(format: "%.2f", size))")
    }

    /// Snowmen shrink in the thaw and fall apart when they're small.
    private func meltSnowmen(dt: CGFloat) {
        guard thawRate > 0, !snowmen.isEmpty else { return }
        for i in snowmen.indices { snowmen[i].size -= dt * thawRate * 0.05 }
        for s in snowmen where s.size < 0.4 { crumble(s) }
        snowmen.removeAll { $0.size < 0.4 }
    }

    /// A snowman falls apart into lumps.
    private func crumble(_ s: Snowman) {
        guard let pile = piles[s.ground] else { return }
        let height = 58 * s.size
        var y: CGFloat = 0
        while y < height {
            let w = 10 * s.size * (1 - y / height * 0.5)
            clumps.append(Clump(p: CGPoint(x: s.x + .random(in: -w...w), y: pile.frame.minY - y),
                                v: CGVector(dx: .random(in: -40...40), dy: .random(in: -120 ... -20)),
                                r: .random(in: 1.6...3.2), from: s.ground, lands: false))
            y += 2.5
        }
    }
}
