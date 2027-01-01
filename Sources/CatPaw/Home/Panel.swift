import SwiftUI

/// What opens under the paw. It behaves like a menu: it leaves the app
/// you are in at the front, and goes away as soon as you want something else.
final class PawPanel: NSPanel {
    var onDismiss: () -> Void = {}

    static let width: CGFloat = 320
    /// Room for the shadow around the card, and for a card of any height.
    static let margin = NSEdgeInsets(top: 8, left: 44, bottom: 60, right: 44)
    private static let tallest: CGFloat = 640
    private var watches: [Any] = []

    init(_ content: some View) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        title = "CatPaw"
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false    // the card brings its own, which can keep up when it changes size
        appearance = NSAppearance(named: .aqua)
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]
        level = .mainMenu    // below the cat
        let host = PanelHost(rootView: AnyView(content.frame(maxHeight: .infinity, alignment: .top)
            .padding(EdgeInsets(top: Self.margin.top, leading: Self.margin.left, bottom: Self.margin.bottom, trailing: Self.margin.right))))
        host.sizingOptions = []
        contentView = host
    }

    override var canBecomeKey: Bool { true }

    /// Hanging from the icon, or in the middle of the screen if there is none to be seen.
    static func frame(under icon: CGRect?, on screen: CGRect) -> CGRect {
        let middle = icon?.midX ?? screen.midX
        let x = min(max(middle - width / 2, screen.minX + 8), screen.maxX - width - 8)
        let top = icon.map { min($0.minY, screen.maxY) } ?? min(screen.midY + 250, screen.maxY)
        let size = CGSize(width: width + margin.left + margin.right, height: tallest + margin.top + margin.bottom)
        return CGRect(x: x - margin.left, y: top - size.height, width: size.width, height: size.height)
    }

    /// Where an icon must be to have been clicked here: in the menu bar, which ends at `bottom`, or is hidden.
    static func icon(at click: CGPoint, like icon: CGRect, on screen: CGRect, below bottom: CGFloat) -> CGRect {
        let height = max(screen.maxY - bottom, icon.height)
        return CGRect(x: click.x - icon.width / 2, y: screen.maxY - height, width: icon.width, height: height)
    }

    func open(under icon: CGRect?, on screen: NSScreen) {
        setFrame(Self.frame(under: icon, on: screen.visibleFrame), display: true)
        makeKeyAndOrderFront(nil)
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        watches = [
            NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
                // The icon knows what to do about a click on itself.
                if icon?.contains(NSEvent.mouseLocation) != true { self?.onDismiss() }
            },
            NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
                if let self, event.window != self, icon?.contains(NSEvent.mouseLocation) != true { onDismiss() }
                return event
            },
        ].compactMap { $0 }
    }

    override func close() {
        watches.forEach(NSEvent.removeMonitor)
        watches = []
        onDismiss = {}
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.1
            animator().alphaValue = 0
        } completionHandler: {
            self.orderOut(nil)
            self.contentView = nil    // and the cat in it can stop moving
        }
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    override func resignKey() {
        super.resignKey()
        onDismiss()
    }

    override func cancelOperation(_ sender: Any?) { onDismiss() }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onDismiss() } else { super.keyDown(with: event) }
    }

    /// Next to the card, on its shadow.
    override func mouseDown(with event: NSEvent) { onDismiss() }
}

private final class PanelHost: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct PanelView: View {
    @ObservedObject var home: Home
    /// Not for everyone: hold Option to find it.
    let showsBench: Bool

    enum Page { case front, tricks, coat }
    @State var page = Page.front
    @State private var isOpen = false
    @AppStorage(Preferences.Key.coat) private var coat = Preferences.Default.coat
    @AppStorage(Preferences.Key.name) private var typed = ""
    @Environment(\.accessibilityReduceMotion) private var isCalm

    private var name: String? { Preferences.named(typed) }

    var body: some View {
        VStack(spacing: 0) {
            scene
            Paint.edge.frame(height: 2)
            ZStack(alignment: .top) {
                switch page {
                case .front: front.transition(isCalm ? .opacity : .move(edge: .leading).combined(with: .opacity))
                case .tricks: tricks.transition(isCalm ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                case .coat: coats.transition(isCalm ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                }
            }
            .clipped()
        }
        .frame(width: PawPanel.width)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(Paper(radius: 22))
        .background { RoundedRectangle(cornerRadius: 22).fill(.black).padding(10).shadow(color: Color(0x3A2350).opacity(0.5), radius: 17, y: 18) }
        .scaleEffect(isOpen || isCalm ? 1 : 0.94, anchor: .top)
        .opacity(isOpen ? 1 : 0)
        .onAppear { withAnimation(isCalm ? .easeOut(duration: 0.12) : .spring(duration: 0.26, bounce: 0.3)) { isOpen = true } }
    }

    private func turn(to page: Page) { withAnimation(.spring(duration: 0.32, bounce: 0.12)) { self.page = page } }

    private var scene: some View {
        // Hats need more room.
        let size = page == .tricks ? 0.58 : 0.92, height: CGFloat = (look.costume == nil ? 138 : 162) * size
        return ZStack(alignment: .bottom) {
            Scenery(sky: home.isNapping ? .night : .now)
            if home.isNapping, !home.isInCorner { Snores().offset(x: -74, y: page == .tricks ? -18 : -54) }
            Portrait(look: look, size: size / height, isHome: !home.isOut && !home.isInCorner, isAsleep: home.isNapping, isCalm: isCalm || home.cat.isCalm,
                     onHappening: home.cat.treasure, onPurr: home.cat.hum)
        }
        .frame(height: height)
        .clipped()
        .animation(.easeInOut(duration: 0.5), value: home.isNapping)
    }

    private var look: Look {
        var look = home.cat.look
        look.coat = coat
        return look
    }

    // MARK: Front

    private var status: String {
        if home.isOut { return "Out and about" }
        return home.napEnds.map { "Asleep until \($0.formatted(date: .omitted, time: .shortened))" } ?? (home.isInCorner ? "Asleep in its corner" : "Hiding")
    }

    private var front: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Title(name ?? "Your cat", size: 27).lineLimit(1).minimumScaleFactor(0.6)
                if name == nil {
                    Button("Give it a name") { home.openSettings(naming: true) }.buttonStyle(.underlined)
                } else {
                    Text(status).font(.paper(12.5)).foregroundStyle(Paint.soft).fixedSize()
                }
            }
            if let version = home.news {
                HStack {
                    Text("CatPaw \(version) is out").font(.paper(bold: true))
                    Spacer()
                    Button(home.isChecking ? "Working…" : "Update") { home.checkForUpdates() }.buttonStyle(.small).disabled(home.isChecking)
                }
                .padding(EdgeInsets(top: 8, leading: 13, bottom: 8, trailing: 8))
                .background(Paint.sky, in: .rect(cornerRadius: 16))
            }
            if home.isNapping {
                Button { home.toggleNap() } label: { Text("Wake up").frame(maxWidth: .infinity, alignment: .leading) }.buttonStyle(.ginger)
            } else {
                Button { home.ask(for: nil) } label: {
                    HStack {
                        Text("Come out and play")
                        Spacer()
                        Text("⌘P").font(.paper(14.5)).accessibilityHidden(true)
                    }
                }
                .buttonStyle(.ginger).keyboardShortcut("p").disabled(home.isOut)
            }
            HStack(spacing: 8) {
                ForEach(Self.toys, id: \.act) { toy in
                    Button { home.ask(for: toy.act) } label: {
                        VStack(spacing: 0) {
                            Picture.toy(toy.act)
                            Text(toy.title)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.tile).accessibilityLabel(toy.act.title)
                }
            }
            .disabled(home.isOut)
            VStack(spacing: 0) {
                Paint.deep.frame(height: 2).padding(.bottom, 5)
                row("Tricks", "\(Act.tricks.count)", Picture.paw(.chubby, coat)) { turn(to: .tricks) }
                row("Coat", coat.title, Picture.face(coat)) { turn(to: .coat) }
                row("Diary", home.collection, Picture.gift(.acorn)) { home.openDiary() }
                Paint.deep.frame(height: 2).padding(.top, 5)
            }
            .padding(.horizontal, -7)
            foot
        }
        .padding(EdgeInsets(top: 11, leading: 16, bottom: 14, trailing: 16))
    }

    /// Shorter than what they are called elsewhere: there is a picture too.
    static let toys: [(title: String, act: Act)] = [("Fish", .treat), ("Yarn", .yarn), ("Laser", .laser)]

    private var foot: some View {
        HStack(spacing: 14) {
            if home.isNapping {
                Text("Shh.").font(.paper(12.5)).foregroundStyle(Paint.soft).frame(height: 29)
            } else {
                Button("Nap for an hour") { home.toggleNap() }.buttonStyle(.small)
            }
            Spacer(minLength: 0)
            if showsBench { Button("Tests") { home.toggleBench() }.buttonStyle(.words).keyboardShortcut("t").accessibilityLabel("Test Panel") }
            Button("Settings") { home.openSettings() }.buttonStyle(.words).keyboardShortcut(",")
            Button("Quit") { NSApp.terminate(nil) }.buttonStyle(.words).keyboardShortcut("q").accessibilityLabel("Quit CatPaw")
        }
    }

    private func row(_ title: String, _ value: String, _ picture: Image, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                picture.resizable().scaledToFill().frame(width: 34, height: 34, alignment: .top).background(Paint.sky).clipShape(.rect(cornerRadius: 10))
                Text(title).font(.paper(14, bold: true))
                Spacer()
                Text(value).font(.paper(12.5)).foregroundStyle(Paint.soft)
                Chevron().stroke(Paint.plum, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)).frame(width: 4.5, height: 9)
            }
        }
        .buttonStyle(RowStyle())
    }

    // MARK: Inside

    private func back(_ title: String, _ value: String? = nil) -> some View {
        HStack(spacing: 10) {
            Button { turn(to: .front) } label: {
                Chevron().stroke(Paint.plum, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .frame(width: 4.5, height: 9).scaleEffect(x: -1).offset(x: -1).frame(width: 26, height: 26)
            }
            .buttonStyle(SqueezyStyle(fill: Paint.paper, line: Paint.edge, hover: Paint.hover, radius: 13, depth: 0.7))
            .keyboardShortcut(.leftArrow, modifiers: .command).accessibilityLabel("Back")
            Title(title, size: 23)
            Spacer()
            if let value { Text(value).font(.paper()).foregroundStyle(Paint.soft) }
        }
    }

    static let tricks: [(title: String, acts: [Act])] = [
        ("Say hello", [.move(.wave), .face(.curious), .move(.peek), .move(.boop), .move(.toes)]),
        ("Play", [.move(.bap), .hunt, .move(.zoomies), .move(.chase), .move(.grabby), .tuck, .snatch]),
        ("Be a cat", [.move(.knead), .wash, .face(.sneezy), .face(.poofy), .face(.sleepy), .move(.stretch), .move(.investigate), .tail, .chaseTail, .move(.scratch)]),
    ]

    private var tricks: some View {
        VStack(alignment: .leading, spacing: 13) {
            back("Tricks")
            ForEach(Self.tricks, id: \.title) { group in
                VStack(alignment: .leading, spacing: 6) {
                    Text(group.title).font(.paper(12.5, bold: true)).foregroundStyle(Paint.soft).accessibilityAddTraits(.isHeader)
                    Flow(spacing: 5) {
                        ForEach(group.acts, id: \.self) { act in Button(act.title) { home.ask(for: act) }.buttonStyle(.chip) }
                    }
                }
            }
            .disabled(home.isOut)
        }
        .padding(EdgeInsets(top: 12, leading: 16, bottom: 17, trailing: 16))
    }

    private var coats: some View {
        VStack(alignment: .leading, spacing: 13) {
            back("Coat", coat.title)
            CoatTray(coat: $coat, columns: 4)
        }
        .padding(EdgeInsets(top: 12, leading: 16, bottom: 17, trailing: 16))
    }
}

private struct RowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Row(configuration: configuration) }

    private struct Row: View {
        let configuration: Configuration
        @State private var isOver = false

        var body: some View {
            configuration.label
                .padding(.horizontal, 7).padding(.vertical, 4)
                .background(isOver || configuration.isPressed ? Paint.hover : .clear, in: .rect(cornerRadius: 12))
                .contentShape(.rect(cornerRadius: 12))
                .contentShape(.focusEffect, .rect(cornerRadius: 12))
                .onHover { isOver = $0 }
        }
    }
}

struct Chevron: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
    }
}

/// One after another, and onto the next line when that is full.
struct Flow: Layout {
    var spacing: CGFloat

    private func lay(_ width: CGFloat, _ views: Subviews) -> (spots: [CGPoint], size: CGSize) {
        var spots: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, height: CGFloat = 0, widest: CGFloat = 0
        for view in views {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { (x, y, height) = (0, y + height + spacing, 0) }
            spots.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            height = max(height, size.height)
            widest = max(widest, x - spacing)
        }
        return (spots, CGSize(width: widest, height: y + height))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        lay(proposal.width ?? .infinity, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, spot) in zip(subviews, lay(bounds.width, subviews).spots) {
            view.place(at: CGPoint(x: bounds.minX + spot.x, y: bounds.minY + spot.y), proposal: .unspecified)
        }
    }
}
