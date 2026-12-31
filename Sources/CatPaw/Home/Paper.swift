import simd
import SwiftUI

extension Color {
    init(_ hex: UInt32) { self.init(cgColor: Tint(hex).cgColor) }
}

/// The website's colours. It is always this light in here: the cat likes it that way.
enum Paint {
    static let ink = Color(0x3B1F3D), soft = Color(0x5F465E), plum = Color(0x4E193B)
    static let paper = Color(0xFEFAF2), deep = Color(0xF7EDDD), shade = Color(0x7F3471)
    /// The line around paper, from strong to faint.
    static let edge = Color(0x9C7988), line = Color(0xAE8F9A), faint = Color(0xCCB6BA)
    static let ginger = Color(0xFF9D47), gingerLine = Color(0x9F574A), gingerHover = Color(0xFFB476), gingerSoft = Color(0xFFB678)
    static let sky = Color(0xC4E7FB), skyHover = Color(0xADE0FB), skyLine = Color(0x8587A7), chosen = Color(0xFFCC8E)
    static let hover = Color(0xFFE7C7), rule = Color(0xA8CEE3), silhouette = Tint(0xD9CFBF)
}

/// The website's two typefaces. They know no carons, which half of Europe needs
/// for its names, so the system's round letters help out.
enum Lettering {
    private static let bagel = descriptor(PackageResources.BagelFatOne_Regular_ttf)
    private static let medium = descriptor(PackageResources.ZenMaruGothic_Medium_ttf)
    private static let bold = descriptor(PackageResources.ZenMaruGothic_Bold_ttf)

    private static func descriptor(_ bytes: [UInt8]) -> CTFontDescriptor? { CTFontManagerCreateFontDescriptorFromData(Data(bytes) as CFData) }

    private static func rounded(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let system = NSFont.systemFont(ofSize: size, weight: weight)
        return system.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? system
    }

    static func font(_ size: CGFloat, isBold: Bool = false) -> CTFont {
        let help = rounded(size, isBold ? .bold : .medium)
        guard let descriptor = isBold ? bold : medium else { return help }
        let list = [kCTFontCascadeListAttribute: [help.fontDescriptor]] as CFDictionary
        return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithAttributes(descriptor, list), size, nil)
    }

    /// For names and headings. One borrowed letter in the middle of a fat word
    /// looks like a mistake, so then the whole word is borrowed.
    static func title(_ size: CGFloat, for text: String) -> CTFont {
        guard let bagel else { return rounded(size, .black) }
        let font = CTFontCreateWithFontDescriptor(bagel, size, nil)
        return knows(text, font) ? font : rounded(size * 0.94, .black)
    }

    static func knows(_ text: String, _ font: CTFont) -> Bool {
        let letters = Array(text.precomposedStringWithCanonicalMapping.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: letters.count)
        return CTFontGetGlyphsForCharacters(font, letters, &glyphs, letters.count)
    }
}

extension Font {
    static func paper(_ size: CGFloat = 13.5, bold: Bool = false) -> Font { Font(Lettering.font(size, isBold: bold)) }
}

/// A name or a heading.
struct Title: View {
    let text: String
    var size: CGFloat = 22

    init(_ text: String, size: CGFloat = 22) {
        self.text = text
        self.size = size
    }

    var body: some View {
        let font = Lettering.title(size, for: text), air = CTFontGetAscent(font) + CTFontGetDescent(font) - 1.12 * size
        Text(text).font(Font(font)).tracking(size * 0.015)
            .padding(.vertical, -air / 2)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: Things you could squeeze

/// A filled shape with a line around it, light from the top left and shade on
/// the other side, like everything the cat is made of.
struct Puff: View {
    var fill: Color
    var line: Color
    var radius: CGFloat
    var width: CGFloat = 2
    /// How plump it is.
    var depth: CGFloat = 1

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular), inside = shape.inset(by: width)
        shape.fill(fill)
        if depth > 0 {
            inside.subtracting(inside.offset(x: -2 * depth, y: -3 * depth)).fill(Paint.shade.opacity(0.13))
            inside.subtracting(inside.offset(x: 1.5 * depth, y: 2 * depth)).fill(.white.opacity(0.5))
        }
        shape.strokeBorder(line, lineWidth: width)
    }
}

struct SqueezyStyle: ButtonStyle {
    var fill: Color, line: Color, hover: Color
    var hoverLine: Color?
    var radius: CGFloat = 22, width: CGFloat = 2, depth: CGFloat = 1
    var padding = EdgeInsets()
    var font = Font.paper(14.5, bold: true)

    func makeBody(configuration: Configuration) -> some View { Squeezy(style: self, configuration: configuration) }

    private struct Squeezy: View {
        let style: SqueezyStyle
        let configuration: Configuration
        @State private var isOver = false
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var isCalm

        var body: some View {
            let isLit = isOver && isEnabled
            configuration.label
                .font(style.font).foregroundStyle(Paint.ink).lineLimit(1)
                .padding(style.padding)
                .background {
                    ZStack { Puff(fill: isLit ? style.hover : style.fill, line: isLit ? style.hoverLine ?? style.line : style.line,
                                  radius: style.radius, width: style.width, depth: style.depth) }
                }
                .contentShape(.rect(cornerRadius: style.radius))
                .contentShape(.focusEffect, .rect(cornerRadius: style.radius))
                .opacity(isEnabled ? 1 : 0.5)
                .scaleEffect(configuration.isPressed && !isCalm ? 0.965 : 1)
                .animation(.spring(duration: 0.22, bounce: 0.5), value: configuration.isPressed)
                .onHover { isOver = $0 }
        }
    }
}

extension ButtonStyle where Self == SqueezyStyle {
    static var ginger: SqueezyStyle {
        SqueezyStyle(fill: Paint.ginger, line: Paint.gingerLine, hover: Paint.gingerHover, padding: EdgeInsets(top: 9, leading: 18, bottom: 9, trailing: 18))
    }
    static var quiet: SqueezyStyle {
        SqueezyStyle(fill: Paint.paper, line: Paint.edge, hover: Paint.hover, padding: EdgeInsets(top: 9, leading: 18, bottom: 9, trailing: 18))
    }
    static var small: SqueezyStyle {
        SqueezyStyle(fill: Paint.paper, line: Paint.edge, hover: Paint.hover, radius: 15, width: 1.5, depth: 0.7,
                     padding: EdgeInsets(top: 5, leading: 13, bottom: 5, trailing: 13), font: .paper(12.5, bold: true))
    }
    static var chip: SqueezyStyle {
        SqueezyStyle(fill: .white, line: Paint.faint, hover: Paint.ginger, hoverLine: Paint.gingerLine, radius: 13, width: 1.75, depth: 0,
                     padding: EdgeInsets(top: 4, leading: 10, bottom: 4, trailing: 10), font: .paper(12.5, bold: true))
    }
    static var tile: SqueezyStyle {
        SqueezyStyle(fill: Paint.paper, line: Paint.edge, hover: Paint.hover, radius: 16,
                     padding: EdgeInsets(top: 6, leading: 4, bottom: 7, trailing: 4), font: .paper(13, bold: true))
    }
}

/// Just words, underlined if they are in the middle of others.
struct WordsStyle: ButtonStyle {
    var isLink = false
    var size: CGFloat = 12.5

    func makeBody(configuration: Configuration) -> some View { Words(style: self, configuration: configuration) }

    private struct Words: View {
        let style: WordsStyle
        let configuration: Configuration
        @State private var isOver = false
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.paper(style.size, bold: true))
                .underline(style.isLink || (isOver && isEnabled), color: Paint.ink.opacity(0.7))
                .foregroundStyle(isEnabled && !configuration.isPressed ? Paint.ink : Paint.soft)
                .contentShape(.rect.inset(by: -5))
                .onHover { isOver = $0 }
        }
    }
}

extension ButtonStyle where Self == WordsStyle {
    static var words: WordsStyle { WordsStyle() }
    static var underlined: WordsStyle { WordsStyle(isLink: true) }
}

// MARK: Things you can change

/// A switch with a paw on it.
struct PawToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View { PawToggle(configuration: configuration) }

    private struct PawToggle: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var isCalm

        var body: some View {
            let isOn = configuration.isOn, line = isOn ? Paint.gingerLine : Paint.line
            HStack(alignment: .top, spacing: 12) {
                configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                Button { configuration.isOn.toggle() } label: {
                    ZStack(alignment: isOn ? .trailing : .leading) {
                        Capsule(style: .circular).fill(isOn ? Paint.ginger : Paint.deep)
                        Capsule(style: .circular).strokeBorder(line, lineWidth: 2)
                        ZStack {
                            Circle().fill(.white)
                            Circle().strokeBorder(line, lineWidth: 1.75)
                            PawMark().fill(Paint.ginger).frame(width: 11, height: 11).opacity(isOn ? 1 : 0)
                        }
                        .frame(width: 17, height: 17).padding(3.5)
                    }
                    .frame(width: 42, height: 24)
                    .contentShape(.capsule)
                    .contentShape(.focusEffect, .capsule)
                }
                .buttonStyle(.plain)
                .animation(isCalm ? nil : .spring(duration: 0.25, bounce: 0.35), value: isOn)
            }
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(.rect)
            .onTapGesture { if isEnabled { configuration.isOn.toggle() } }
            .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch) }
        }
    }
}

/// A paw print, 24 by 24.
struct PawMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path(ellipseIn: CGRect(x: 5.8, y: 11.2, width: 12.4, height: 10.4))
        for (x, y, w, h, turn) in [(4.2, 10.8, 2.2, 2.9, -0.42), (9, 6, 2.3, 3.2, -0.12), (15, 6, 2.3, 3.2, 0.12), (19.8, 10.8, 2.2, 2.9, 0.42)] {
            path.addPath(Path(ellipseIn: CGRect(x: -w, y: -h, width: 2 * w, height: 2 * h)),
                         transform: CGAffineTransform(translationX: x, y: y).rotated(by: turn))
        }
        return path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 24, y: rect.height / 24))
    }
}

/// A ball of yarn on its thread. Whatever it has rolled off so far is how much.
struct YarnSlider: View {
    let title: String
    @Binding var value: Double
    var range = 0.0...1.0
    @FocusState private var isFocused: Bool

    private static let radius = 10.5
    private var fraction: Double { (value - range.lowerBound) / (range.upperBound - range.lowerBound) }

    private func set(_ fraction: Double) {
        value = range.lowerBound + min(max(fraction, 0), 1) * (range.upperBound - range.lowerBound)
    }

    var body: some View {
        GeometryReader { place in
            let run = place.size.width - 2 * Self.radius - 1
            Canvas { context, size in
                let x = Self.radius + 0.5 + run * fraction, y = size.height / 2
                func thread(_ from: Double, _ to: Double, _ color: Color, _ width: Double, wave: Double = 0) {
                    var path = Path()
                    path.move(to: CGPoint(x: from, y: y + 1))
                    for i in stride(from: from, through: to, by: 2) { path.addLine(to: CGPoint(x: i, y: y + 1 + wave * sin(i / 7))) }
                    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
                }
                thread(5, size.width - 5, Paint.line, 7)
                thread(5, size.width - 5, Paint.deep, 4)
                thread(5, max(x, 5), Color(0x2B6F6C), 3, wave: 1.6)
                // It rolls, so it turns by as much as it moves.
                let turn = simd_quatd(angle: run * fraction / Self.radius, axis: SIMD3(0, 1, 0))
                context.fill(YarnArtist.ball(at: CGPoint(x: x, y: y), radius: Self.radius, turn: turn, tint: YarnArtist.tints[2], transform: .identity))
            }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { set(($0.location.x - Self.radius) / run) })
        }
        .frame(height: 26)
        .contentShape(.focusEffect, .rect(cornerRadius: 13))
        .focusable(interactions: .activate)
        .focused($isFocused)
        .onMoveCommand { set(fraction + ($0 == .left || $0 == .down ? -0.05 : 0.05)) }
        .accessibilityRepresentation { Slider(value: $value, in: range) { Text(title) } }
    }
}

extension GraphicsContext {
    func fill(_ shapes: [PawShape]) {
        for shape in shapes { fill(Path(shape.path), with: .color(Color(cgColor: shape.tint.cgColor))) }
    }
}

/// One out of a few, side by side.
struct Segments<Value: Hashable>: View {
    let title: String
    let options: [(String, Value)]
    @Binding var selection: Value
    @Namespace private var pill
    @Environment(\.accessibilityReduceMotion) private var isCalm

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.1) { name, value in
                Button { selection = value } label: {
                    Text(name).font(.paper(bold: true)).foregroundStyle(Paint.ink)
                        .frame(maxWidth: .infinity).padding(.vertical, 4)
                        .background {
                            if value == selection {
                                ZStack { Puff(fill: Paint.ginger, line: Paint.gingerLine, radius: 10, width: 1.75, depth: 0.7) }
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(Paint.deep, in: .rect(cornerRadius: 15))
        .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(Paint.line, lineWidth: 2) }
        .animation(isCalm ? nil : .spring(duration: 0.28, bounce: 0.2), value: selection)
        .accessibilityRepresentation {
            Picker(title, selection: $selection) { ForEach(options, id: \.1) { Text($0.0).tag($0.1) } }.pickerStyle(.segmented)
        }
    }
}

/// Somewhere to write its name.
struct NameField: View {
    @Binding var name: String
    @FocusState.Binding var isFocused: Bool
    var onSubmit: () -> Void = {}

    var body: some View {
        TextField("Name", text: $name, prompt: Text("Your cat").foregroundStyle(Color(0x897589)))
            .textFieldStyle(.plain).font(.paper(14.5, bold: true)).foregroundStyle(Paint.ink).tint(Paint.gingerLine)
            .focused($isFocused).onSubmit(onSubmit).accessibilityLabel("Name")
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(.white, in: .rect(cornerRadius: 13))
            .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(isFocused ? Paint.gingerLine : Paint.line, lineWidth: 2) }
            .contentShape(.rect)
            .onTapGesture { isFocused = true }
    }
}

/// Something to pick from a tray of them.
struct Swatch<Content: View>: View {
    let title: String
    let isChosen: Bool
    let pick: () -> Void
    @ViewBuilder let picture: Content
    @State private var isOver = false

    var body: some View {
        Button(action: pick) {
            picture
                .background(isChosen ? Paint.chosen : isOver ? Paint.skyHover : Paint.sky)
                .clipShape(.rect(cornerRadius: 12))
                .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Paint.plum, lineWidth: isChosen ? 2.5 : 0) }
                .contentShape(.focusEffect, .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .onHover { isOver = $0 }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// Every coat it could have, each with a face in it.
struct CoatTray: View {
    @Binding var coat: Coat
    var columns = 6

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: columns), spacing: 5) {
            ForEach(Coat.choices) { choice in
                Swatch(title: choice.title, isChosen: choice == coat) { coat = choice } picture: { Picture.face(choice).resizable().scaledToFit() }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Coat")
    }
}

/// What a setting is called, and what it is set to.
struct Caption: View {
    let title: String
    var value: String?
    var isApart = false

    var body: some View {
        HStack(spacing: 7) {
            Text(title).font(.paper(bold: true))
            if isApart { Spacer() }
            if let value { Text(value).font(.paper()).foregroundStyle(Paint.soft).monospacedDigit() }
        }
        .accessibilityHidden(true)
    }
}
