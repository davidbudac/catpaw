import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var home: Home
    /// Whether someone came here to give it a name.
    var isNaming = false

    @AppStorage(Preferences.Key.coat) private var coat = Preferences.Default.coat
    @AppStorage(Preferences.Key.pawStyle) private var pawStyle: PawStyle?
    @AppStorage(Preferences.Key.temperament) private var temperament = Preferences.Default.temperament
    @AppStorage(Preferences.Key.hidingSpot) private var hidingSpot = Preferences.Default.hidingSpot
    @AppStorage(Preferences.Key.chance) private var chance = Preferences.Default.chance
    @AppStorage(Preferences.Key.size) private var size = Preferences.Default.size
    @AppStorage(Preferences.Key.idle) private var idle = Preferences.Default.idle
    @AppStorage(Preferences.Key.name) private var name = ""
    @AppStorage(Preferences.Key.costumes) private var costumes = Preferences.Default.costumes
    @AppStorage(Preferences.Key.purr) private var purr = Preferences.Default.purr
    @AppStorage(Preferences.Key.snatches) private var snatches = Preferences.Default.snatches
    @AppStorage(Preferences.Key.naps) private var naps = Preferences.Default.naps
    @AppStorage(Preferences.Key.sleepsIn) private var sleepsIn = Preferences.Default.sleepsIn
    @AppStorage(Preferences.Key.corner) private var corner = Preferences.Default.corner
    @AppStorage(Preferences.Key.cushion) private var cushion = Preferences.Default.cushion
    @AppStorage(Preferences.Key.updates) private var updates = Preferences.Default.updates
    @FocusState private var isWriting: Bool

    var body: some View {
        PaperSheet(title: "Settings", close: { home.close(.settings) }) {
            HStack(alignment: .top, spacing: 0) {
                looks.padding(EdgeInsets(top: 18, leading: 22, bottom: 20, trailing: 22)).frame(width: 350)
                habits.padding(EdgeInsets(top: 18, leading: 22, bottom: 20, trailing: 22)).frame(width: 350)
            }
            .fixedSize(horizontal: false, vertical: true)
            .background { Fold() }
        }
        .toggleStyle(PawToggleStyle())
        .onAppear { DispatchQueue.main.async { isWriting = isNaming } }
    }

    private func field(@ViewBuilder _ content: () -> some View) -> some View { VStack(alignment: .leading, spacing: 7, content: content) }

    private var looks: some View {
        VStack(alignment: .leading, spacing: 15) {
            Title("Looks")
            field {
                Caption(title: "Name")
                NameField(name: $name, isFocused: $isWriting)
            }
            field {
                Caption(title: "Coat", value: coat.title)
                CoatTray(coat: $coat)
            }
            field {
                Caption(title: "Paw", value: pawStyle?.title ?? "Different every visit")
                HStack(alignment: .top, spacing: 5) {
                    ForEach([nil] + PawStyle.allCases, id: \.self) { style in
                        VStack(spacing: 3) {
                            Swatch(title: style?.title ?? "Different every visit", isChosen: style == pawStyle) { pawStyle = style } picture: {
                                Picture.paw(style, coat).resizable().scaledToFit()
                            }
                            Text(style?.title ?? "Surprise").font(.paper(11.5, bold: true)).lineSpacing(-3).multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true).accessibilityHidden(true)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityElement(children: .contain).accessibilityLabel("Paw")
            }
            field {
                Caption(title: "Paw size")
                YarnSlider(title: "Paw size", value: $size, range: Preferences.sizes)
            }
            field {
                Caption(title: "Hides behind")
                HStack(alignment: .top, spacing: 8) {
                    ForEach(HidingSpot.allCases) { spot in
                        Button { hidingSpot = spot } label: {
                            VStack(spacing: 5) {
                                LittleScreen(spot: spot, isChosen: spot == hidingSpot)
                                Text(spot.title).font(.paper(12, bold: true)).lineSpacing(-3).multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain).frame(maxWidth: .infinity)
                        .accessibilityLabel(spot.title).accessibilityAddTraits(spot == hidingSpot ? .isSelected : [])
                    }
                }
                .accessibilityElement(children: .contain).accessibilityLabel("Hides behind")
            }
            Toggle(isOn: $costumes) { words("Dresses up for the holidays") }
            Button { home.ask(for: nil) } label: { Text("Show me").frame(maxWidth: .infinity) }
                .buttonStyle(.ginger).disabled(home.isOut).padding(.top, 5)
        }
    }

    private var habits: some View {
        VStack(alignment: .leading, spacing: 15) {
            Title("Habits")
            field {
                Caption(title: "Reacts to double-clicks", value: chance.formatted(.percent.precision(.fractionLength(0))), isApart: true)
                YarnSlider(title: "Reacts to double-clicks", value: $chance)
            }
            field {
                Caption(title: "Temperament")
                Segments(title: "Temperament", options: Temperament.allCases.map { ($0.title, $0) }, selection: $temperament)
            }
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: $naps) { words("Naps in a corner of the screen", "All of it, when you send it to bed for an hour.") }
                if naps {
                    Segments(title: "Corner", options: Corner.allCases.map { ($0.title, $0) }, selection: $corner)
                    Toggle(isOn: $cushion) { words("Has a cushion there") }
                    Toggle(isOn: $sleepsIn) { words("Sleeps there all day", "Whenever it isn’t out playing.") }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: $idle) { words("Comes out on its own now and then") }
                Toggle(isOn: $snatches) { words("Grabs the cursor if it comes too close", "Now and then. It lets go if you pull, or click.") }
                    .disabled(!idle)
                Toggle(isOn: $purr) { words("Purrs through the trackpad", "While you pet it, on trackpads with haptic feedback.") }
                if LoginItem.isAvailable { LoginItemToggle() }
                if home.canUpdate {
                    VStack(alignment: .leading, spacing: 1) {
                        Toggle(isOn: $updates) { words("Updates itself", "Asks GitHub once a day, and reopens while the cat is hiding.") }
                        Button(home.isChecking ? "Checking…" : home.news.map { "Get CatPaw \($0)" } ?? "Check now") { home.checkForUpdates() }
                            .buttonStyle(WordsStyle(isLink: true, size: 12)).disabled(home.isChecking)
                    }
                }
            }
        }
    }
}

/// What a switch does, and what else there is to know.
private func words(_ title: String, _ more: String? = nil) -> some View {
    VStack(alignment: .leading, spacing: 1) {
        Text(title).font(.paper(bold: true))
        if let more { Text(more).font(.paper(12)).foregroundStyle(Paint.soft).lineSpacing(-1) }
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(.top, 2)
}

/// Shows which edges the cat comes from.
private struct LittleScreen: View {
    let spot: HidingSpot
    let isChosen: Bool

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 96, y: size.height / 60)
            let screen = Path(roundedRect: CGRect(x: 2, y: 2, width: 92, height: 56), cornerRadius: 10)
            context.fill(screen, with: .color(isChosen ? Paint.chosen : Paint.sky))
            context.stroke(screen, with: .color(isChosen ? Paint.plum : Paint.skyLine), lineWidth: isChosen ? 3 : 2)
            let edges: [(CGPoint, CGPoint)] = [(CGPoint(x: 12, y: 6), CGPoint(x: 84, y: 6)), (CGPoint(x: 12, y: 54), CGPoint(x: 84, y: 54)),
                                               (CGPoint(x: 6, y: 12), CGPoint(x: 6, y: 48)), (CGPoint(x: 90, y: 12), CGPoint(x: 90, y: 48))]
            for (a, b) in spot == .top ? Array(edges.prefix(1)) : edges {
                context.stroke(Path { $0.move(to: a); $0.addLine(to: b) }, with: .color(Color(0xFF8A35)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            }
            let notch = Path(UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4).path(in: CGRect(x: 34, y: 1.5, width: 28, height: 11)).cgPath)
            context.fill(notch, with: .color(spot == .anyEdge ? Color(0x3B2138) : Color(0xFF8A35)))
            context.stroke(notch, with: .color(Color(0x3B2138)), lineWidth: 2)
        }
        .aspectRatio(96 / 60, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Launch at login only works for the packaged app, not `swift run`.
enum LoginItem {
    static var isAvailable: Bool { Bundle.main.bundleURL.pathExtension == "app" }
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ enabled: Bool) throws {
        if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    }
}

private struct LoginItemToggle: View {
    @State private var isOn = LoginItem.isEnabled
    @State private var problem: String?

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: { wanted in
            do {
                try LoginItem.set(wanted)
                problem = nil
            } catch {
                problem = error.localizedDescription
            }
            isOn = LoginItem.isEnabled
        })) { words("Open at login", problem) }
    }
}
