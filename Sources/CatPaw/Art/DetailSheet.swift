import AppKit

/// `CatPaw study <folder>`: the mockups, side by side.
enum DetailSheet {
    static func render(to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try PreviewRenderer.write(comparison(), to: folder.appending(path: "side-by-side.png"))
        for treatment in Treatment.allCases where treatment != .now {
            try PreviewRenderer.write(closeUp(treatment), to: folder.appending(path: "\(treatment.rawValue).png"))
        }
        try PreviewRenderer.write(coats(), to: folder.appending(path: "coats.png"))
        try PreviewRenderer.write(realSize(), to: folder.appending(path: "real-size.png"))
        time()
    }

    // MARK: What to draw

    private typealias Draw = (Treatment, CGContext, CGPoint, CGFloat) -> Void

    private static func head(_ coat: Coat, _ pose: FacePose, isContent: Bool = false, yawn: CGFloat = 0) -> Draw {
        { t, context, top, scale in
            let transform = CGAffineTransform(rotationAngle: pose.tilt).concatenating(.init(translationX: 0, y: 128)).concatenating(.init(scaleX: scale, y: scale))
                .concatenating(.init(translationX: top.x, y: top.y))
            PawRenderer.draw(DetailArtist.face(t, pose: pose, isContent: isContent, yawn: yawn, coat: coat, transform: transform), in: context, lift: 0.5, scale: scale)
        }
    }

    private static func paw(_ coat: Coat, _ pose: Pose, _ style: PawStyle = .chubby, palmDown: Bool = false) -> Draw {
        { t, context, top, scale in
            let transform = CGAffineTransform(scaleX: scale, y: scale).concatenating(.init(translationX: top.x, y: top.y))
            PawRenderer.draw(DetailArtist.paw(t, pose: pose, coat: coat, style: style, palmDown: palmDown, transform: transform), in: context, lift: pose.lift, scale: scale)
        }
    }

    private static func tail(_ coat: Coat) -> Draw {
        { t, context, top, scale in
            var spine: [(point: CGPoint, heading: Double)] = [], point = CGPoint(x: -82, y: -20)
            for i in 0...30 {
                let s = Double(i) / 30, heading = 0.1 + 1.0 * s + 1.3 * s * s
                spine.append((point, heading))
                point.x += sin(heading) * 5.6
                point.y += cos(heading) * 5.6
            }
            let transform = CGAffineTransform(scaleX: scale, y: scale).concatenating(.init(translationX: top.x, y: top.y))
            PawRenderer.draw(DetailArtist.tail(t, spine: spine, coat: coat, transform: transform), in: context, lift: 0.4, scale: scale)
        }
    }

    private static let curious = FacePose(tilt: 0.07, gaze: CGPoint(x: 0.35, y: 0.3), open: 1.02, pupil: 0.84, ears: 0.8)
    private static let friendly = FacePose(tilt: -0.05, gaze: CGPoint(x: -0.2, y: 0.1), open: 1, pupil: 0.95, ears: 0.6)
    private static let happy = FacePose(tilt: -0.08, open: 0, ears: 0.5)
    private static let yawning = FacePose(tilt: 0.06, open: 0, ears: -0.2)
    private static let grumpy = FacePose(gaze: CGPoint(x: 0.5, y: 0), open: 0.42, pupil: 0.5, ears: -0.7)
    private static let beansUp = Pose(x: 26, y: 142, wrist: 0.3, bow: 0.6, splay: 0.6, lift: 0.7)
    private static let pat = Pose(x: -18, y: 142, wrist: -0.12, bow: -0.5, splay: 0.3, lift: 0.3)

    // MARK: Sheets

    private static func comparison() -> CGImage {
        let rows: [(CGFloat, Draw)] = [(212, head(.ginger, curious)), (212, paw(.ginger, beansUp)), (212, head(.tuxedo, happy, isContent: true)), (212, paw(.tuxedo, pat, palmDown: true)), (112, tail(.ginger))]
        let width: CGFloat = 226, header: CGFloat = 46
        let all = Treatment.allCases
        return PawRenderer.image(size: CGSize(width: width * CGFloat(all.count), height: header + rows.map(\.0).reduce(0, +))) { context in
            for (i, treatment) in all.enumerated() {
                let x = CGFloat(i) * width
                fill(CGRect(x: x, y: 0, width: width, height: header), 1, context)
                text(treatment.title, at: CGPoint(x: x + 16, y: 12), context)
                var y = header
                for (j, (height, draw)) in rows.enumerated() {
                    tile(CGRect(x: x, y: y, width: width, height: height), (i + j).isMultiple(of: 2) ? 0.955 : 0.89, context) { draw(treatment, context, CGPoint(x: $0.midX, y: $0.minY), 1) }
                    y += height
                }
            }
        }
    }

    private static func closeUp(_ treatment: Treatment) -> CGImage {
        let draws: [Draw] = [head(.ginger, curious), paw(.ginger, beansUp), head(.midnight, friendly), head(.calico, yawning, yawn: 1), paw(.marmalade, pat, palmDown: true), tail(.silver)]
        let cell = CGSize(width: 390, height: 372)
        return PawRenderer.image(size: CGSize(width: cell.width * 3, height: cell.height * 2)) { context in
            for (i, draw) in draws.enumerated() {
                let rect = CGRect(x: CGFloat(i % 3) * cell.width, y: CGFloat(i / 3) * cell.height, width: cell.width, height: cell.height)
                tile(rect, i.isMultiple(of: 2) ? 0.955 : 0.89, context) { draw(treatment, context, CGPoint(x: $0.midX, y: $0.minY), 1.75) }
            }
        }
    }

    private static func coats() -> CGImage {
        let poses: [(FacePose, Bool)] = [(curious, false), (friendly, false), (happy, true), (grumpy, false)]
        let width: CGFloat = 196, height: CGFloat = 200, side: CGFloat = 120
        return PawRenderer.image(size: CGSize(width: side + width * CGFloat(Coat.choices.count / 2), height: height * 8), pixelScale: 1) { context in
            fill(CGRect(x: 0, y: 0, width: side, height: height * 8), 1, context)
            for (r, treatment) in Treatment.allCases.dropFirst().enumerated() {
                text(treatment.title, at: CGPoint(x: 10, y: CGFloat(r) * height * 2 + 16), context, size: 14)
                for (i, coat) in Coat.choices.enumerated() {
                    let row = r * 2 + i / 6, rect = CGRect(x: side + CGFloat(i % 6) * width, y: CGFloat(row) * height, width: width, height: height)
                    let (pose, isContent) = poses[i % 4]
                    tile(rect, (row + i).isMultiple(of: 2) ? 0.955 : 0.89, context) { head(coat, pose, isContent: isContent)(treatment, context, CGPoint(x: $0.midX, y: $0.minY), 1) }
                }
            }
        }
    }

    /// One pixel for every point: smaller than on any Retina screen, so if it reads here it reads anywhere.
    private static func realSize() -> CGImage {
        let width: CGFloat = 400, height: CGFloat = 200
        return PawRenderer.image(size: CGSize(width: width * 5, height: height * 2 + 34), pixelScale: 1) { context in
            fill(CGRect(x: 0, y: 0, width: width * 5, height: height * 2 + 34), 1, context)
            for (i, treatment) in Treatment.allCases.enumerated() {
                text(treatment.title, at: CGPoint(x: CGFloat(i) * width + 12, y: height * 2 + 8), context, size: 14)
                for (j, gray) in [0.97, 0.13].enumerated() {
                    tile(CGRect(x: CGFloat(i) * width, y: CGFloat(j) * height, width: width, height: height), gray, context) { rect in
                        head(j == 0 ? .ginger : .tuxedo, curious)(treatment, context, CGPoint(x: rect.minX + 110, y: rect.minY - 12), 1)
                        paw(j == 0 ? .ginger : .tuxedo, beansUp)(treatment, context, CGPoint(x: rect.minX + 285, y: rect.minY), 1)
                    }
                }
            }
        }
    }

    /// What building the shapes costs; at 120 frames a second there are 8.3 ms for everything.
    private static func time() {
        for treatment in Treatment.allCases {
            var count = (0, 0)
            func ms(_ body: () -> Void) -> String {
                body()
                let start = CACurrentMediaTime()
                for _ in 0..<200 { body() }
                return String(format: "%.2f ms", (CACurrentMediaTime() - start) / 200 * 1000)
            }
            let face = ms { count.0 = DetailArtist.face(treatment, pose: curious, coat: .ginger, transform: .identity).count }
            let paw = ms { count.1 = DetailArtist.paw(treatment, pose: beansUp, coat: .ginger, style: .chubby, transform: .identity).count }
            print("\(treatment.rawValue): head \(count.0) shapes \(face), paw \(count.1) shapes \(paw)")
        }
    }

    // MARK: Drawing

    private static func tile(_ rect: CGRect, _ gray: CGFloat, _ context: CGContext, _ draw: (CGRect) -> Void) {
        context.saveGState()
        context.clip(to: rect)
        fill(rect, gray, context)
        draw(rect)
        context.restoreGState()
    }

    private static func fill(_ rect: CGRect, _ gray: CGFloat, _ context: CGContext) {
        context.setFillColor(CGColor(gray: gray, alpha: 1))
        context.fill(rect)
    }

    private static func text(_ string: String, at point: CGPoint, _ context: CGContext, size: CGFloat = 17) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: size, weight: .semibold), .foregroundColor: NSColor(white: 0.18, alpha: 1)]).draw(at: point)
        NSGraphicsContext.restoreGraphicsState()
    }
}
