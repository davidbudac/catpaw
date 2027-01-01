import AppKit
import SwiftUI

/// A floating panel for trying things out: any act on demand, at any speed,
/// from any edge. Closing it puts everything back the way it was.
final class TestBench: NSObject, ObservableObject, NSWindowDelegate {
    private let cat: Cat
    private var panel: NSPanel?
    private var upcoming: Timer?

    /// What was asked for last. `nil` in the middle lets the cat choose.
    private var wanted: Act??

    @Published var choices = Choices() { didSet { apply() } }
    /// Seconds between a click on a button and the cat, to move the cursor.
    @Published var delay = 1.0
    @Published var repeats = false
    @Published var isPaused = false { didSet { apply() } }
    @Published private(set) var status = "Hiding"
    @Published private(set) var log: [String] = []

    /// Everything that can stand in for a setting or for the outside world.
    /// `nil` leaves it alone.
    struct Choices: Equatable {
        var speed = 1.0
        var coat: Coat?
        var pawStyle: PawStyle?
        var temperament: Temperament?
        var size: Double?
        var cushion: Bool?
        var corner: Corner?
        var alwaysReacts = false
        var pretence = Cat.Pretence(keepsDiary: false)

        var preferences: [String: Any] {
            var values: [String: Any] = [:]
            values[Preferences.Key.coat] = coat?.rawValue
            values[Preferences.Key.pawStyle] = pawStyle?.rawValue
            values[Preferences.Key.temperament] = temperament?.rawValue
            values[Preferences.Key.size] = size
            values[Preferences.Key.cushion] = cushion
            values[Preferences.Key.corner] = corner?.rawValue
            if alwaysReacts { values[Preferences.Key.chance] = 1.0 }
            return values
        }
    }

    /// Faces that come out by themselves. The others belong to a trick.
    static let faces: [(title: String, act: Act)] = [
        ("Curious", .face(.curious)), ("Happy", .face(.happy)), ("Grumpy", .face(.grumpy)),
        ("Yawn", .face(.sleepy)), ("Sneeze", .face(.sneezy)), ("Poofy sneeze", .face(.poofy)), ("Roar", .face(.roaring)),
    ]
    static let tricks = Act.tricks.filter { if case .face = $0 { false } else { true } }

    init(_ cat: Cat) {
        self.cat = cat
        super.init()
    }

    // MARK: On and off

    var isOpen: Bool { panel != nil }

    func open() {
        guard panel == nil else { return }
        let panel = NSPanel(contentRect: .zero, styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel],
                            backing: .buffered, defer: true)
        let host = BenchHost(rootView: TestBenchView(bench: self))
        panel.contentView = host
        panel.setContentSize(host.fittingSize)
        panel.title = "CatPaw Test Panel"
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false    // this app is never active
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self
        panel.center()
        panel.setFrameAutosaveName("TestPanel")
        self.panel = panel

        cat.onPlay = { [weak self] act, edge in self?.note("\(Self.title(of: act)), \(edge)") }
        cat.onHappening = { [weak self] in self?.note("→ \($0.rawValue)") }
        cat.onFinish = { [weak self] in self?.finished() }
        apply()
        panel.orderFrontRegardless()
    }

    func close() { panel?.close() }

    func windowWillClose(_ notification: Notification) {
        stop()
        repeats = false
        isPaused = false
        choices = Choices()
        log = []
        cat.onPlay = { _, _ in }
        cat.onHappening = { _ in }
        cat.onFinish = {}
        cat.pretence = Cat.Pretence()
        Preferences.pretend([:])
        cat.makeBed()
        panel = nil
    }

    private func apply() {
        cat.speed = isPaused ? 0 : choices.speed
        cat.pretence = choices.pretence
        Preferences.pretend(choices.preferences)
        cat.makeBed()
    }

    // MARK: Buttons

    /// Whatever it is doing, this is more important.
    func play(_ act: Act?) {
        stop()
        isPaused = false
        wanted = .some(act)
        schedule(act, after: delay)
    }

    func playAgain() {
        if let wanted { play(wanted) }
    }

    var canPlayAgain: Bool { wanted != nil }

    func stop() {
        upcoming?.invalidate()
        upcoming = nil
        isStopping = true
        cat.stop()
        isStopping = false
        status = "Hiding"
    }

    func step() {
        isPaused = true
        cat.nudge(1.0 / 60)
    }

    func wander() {
        stop()
        isPaused = false
        wanted = nil
        cat.wanderNow()
    }

    /// Stays until it is told to stop, or to do something else.
    func lieDown(_ nap: Nap, isShort: Bool) {
        stop()
        isPaused = false
        wanted = nil
        cat.lieDown(nap, isShort: isShort)
        note(nap.title + (isShort ? ", short" : ""))
    }

    func getUp() {
        cat.getUp()
        note("Getting up")
    }

    func lieInWait() {
        stop()
        isPaused = false
        wanted = nil
        note(cat.lieInWaitNow() ? "Lying in wait. Go near an edge." : "Won’t lie in wait: nap, Reduce Motion or Settings")
    }

    // MARK: Keeping up

    /// `Cat` can't tell being stopped from being done.
    private var isStopping = false

    private func finished() {
        guard !isStopping else { return }
        status = "Hiding"
        if repeats, upcoming == nil, let wanted { schedule(wanted, after: 0.6) }
    }

    private func schedule(_ act: Act?, after seconds: Double) {
        status = "Coming…"
        let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
            guard let self else { return }
            upcoming = nil
            cat.perform(act)
        }
        RunLoop.main.add(timer, forMode: .common)
        upcoming = timer
    }

    private func note(_ line: String) {
        if !line.hasPrefix("→") { status = line }
        log = Array((log + [line]).suffix(4))
    }

    /// Unlike the titles you see elsewhere, no two are the same.
    static func title(of act: Act) -> String {
        if case .gift(let gift) = act { return "Gift: \(gift.title)" }
        return faces.first { $0.act == act }?.title ?? act.title
    }
}

/// Buttons work on the first click, although the panel is never in front.
private final class BenchHost: NSHostingView<TestBenchView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private struct TestBenchView: View {
    @ObservedObject var bench: TestBench

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            transport
            Divider()
            acts("Tricks", TestBench.tricks.map { ($0.title, $0) })
            acts("Faces", TestBench.faces)
            section("Toys and gifts") {
                ForEach(Act.toys, id: \.self) { act in button(act.title) { bench.play(act) } }
                gifts("Gift", Act.gift)
                gifts("Theft", Act.theft)
            }
            section("In the corner") {
                ForEach(Nap.allCases, id: \.self) { nap in
                    button(nap.title) { bench.lieDown(nap, isShort: false) }
                    button("\(nap.title), Short") { bench.lieDown(nap, isShort: true) }
                }
                button("Get Up") { bench.getUp() }
            }
            section("Its own idea") {
                button("Let It Choose") { bench.play(nil) }
                button("Unprompted") { bench.wander() }
                button("Lie in Wait") { bench.lieInWait() }
            }
            Divider()
            pretences
        }
        .controlSize(.small)
        .padding(12)
        .frame(width: 400)
        .fixedSize()
    }

    private var transport: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(bench.status).font(.headline).lineLimit(1)
                Spacer()
                Button("Again") { bench.playAgain() }.disabled(!bench.canPlayAgain)
                Button("Stop") { bench.stop() }
            }
            HStack {
                Picker("Speed", selection: $bench.choices.speed) {
                    Text("0.1×").tag(0.1)
                    Text("0.25×").tag(0.25)
                    Text("0.5×").tag(0.5)
                    Text("1×").tag(1.0)
                }
                .pickerStyle(.segmented)
                Toggle("Pause", isOn: $bench.isPaused).toggleStyle(.button)
                Button("Step") { bench.step() }.help("One sixtieth of a second")
            }
            HStack {
                Picker("Wait", selection: $bench.delay) {
                    Text("None").tag(0.0)
                    Text("1 s").tag(1.0)
                    Text("3 s").tag(3.0)
                }
                .pickerStyle(.segmented)
                .help("Time to move the cursor to where you want the cat")
                Toggle("Repeat", isOn: $bench.repeats)
            }
            Text((bench.log + Array(repeating: " ", count: 4)).prefix(4).joined(separator: "\n"))
                .font(.caption.monospaced()).foregroundStyle(.secondary)
        }
    }

    private var pretences: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
            GridRow {
                choice("Coat", $bench.choices.coat, Coat.allCases.map { ($0 == .tiger ? "Tiger" : $0.title, $0) })
                choice("Paw", $bench.choices.pawStyle, PawStyle.allCases.map { ($0.title, $0) })
            }
            GridRow {
                choice("Edge", $bench.choices.pretence.edge, Edge.allCases.map { ("\($0)".capitalized, $0) })
                choice("Temper", $bench.choices.temperament, Temperament.allCases.map { ($0.title, $0) })
            }
            GridRow {
                choice("Costume", $bench.choices.pretence.costume,
                       [("None", Costume?.none)] + Costume.allCases.map { ($0.rawValue.capitalized, Costume?.some($0)) })
                choice("Size", $bench.choices.size, [("Smallest", Preferences.sizes.lowerBound), ("Default", Preferences.Default.size),
                                                     ("Largest", Preferences.sizes.upperBound)])
            }
            GridRow {
                choice("Time", $bench.choices.pretence.hour, [("Noon", 12), ("Midnight", 0)])
                choice("Motion", $bench.choices.pretence.isCalm, [("Full", false), ("Reduced", true)])
            }
            GridRow {
                choice("Corner", $bench.choices.corner, Corner.allCases.map { ($0.title, $0) })
                choice("Cushion", $bench.choices.cushion, [("Yes", true), ("No", false)])
            }
            GridRow {
                Toggle("Answer every double-click", isOn: $bench.choices.alwaysReacts).gridCellColumns(2)
                Toggle("Write in the Diary", isOn: $bench.choices.pretence.keepsDiary).gridCellColumns(2)
            }
        }
    }

    /// Two cells: what it is, and what to make of it.
    @ViewBuilder
    private func choice<Value: Hashable>(_ title: String, _ selection: Binding<Value?>, _ options: [(String, Value)]) -> some View {
        Text(title)
        Picker(title, selection: selection) {
            Text("As usual").tag(Value?.none)
            Divider()
            ForEach(options, id: \.1) { Text($0.0).tag(Value?.some($0.1)) }
        }
        .labelsHidden()
    }

    private func acts(_ title: String, _ acts: [(title: String, act: Act)]) -> some View {
        section(title) {
            ForEach(acts, id: \.act) { item in button(item.title) { bench.play(item.act) } }
        }
    }

    private func gifts(_ title: String, _ act: @escaping (Gift) -> Act) -> some View {
        Menu(title) {
            ForEach(Gift.allCases, id: \.self) { gift in Button(gift.title) { bench.play(act(gift)) } }
        }
    }

    private func section(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            LazyVGrid(columns: columns, spacing: 6, content: content)
        }
    }

    private func button(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).lineLimit(1).frame(maxWidth: .infinity) }
    }
}
