import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let showMe: () -> Void

    @AppStorage(Preferences.Key.coat) private var coat = Preferences.Default.coat
    @AppStorage(Preferences.Key.pawStyle) private var pawStyle: PawStyle?
    @AppStorage(Preferences.Key.design) private var design: Design.Kind?
    @AppStorage(Preferences.Key.temperament) private var temperament = Preferences.Default.temperament
    @AppStorage(Preferences.Key.hidingSpot) private var hidingSpot = Preferences.Default.hidingSpot
    @AppStorage(Preferences.Key.chance) private var chance = Preferences.Default.chance
    @AppStorage(Preferences.Key.size) private var size = Preferences.Default.size
    @AppStorage(Preferences.Key.idle) private var idle = Preferences.Default.idle
    @AppStorage(Preferences.Key.name) private var name = ""
    @AppStorage(Preferences.Key.costumes) private var costumes = Preferences.Default.costumes
    @AppStorage(Preferences.Key.purr) private var purr = Preferences.Default.purr

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name, prompt: Text("Your cat"))
            }
            Section("Looks") {
                HStack(spacing: 8) {
                    Tile(title: "Drawn", image: PawRenderer.portrait(nil, coat: coat), isSelected: design == nil) { design = nil }
                    ForEach(Design.Kind.offered) { kind in
                        Tile(title: kind.title, image: Self.portraits[kind]!, isSelected: design == kind) { design = kind }
                    }
                }
                .padding(.vertical, 4)
                // The others have a coat and paws of their own.
                if design == nil {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(Coat.allCases) { one in
                            Tile(title: one.title, image: Self.paws[pawStyle ?? .jelly]![one]!, isSelected: one == coat) { coat = one }
                        }
                    }
                    .padding(.vertical, 4)
                    Picker("Paw", selection: $pawStyle) {
                        Text("Different every visit").tag(PawStyle?.none)
                        Divider()
                        ForEach(PawStyle.allCases) { Text($0.title).tag(PawStyle?.some($0)) }
                    }
                }
                Toggle("Dresses up for the holidays", isOn: $costumes)
            }
            Section("Behavior") {
                LabeledContent("Reacts to double-clicks") {
                    HStack {
                        Slider(value: $chance, in: 0...1).labelsHidden().accessibilityLabel("Reacts to double-clicks")
                        Text(chance, format: .percent.precision(.fractionLength(0)))
                            .monospacedDigit().foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
                    }
                    .frame(width: 230)
                }
                Picker("Temperament", selection: $temperament) {
                    ForEach(Temperament.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Hides behind", selection: $hidingSpot) {
                    ForEach(HidingSpot.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Comes out on its own now and then", isOn: $idle)
                Toggle(isOn: $purr) {
                    Text("Purrs through the trackpad")
                    Text("While you pet it, on trackpads with haptic feedback.")
                }
            }
            Section {
                LabeledContent("Paw size") {
                    Slider(value: $size, in: Preferences.sizes) { Text("Paw size") }
                        minimumValueLabel: { Image(systemName: "pawprint.fill").imageScale(.small) }
                        maximumValueLabel: { Image(systemName: "pawprint.fill").imageScale(.large) }
                        .labelsHidden().foregroundStyle(.secondary).frame(width: 230)
                }
                if LoginItem.isAvailable { LoginItemToggle() }
            }
            Section {
                Button("Show Me", action: showMe)
                    .frame(maxWidth: .infinity)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize()
    }

    private static let paws = Dictionary(uniqueKeysWithValues: PawStyle.allCases.map { style in
        (style, Dictionary(uniqueKeysWithValues: Coat.allCases.map { ($0, PawRenderer.thumbnail($0, style: style)) }))
    })
    private static let portraits = Dictionary(uniqueKeysWithValues: Design.Kind.offered.map { ($0, PawRenderer.portrait($0)) })
}

/// Something to pick by its picture.
private struct Tile: View {
    let title: String
    let image: CGImage
    let isSelected: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            VStack(spacing: 4) {
                Image(image, scale: 2, label: Text(title))
                    .frame(maxWidth: .infinity)
                    .background(Color(white: 0.72), in: .rect(cornerRadius: 8))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(Color.accentColor, lineWidth: isSelected ? 3 : 0)
                    }
                Text(title).font(.caption).foregroundStyle(isSelected ? .primary : .secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
        })) {
            Text("Open at login")
            if let problem { Text(problem) }
        }
    }
}
