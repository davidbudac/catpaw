import SwiftUI

/// A window made of paper. It has no frame of its own, so what is on it has to
/// close and move it. See `PaperSheet`.
///
/// It only borrows the keyboard: this app is never active, so when the window
/// closes, you are back where you were typing.
final class PaperWindow: NSPanel {
    var onClose: () -> Void = {}

    init(_ title: String, hasShadow: Bool = true, _ content: some View) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        self.title = title
        self.hasShadow = hasShadow
        isOpaque = false
        backgroundColor = .clear
        appearance = NSAppearance(named: .aqua)    // paper is light, whatever the hour
        isReleasedWhenClosed = false
        hidesOnDeactivate = false    // panels do by default
        animationBehavior = .documentWindow
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        let host = NSHostingController(rootView: content)
        host.sizingOptions = .preferredContentSize
        contentViewController = host
        setContentSize(host.view.fittingSize)
        center()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func performClose(_ sender: Any?) { close() }
    /// AppKit doesn't believe a window without a frame can be closed.
    override func validateMenuItem(_ item: NSMenuItem) -> Bool {
        item.action == #selector(performClose) || super.validateMenuItem(item)
    }
    override func cancelOperation(_ sender: Any?) { close() }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { close() } else { super.keyDown(with: event) }
    }

    override func close() {
        super.close()
        let done = onClose
        onClose = {}
        done()
    }
}

/// The paper itself, with a strip along the top to hold it by.
struct PaperSheet<Content: View>: View {
    let title: String
    let close: () -> Void
    @ViewBuilder let content: Content
    @State private var isOver = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text(title).font(.paper(13, bold: true)).accessibilityAddTraits(.isHeader)
                HStack {
                    Button(action: close) {
                        ZStack {
                            Circle().fill(Color(0xF27D7D))
                            Circle().strokeBorder(Color(0xB0555F), lineWidth: 1.5)
                            Path { path in
                                path.move(to: CGPoint(x: 4.6, y: 4.6)); path.addLine(to: CGPoint(x: 8.4, y: 8.4))
                                path.move(to: CGPoint(x: 8.4, y: 4.6)); path.addLine(to: CGPoint(x: 4.6, y: 8.4))
                            }
                            .stroke(Paint.plum, style: StrokeStyle(lineWidth: 1.5, lineCap: .round)).opacity(isOver ? 1 : 0)
                        }
                        .frame(width: 13, height: 13)
                        .contentShape(.rect.inset(by: -8))
                    }
                    .buttonStyle(.plain).onHover { isOver = $0 }.accessibilityLabel("Close")
                    Spacer()
                }
                .padding(.horizontal, 13)
            }
            .frame(height: 34).background(Handle()).background(Paint.deep)
            Paint.edge.frame(height: 2)
            content
        }
        .modifier(Paper(radius: 20))
    }
}

/// What every window and the panel are cut from.
struct Paper: ViewModifier {
    var radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        content
            .font(.paper()).foregroundStyle(Paint.ink)
            .background(shape.subtracting(shape.offset(x: -5, y: -6)).fill(Paint.shade.opacity(0.08)))
            .background(Paint.paper)
            .clipShape(shape)
            .overlay { shape.strokeBorder(Paint.edge, lineWidth: 2).allowsHitTesting(false) }
    }
}

/// Drag a window by this.
struct Handle: NSViewRepresentable {
    final class Grip: NSView {
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }

    func makeNSView(context: Context) -> Grip { Grip() }
    func updateNSView(_ view: Grip, context: Context) {}
}
