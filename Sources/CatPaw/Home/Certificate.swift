import SwiftUI

/// The first thing anyone sees of the app: somebody has to sign for the cat.
struct CertificateView: View {
    let look: Look
    let isCalm: Bool
    let adopt: (Coat, String?) -> Void
    @State var coat: Coat
    @State var name: String
    @State var isStamped = false
    @FocusState private var isNaming: Bool

    /// How long the stamp gets to be admired.
    static let ceremony = 1.5

    var body: some View {
        HStack(spacing: 26) {
            ZStack(alignment: .bottom) {
                Scenery(sky: .morning)
                Portrait(look: Look(coat: coat, style: look.style, costume: look.costume), size: 0.0035, isCalm: isCalm)
            }
            .frame(width: 228, height: 330)
            .clipShape(.rect(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Paint.skyLine, lineWidth: 2).allowsHitTesting(false) }
            .overlay(alignment: .bottomTrailing) { stamp.offset(x: 34, y: 16) }
            .zIndex(1)
            VStack(alignment: .leading, spacing: 13) {
                Title("Certificate of adoption", size: 24)
                Text("From today this cat may live behind the edge of your Mac’s screen. It could use a name, not that it will answer to it.")
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 7) {
                    Caption(title: "Name")
                    NameField(name: $name, isFocused: $isNaming, onSubmit: sign)
                }
                VStack(alignment: .leading, spacing: 7) {
                    Caption(title: "Coat", value: coat.title)
                    CoatTray(coat: $coat)
                }
                HStack(spacing: 14) {
                    Button(action: sign) { Text(Preferences.named(name).map { "Adopt \($0)" } ?? "Adopt this cat").truncationMode(.tail).frame(maxWidth: 170).fixedSize() }
                        .buttonStyle(.ginger).keyboardShortcut(.defaultAction)
                    Text("Afterwards, look for the paw in the menu bar.").font(.paper(12.5)).foregroundStyle(Paint.soft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 3)
            }
            .allowsHitTesting(!isStamped)
        }
        .padding(26)
        .frame(width: 680)
        .background(Handle())
        .background { RoundedRectangle(cornerRadius: 17).strokeBorder(Paint.gingerSoft, lineWidth: 2).padding(11) }
        .modifier(Paper(radius: 26))
        .onAppear { isNaming = true }
    }

    private func sign() {
        guard !isStamped else { return }
        isNaming = false
        withAnimation(isCalm ? .easeOut(duration: 0.2) : .spring(duration: 0.34, bounce: 0.35)) { isStamped = true }
        let name = Preferences.named(name)
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.ceremony) { adopt(coat, name) }
    }

    /// Official, as these things go.
    private var stamp: some View {
        ZStack {
            Circle().fill(Paint.paper.opacity(0.86))
            Circle().inset(by: 3).stroke(lineWidth: 5)
            Circle().inset(by: 12).stroke(lineWidth: 2)
            PawMark().frame(width: 66, height: 66)
        }
        .foregroundStyle(Color(0xD8453F))
        .frame(width: 118, height: 118)
        .rotationEffect(.degrees(isStamped || isCalm ? 14 : -6))
        .scaleEffect(isStamped || isCalm ? 1 : 2.2)
        .opacity(isStamped ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(!isStamped).accessibilityLabel("Stamped")
    }
}
