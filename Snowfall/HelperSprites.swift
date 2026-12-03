import AppKit

/// Drawing for the helpers (other than the elf, in SnowView.swift), snowmen, the
/// snowball and mound, and melt-water drops. All facing right, in local points
/// (y down) with the feet or wheels at the origin, cached per pose and scale.
extension Sprites {
    /// The sprite for a helper in a pose: 0 and 1 walk, 2 is a special pose
    /// (the penguin sliding, the snowman builder patting the snowman).
    static func helper(_ kind: Helper, pose: Int, scale: CGFloat) -> CharacterSprite {
        if kind == .elf { return elf(pose: pose, scale: scale) }
        let key = (Helper.allCases.firstIndex(of: kind)! * 4 + pose) * 16 + Int(scale * 4) + 10_000
        return cached(key) {
            switch kind {
            case .elf: fatalError()
            case .snowplough: drawPlough(pose: pose, scale: scale)
            case .penguin: drawPenguin(pose: pose, scale: scale)
            case .snowblower: drawSnowblower(pose: pose, scale: scale)
            case .reindeer: drawReindeer(pose: pose, scale: scale)
            case .snowmanBuilder: drawBuilder(pose: pose, scale: scale)
            }
        }
    }

    /// A snowman about 58 pt tall, standing on the origin.
    static func snowman(scale: CGFloat) -> CharacterSprite {
        cached(20_000 + Int(scale * 4)) {
            let p = Pen(CGRect(x: -22, y: -64, width: 48, height: 68), scale: scale)
            let snow = rgb(0.95, 0.97, 1), coal = rgb(0.12, 0.12, 0.14), stick = rgb(0.40, 0.25, 0.12)
            p.line(CGPoint(x: -6, y: -27), CGPoint(x: -19, y: -36), stick, 1.6)
            p.line(CGPoint(x: -15, y: -33), CGPoint(x: -18, y: -40), stick, 1.2)
            p.line(CGPoint(x: 6, y: -27), CGPoint(x: 19, y: -34), stick, 1.6)
            p.line(CGPoint(x: 15, y: -32), CGPoint(x: 20, y: -38), stick, 1.2)
            p.circle(CGPoint(x: 0, y: -10.5), 10.5, snow)
            p.circle(CGPoint(x: 0, y: -27), 7.8, snow)
            p.circle(CGPoint(x: 0, y: -40), 6, snow)
            for y in [-30.0, -25.5, -14, -8] as [CGFloat] { p.circle(CGPoint(x: 0.5, y: y), 1, coal) }
            p.circle(CGPoint(x: -1.6, y: -41.5), 0.9, coal)
            p.circle(CGPoint(x: 2.2, y: -41.5), 0.9, coal)
            p.fill([CGPoint(x: 1, y: -40), CGPoint(x: 10, y: -38.6), CGPoint(x: 1, y: -38)], rgb(0.96, 0.50, 0.12))
            // Scarf and top hat.
            p.roundRect(CGRect(x: -6.5, y: -35.5, width: 13, height: 3), 1.5, rgb(0.80, 0.14, 0.16))
            p.line(CGPoint(x: -4, y: -34), CGPoint(x: -6, y: -27), rgb(0.80, 0.14, 0.16), 2.6)
            p.roundRect(CGRect(x: -7.5, y: -46.5, width: 15, height: 2), 1, coal)
            p.roundRect(CGRect(x: -5, y: -56, width: 10, height: 10), 1, coal)
            p.roundRect(CGRect(x: -5, y: -49, width: 10, height: 1.6), 0, rgb(0.80, 0.14, 0.16))
            return p.sprite()
        }
    }

    /// A snowball of radius 12 resting on the origin (scaled for the snowball and the mound).
    static func snowball(scale: CGFloat) -> CharacterSprite {
        cached(21_000 + Int(scale * 4)) {
            let p = Pen(CGRect(x: -17, y: -29, width: 34, height: 34), scale: scale)
            p.circle(CGPoint(x: 0, y: -12), 12, pileColor)
            return p.sprite()
        }
    }

    /// A drop of melt water for radius `r`, in 0.2 pt steps.
    static func drop(r: CGFloat, scale: CGFloat) -> Sprite {
        let q = Int((r * 5).rounded())
        let key = -(q * 16 + Int(scale * 4)) - 2_000_000
        if let s = cache[key] { return s }
        let rb = CGFloat(q) / 5
        let half = (rb * 2.6 + margin).rounded(.up)
        let ctx = makeContext(for: CGRect(x: -half, y: -half, width: half * 2, height: half * 2), scale: scale)!
        ctx.setShadow(offset: .zero, blur: 1.5 * scale, color: shadowColor)
        ctx.setFillColor(CGColor(srgbRed: 0.72, green: 0.86, blue: 1, alpha: 0.85))
        ctx.move(to: CGPoint(x: 0, y: -rb * 2.4))
        ctx.addQuadCurve(to: CGPoint(x: rb, y: rb * 0.2), control: CGPoint(x: rb * 0.9, y: -rb * 0.9))
        ctx.addArc(center: CGPoint(x: 0, y: rb * 0.2), radius: rb, startAngle: 0, endAngle: .pi, clockwise: false)
        ctx.addQuadCurve(to: CGPoint(x: 0, y: -rb * 2.4), control: CGPoint(x: -rb * 0.9, y: -rb * 0.9))
        ctx.fillPath()
        let s = Sprite(key: key, image: ctx.makeImage()!, size: half * 2, radius: rb)
        cache[key] = s
        return s
    }

    // MARK: Characters

    private static func drawPlough(pose: Int, scale: CGFloat) -> CharacterSprite {
        let p = Pen(CGRect(x: -34, y: -44, width: 82, height: 48), scale: scale)
        let orange = rgb(0.96, 0.55, 0.10), dark = rgb(0.15, 0.15, 0.17), glass = rgb(0.70, 0.86, 0.97)
        let steel = rgb(0.62, 0.67, 0.73), grey = rgb(0.55, 0.57, 0.60)
        // Blade on its arm, angled into the snow.
        p.line(CGPoint(x: 16, y: -11), CGPoint(x: 26, y: -11), grey, 2.4)
        p.fill([CGPoint(x: 25, y: -24), CGPoint(x: 31, y: -25), CGPoint(x: 35, y: 1), CGPoint(x: 27, y: 1)], steel)
        p.line(CGPoint(x: 27, y: -23), CGPoint(x: 31, y: -1), rgb(0.85, 0.88, 0.92), 0.8)
        // Chassis, bonnet and cab.
        p.roundRect(CGRect(x: -28, y: -13, width: 48, height: 6), 2, dark)
        p.roundRect(CGRect(x: 0, y: -21, width: 19, height: 10), 3, orange)
        p.roundRect(CGRect(x: -26, y: -33, width: 27, height: 22), 3, orange)
        p.roundRect(CGRect(x: -6, y: -30, width: 6, height: 9), 1.5, glass)
        p.roundRect(CGRect(x: -22, y: -30, width: 14, height: 9), 1.5, glass)
        p.roundRect(CGRect(x: -26, y: -18, width: 46, height: 2), 1, rgb(0.20, 0.20, 0.22))
        // Flashing beacon on the roof.
        p.roundRect(CGRect(x: -14, y: -37, width: 6, height: 4), 1.5, pose == 0 ? rgb(1, 0.85, 0.2) : rgb(0.85, 0.45, 0.10))
        if pose == 0 { p.circle(CGPoint(x: -11, y: -36), 4.5, CGColor(srgbRed: 1, green: 0.85, blue: 0.2, alpha: 0.35)) }
        // Wheels, with turning hubs.
        for cx in [-17.0, 9] as [CGFloat] {
            p.circle(CGPoint(x: cx, y: -6), 6, dark)
            p.circle(CGPoint(x: cx, y: -6), 2.6, grey)
            let a: CGFloat = pose == 0 ? 0.4 : 1.2
            p.line(CGPoint(x: cx - cos(a) * 4.5, y: -6 - sin(a) * 4.5), CGPoint(x: cx + cos(a) * 4.5, y: -6 + sin(a) * 4.5), grey, 1)
        }
        return p.sprite()
    }

    private static func drawPenguin(pose: Int, scale: CGFloat) -> CharacterSprite {
        let p = Pen(CGRect(x: -28, y: -38, width: 52, height: 42), scale: scale)
        let black = rgb(0.10, 0.11, 0.14), white = rgb(0.97, 0.98, 1), beak = rgb(0.98, 0.62, 0.12)
        if pose == 2 {
            // Sliding on its belly, head up, flippers back.
            p.fill([CGPoint(x: -26, y: -5), CGPoint(x: -21, y: -9), CGPoint(x: -21, y: -2)], beak)
            p.ellipse(CGRect(x: -22, y: -14, width: 34, height: 13), black)
            p.ellipse(CGRect(x: -17, y: -7, width: 29, height: 7), white)
            p.circle(CGPoint(x: 12, y: -12), 6.2, black)
            p.ellipse(CGRect(x: 10, y: -12, width: 6, height: 6), white)
            p.circle(CGPoint(x: 14, y: -13.5), 1, black)
            p.fill([CGPoint(x: 17, y: -13), CGPoint(x: 23, y: -11.5), CGPoint(x: 17, y: -10)], beak)
            p.line(CGPoint(x: -4, y: -11), CGPoint(x: -14, y: -14), black, 3)
            return p.sprite()
        }
        // Waddling upright, tipping side to side.
        p.ctx.rotate(by: pose == 0 ? -0.12 : 0.12)
        for (fx, lift) in [(-4.0, pose == 0 ? 0 : 1.5), (4.0, pose == 0 ? 1.5 : 0)] as [(CGFloat, CGFloat)] {
            p.ellipse(CGRect(x: fx - 3, y: -2.5 - lift, width: 7, height: 3), beak)
        }
        p.ellipse(CGRect(x: -9, y: -31, width: 18, height: 30), black)
        p.ellipse(CGRect(x: -4.5, y: -24, width: 12, height: 22), white)
        p.ellipse(CGRect(x: -1, y: -29, width: 7, height: 6), white)
        p.circle(CGPoint(x: 3, y: -26.5), 1, black)
        p.fill([CGPoint(x: 7, y: -26), CGPoint(x: 13, y: -24.5), CGPoint(x: 7, y: -23)], beak)
        p.ellipse(CGRect(x: -10, y: -20, width: 5, height: 12), black)
        return p.sprite()
    }

    private static func drawSnowblower(pose: Int, scale: CGFloat) -> CharacterSprite {
        let p = Pen(CGRect(x: -16, y: -53, width: 54, height: 57), scale: scale)
        let red = rgb(0.82, 0.16, 0.16), blue = rgb(0.18, 0.36, 0.72), jeans = rgb(0.22, 0.30, 0.48)
        let skin = rgb(0.98, 0.82, 0.68), dark = rgb(0.12, 0.10, 0.10), yellow = rgb(0.98, 0.80, 0.20)
        let grey = rgb(0.55, 0.57, 0.60)
        // Legs and boots.
        let swing: CGFloat = pose == 0 ? 3 : -3
        for (hip, foot) in [(CGFloat(-2.5), -2.5 - swing), (2.5, 2.5 + swing)] {
            p.line(CGPoint(x: hip, y: -13), CGPoint(x: foot, y: -2.5), jeans, 3.4)
            p.ellipse(CGRect(x: foot - 2.5, y: -3.8, width: 6.5, height: 3.8), dark)
        }
        // The snowblower: body, auger housing, wheel, handle and chute pointing up and back.
        p.roundRect(CGRect(x: 12, y: -12, width: 18, height: 10), 3, red)
        p.roundRect(CGRect(x: 26, y: -11, width: 7, height: 11), 2, dark)
        p.circle(CGPoint(x: 17, y: -2.5), 3, dark)
        p.line(CGPoint(x: 20, y: -12), CGPoint(x: 16, y: -24), red, 3.4)
        p.line(CGPoint(x: 16, y: -24), CGPoint(x: 12, y: -25), red, 3.4)
        p.line(CGPoint(x: 13, y: -12), CGPoint(x: 9, y: -21), grey, 1.6)
        // Coat, arm to the handle, head, beanie and scarf.
        p.roundRect(CGRect(x: -6.5, y: -29, width: 13, height: 17), 4, blue)
        p.line(CGPoint(x: 1, y: -25), CGPoint(x: 8.5, y: -20.5), blue, 3.2)
        p.circle(CGPoint(x: 9.5, y: -20.5), 2.1, red)
        p.circle(CGPoint(x: 0.5, y: -34.5), 5.8, skin)
        p.circle(CGPoint(x: 3.4, y: -35), 0.9, dark)
        p.circle(CGPoint(x: 3.7, y: -32.5), 1.2, rgb(0.97, 0.62, 0.60))
        p.ellipse(CGRect(x: -6, y: -46, width: 12.5, height: 9), red)
        p.roundRect(CGRect(x: -6.5, y: -40.8, width: 13.5, height: 2.6), 1.3, rgb(0.97, 0.98, 1))
        p.circle(CGPoint(x: 0, y: -46.5), 2.4, rgb(0.97, 0.98, 1))
        p.roundRect(CGRect(x: -5.5, y: -30, width: 11, height: 2.6), 1.3, yellow)
        p.line(CGPoint(x: -4, y: -29), CGPoint(x: -7.5, y: -22), yellow, 2.4)
        return p.sprite()
    }

    private static func drawReindeer(pose: Int, scale: CGFloat) -> CharacterSprite {
        let p = Pen(CGRect(x: -30, y: -60, width: 66, height: 64), scale: scale)
        let brown = rgb(0.55, 0.36, 0.20), darkBrown = rgb(0.36, 0.23, 0.12), light = rgb(0.86, 0.75, 0.60)
        let antler = rgb(0.80, 0.68, 0.48), dark = rgb(0.12, 0.10, 0.10)
        // Legs at a trot: diagonal pairs swing together.
        let s: CGFloat = pose == 0 ? 4 : -4
        for (hip, swing) in [(-15.0, s), (-9.0, -s), (7.0, -s), (12.0, s)] as [(CGFloat, CGFloat)] {
            p.line(CGPoint(x: hip, y: -18), CGPoint(x: hip + swing, y: -2), darkBrown, 2.6)
            p.ellipse(CGRect(x: hip + swing - 1.8, y: -2.8, width: 3.8, height: 2.8), dark)
        }
        // Body, tail, neck and head.
        p.ellipse(CGRect(x: -20, y: -32, width: 36, height: 17), brown)
        p.ellipse(CGRect(x: -14, y: -22, width: 24, height: 6), light)
        p.ellipse(CGRect(x: -23, y: -31, width: 6, height: 5), rgb(0.97, 0.97, 0.95))
        p.fill([CGPoint(x: 8, y: -29), CGPoint(x: 15, y: -42), CGPoint(x: 21, y: -39), CGPoint(x: 15, y: -24)], brown)
        p.ellipse(CGRect(x: 13, y: -46, width: 14, height: 9), brown)
        p.ellipse(CGRect(x: 22, y: -43.5, width: 8, height: 6), darkBrown)
        p.circle(CGPoint(x: 30, y: -40.5), 2.3, rgb(0.85, 0.12, 0.12))
        p.circle(CGPoint(x: 20, y: -43), 1, dark)
        p.fill([CGPoint(x: 14, y: -45), CGPoint(x: 9, y: -48), CGPoint(x: 13, y: -42)], darkBrown)
        // Antlers.
        p.line(CGPoint(x: 16, y: -46), CGPoint(x: 10, y: -57), antler, 1.6)
        p.line(CGPoint(x: 12.5, y: -52), CGPoint(x: 6, y: -54), antler, 1.3)
        p.line(CGPoint(x: 11, y: -55), CGPoint(x: 14, y: -59), antler, 1.2)
        p.line(CGPoint(x: 19, y: -46), CGPoint(x: 22, y: -57), antler, 1.6)
        p.line(CGPoint(x: 20.5, y: -52), CGPoint(x: 26, y: -55), antler, 1.3)
        // Collar with a bell.
        p.line(CGPoint(x: 11, y: -33), CGPoint(x: 17, y: -30), rgb(0.80, 0.14, 0.16), 2.2)
        p.circle(CGPoint(x: 15, y: -28.5), 1.8, rgb(0.95, 0.75, 0.20))
        return p.sprite()
    }

    private static func drawBuilder(pose: Int, scale: CGFloat) -> CharacterSprite {
        let p = Pen(CGRect(x: -16, y: -50, width: 34, height: 54), scale: scale)
        let green = rgb(0.18, 0.58, 0.40), purple = rgb(0.52, 0.30, 0.70), pants = rgb(0.30, 0.28, 0.36)
        let skin = rgb(0.80, 0.58, 0.42), dark = rgb(0.12, 0.10, 0.10), white = rgb(0.97, 0.98, 1)
        let swing: CGFloat = pose == 0 ? 3 : pose == 1 ? -3 : 0
        for (hip, foot) in [(CGFloat(-2.5), -2.5 - swing), (2.5, 2.5 + swing)] {
            p.line(CGPoint(x: hip, y: -13), CGPoint(x: foot, y: -2.5), pants, 3.4)
            p.ellipse(CGRect(x: foot - 2.5, y: -3.8, width: 6.5, height: 3.8), dark)
        }
        p.roundRect(CGRect(x: -6.5, y: -29, width: 13, height: 17), 4, green)
        // Arms: pushing the snowball forward, or raised to pat the snowman.
        let hand = pose == 2 ? CGPoint(x: 9, y: -33) : CGPoint(x: 11, y: -17)
        p.line(CGPoint(x: 1, y: -25), hand, green, 3.2)
        p.circle(hand, 2.2, purple)
        p.circle(CGPoint(x: 0.5, y: -34.5), 5.8, skin)
        p.circle(CGPoint(x: 3.4, y: -35), 0.9, dark)
        p.fill([CGPoint(x: -6.5, y: -37), CGPoint(x: 0, y: -48), CGPoint(x: 6.5, y: -37)], purple)
        p.roundRect(CGRect(x: -6.8, y: -38.5, width: 13.6, height: 2.8), 1.4, white)
        p.circle(CGPoint(x: 0, y: -48), 2.2, white)
        return p.sprite()
    }

    // MARK: Drawing helpers

    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: 1) }

    private static func cached(_ key: Int, draw: () -> CharacterSprite) -> CharacterSprite {
        if let s = characterCache[key] { return s }
        let s = draw()
        characterCache[key] = s
        return s
    }

    /// A bitmap for `rect` (local points, y down) with shorthand for the shapes.
    struct Pen {
        let ctx: CGContext
        let rect: CGRect
        init(_ rect: CGRect, scale: CGFloat) {
            self.rect = rect
            ctx = makeContext(for: rect, scale: scale)!
        }
        func line(_ a: CGPoint, _ b: CGPoint, _ c: CGColor, _ w: CGFloat) {
            ctx.setStrokeColor(c); ctx.setLineWidth(w); ctx.setLineCap(.round)
            ctx.move(to: a); ctx.addLine(to: b); ctx.strokePath()
        }
        func circle(_ c: CGPoint, _ r: CGFloat, _ color: CGColor) {
            ellipse(CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), color)
        }
        func ellipse(_ r: CGRect, _ color: CGColor) {
            ctx.setFillColor(color); ctx.fillEllipse(in: r)
        }
        func fill(_ pts: [CGPoint], _ color: CGColor) {
            ctx.setFillColor(color); ctx.addLines(between: pts); ctx.closePath(); ctx.fillPath()
        }
        func roundRect(_ r: CGRect, _ radius: CGFloat, _ color: CGColor) {
            ctx.setFillColor(color)
            let rr = min(radius, r.width / 2, r.height / 2)
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: rr, cornerHeight: rr, transform: nil))
            ctx.fillPath()
        }
        func sprite() -> CharacterSprite { CharacterSprite(image: ctx.makeImage()!, rect: rect) }
    }
}
