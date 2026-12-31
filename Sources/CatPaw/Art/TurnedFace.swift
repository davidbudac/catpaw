import CoreGraphics

/// The same head as anywhere else, seen from any side. It is a ball: what is on it goes around with it.
private struct Globe {
    let face: NapFace
    static let radius: CGFloat = 77

    /// Whether something at `x` is on this side, by at least `margin`.
    func shows(_ x: CGFloat, _ margin: CGFloat = 0.02) -> Bool { cos(around(x)) >= margin }

    private func around(_ x: CGFloat) -> CGFloat { asin(Double(min(max(x / Self.radius, -1), 1))) + face.turn }

    /// Around the ball, and then what flesh makes of it.
    func skin(_ p: CGPoint) -> CGPoint {
        let dome = max(1 - (p.x / 76) * (p.x / 76) - (p.y / 61) * (p.y / 61), 0), low = p.y - 24, tip = exp(-(p.x * p.x + low * low) / 400)
        var angle = around(p.x)
        // Never around the corner.
        if cos(angle) < 0 { angle = sin(angle) > 0 ? .pi / 2 : -.pi / 2 }
        let beyond: CGFloat = abs(p.x) > Self.radius ? p.x - (p.x < 0 ? -Self.radius : Self.radius) : 0
        return flesh(CGPoint(x: Self.radius * sin(angle) + tip * 13 * sin(face.turn) + beyond, y: p.y + face.nod * (9 * dome + 3 * tip)))
    }

    /// Cheeks trail, and spread on whatever the chin lies on.
    func flesh(_ p: CGPoint) -> CGPoint {
        let side: CGFloat = p.x < 0 ? -1 : 1, a = (abs(p.x) - 64) / 24, b = (p.y - 26) / 25, c = (p.y - 30) / 26
        let cheek = 0.95 * exp(-a * a - b * b), low = FaceArtist.smooth((p.y - 2) / 56), wide = exp(-c * c), rest = face.rest
        let across = side * cheek * (2 * rest - 1.5 * abs(sin(face.turn))) + cheek * 6 * face.sway
        let up = cheek * (5 * face.flex.smile + 6 * face.flex.cheeks) + rest * 6 * low - 1.2 * face.flex.cheeks * low
        return CGPoint(x: p.x * (1 + 0.045 * rest * wide) + across, y: p.y - up)
    }
}

extension FaceArtist {
    static func turned(_ face: NapFace, coat: Coat, costume: Costume?, at place: CGAffineTransform, _ layers: inout Layers) {
        let globe = Globe(face: face), paint = Paints(coat), palette = paint.palette, fur = paint.fur, line = paint.line
        let toward = cos(face.turn), aside = sin(face.turn), isBack = toward < 0

        // From the side it has a muzzle, with the nose on the end of it. Behind the head it goes over the edge.
        let profile = smooth((abs(aside) - 0.45) / 0.4) * (isBack ? max(0, 1 + toward * 3) : 1), middle = isBack ? 79 - 9 * profile : 58 + 12 * profile
        let snout = profile > 0.02 ? bent(ellipse(aside * middle, 30 + face.nod * 9, 20 * profile, 13 * profile), by: globe.flesh) : nil
        let fluff = bent(fluffyHead, by: globe.flesh), head = snout.map { fluff.union($0) } ?? fluff

        // The far ear first
        let ears = [CGFloat(-1), 1].sorted { -$0 * aside < -$1 * aside }.map { side in (side: side, bend: ear(side, face, toward, aside)) }
        layers.add(at: place) { sketch in
            for ear in ears {
                sketch.bend = ear.bend
                sketch.rim(earShape, line)
            }
            sketch.bend = nil
            sketch.rim(head, line, sag)
            for (side, bend) in ears {
                sketch.bend = bend
                self.ear(side, isAway: toward < -0.05, paint, &sketch)
            }
        }

        layers.fill(head, fur, at: place) { sketch in
            sketch.bend = globe.skin
            func mark(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity) {
                let box = path.boundingBoxOfPath, middle = CGPoint(x: box.midX, y: box.midY).applying(local)
                if globe.shows(middle.x, box.width > 20 ? -0.1 : 0.02) { sketch.add(path, tint, local) }
            }
            func both(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity) {
                for side in [CGFloat(-1), 1] { mark(path, tint, local.concatenating(CGAffineTransform(scaleX: side, y: 1))) }
            }
            if let patches = palette.patches {
                mark(warmPatch, patches.warm)
                mark(darkPatch, patches.dark)
            }
            if let stripe = palette.stripe {
                mark(crownStripe, stripe)
                for path in tabbyStripes { both(path, stripe) }
                if isBack {
                    // Those are on the other side of the ball.
                    var behind = face
                    (behind.turn, behind.nod) = (face.turn + .pi, -face.nod)
                    sketch.bend = Globe(face: behind).skin
                    for (i, y) in [CGFloat(-26), -8, 10].enumerated() {
                        let half = 24 - CGFloat(i) * 4
                        sketch.add(pen(CGPoint(x: -half, y: y), CGPoint(x: 0, y: y + 9), CGPoint(x: half, y: y), 7), stripe)
                    }
                    sketch.bend = globe.skin
                }
            }
            if !isBack {
                if let muzzle = paint.muzzle {
                    // Shadows on black would be too much for white.
                    sketch.bend = globe.flesh
                    sketch.add(headShade, fur.shade)
                    sketch.bend = globe.skin
                    mark(blaze, muzzle)
                } else if let mask = paint.mask {
                    mark(stroke(smudge, 9), mask.faded(to: 0.35))
                    mark(smudge, mask)
                } else {
                    mark(puffs, paint.snout)
                }
            }
            sketch.bend = nil
            if let snout, paint.mask == nil { sketch.add(snout, paint.muzzle ?? paint.snout) }
            sketch.bend = globe.flesh
            sketch.add(headShade, (isBack ? nil : paint.muzzle)?.shade ?? fur.shade)
            sketch.add(headLight, fur.light)
            guard !isBack else { return }
            sketch.bend = globe.skin
            if paint.mask == nil, palette.patches == nil {
                both(browSpot, fur.lightened(by: fur.isDark ? 0.13 : 0.4).faded(to: 0.75), .init(translationX: 0, y: -4 * face.flex.smile))
            }
            for path in cheekHairs { both(path, paint.tick) }
            both(blush, paint.blush(face.flex.smile))
        }

        layers.add(at: place) { sketch in
            for side in [CGFloat(-1), 1] {
                let angle = side * 0.457 + face.turn
                guard cos(angle) > 0.05 else { continue }
                // Seen from the side it is narrow, and still all on the head.
                let wide = cos(angle) / cos(0.457), edge = 79 - 20 * wide
                var middle = globe.skin(CGPoint(x: 34 * side, y: 7))
                middle.x = min(max(middle.x, -edge), edge)
                eye(side, open: side < 0 ? face.leftEye : face.rightEye, gaze: face.gaze, pupil: face.pupil, content: face.flex.content,
                    at: CGAffineTransform(translationX: middle.x, y: middle.y).scaledBy(x: wide, y: 1), paint, &sketch)
            }
            if toward > -0.03 {
                sketch.bend = globe.skin
                mouth(yawn: face.yawn, curl: face.curl, tongue: face.tongue, face.flex, paint, &sketch)
                nose(face.flex, paint, &sketch)
            }
            for (whisker, give) in zip(whiskers, [CGFloat(0.26), 0.33, 0.4]) {
                for side in [CGFloat(-1), 1] {
                    let near = cos(side * 0.92 + face.turn)
                    guard near > 0.1 else { continue }
                    let grown = globe.skin(CGPoint(x: whisker.root.x * side, y: whisker.root.y)), reach = 0.6 + 0.4 * min(near / 0.6, 1.15)
                    let trail = min(max(side * face.flex.whiskers.x - give * face.flex.whiskers.y - 0.07 * face.flex.smile, -0.45), 0.45)
                    sketch.bend = { p in
                        let along = CGPoint(x: (p.x - whisker.root.x) * reach, y: p.y - whisker.root.y)
                        let q = along.applying(CGAffineTransform(rotationAngle: trail * (0.4 + 0.6 * min(max(along.x / 33, 0), 1))))
                        return CGPoint(x: grown.x + q.x * side, y: grown.y + q.y)
                    }
                    sketch.add(whisker.path, paint.whisker)
                }
            }
            // The crown hardly moves when a head turns.
            sketch.bend = nil
            let crown = globe.flesh(CGPoint(x: 0, y: -50 + 3 * face.nod))
            hat(costume, at: CGAffineTransform(translationX: crown.x + 14 * aside, y: crown.y).rotated(by: 0.35 * face.flex.whiskers.x).translatedBy(x: 0, y: 50), &sketch)
        }
    }

    /// It goes around with the head as well, and its tip trails further than its base.
    private static func ear(_ side: CGFloat, _ face: NapFace, _ toward: CGFloat, _ aside: CGFloat) -> Bend {
        let lag = side < 0 ? face.flex.ears.left : face.flex.ears.right, x = 47 * side * toward - 5 * aside
        // Never quite edge-on.
        let turned = side * toward - 0.6 * aside, wide = (turned < 0 ? -1 : 1) * max(abs(turned), 0.32)
        let y = -28 - 3 * face.nod - 19 * (1 - min(1, abs(x) / 47))
        let place = CGAffineTransform(translationX: x, y: y).scaledBy(x: wide, y: 1).rotated(by: (1 - face.ears) * 0.34 + 0.3 * lag)
        let back = 0.9 * lag + 0.5 * max(-face.ears, 0)
        return { p in
            let bend = CGAffineTransform(translationX: -2, y: -16).rotated(by: back * smooth((-p.y - 4) / 44)).translatedBy(x: 2, y: 16)
            return p.applying(bend).applying(place)
        }
    }
}
