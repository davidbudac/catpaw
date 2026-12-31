import SwiftUI

/// What the cat remembers on one page, and what it gave you on the other.
struct DiaryView: View {
    @ObservedObject var home: Home    // it may be writing in it right now
    var diary = Diary()

    private static let line: CGFloat = 31

    static func title(_ name: String?) -> String { name.map { "\($0)’s diary" } ?? "Diary" }

    var body: some View {
        PaperSheet(title: Self.title(Preferences.name), close: { home.close(.diary) }) {
            HStack(alignment: .top, spacing: 0) {
                memories.padding(EdgeInsets(top: 18, leading: 22, bottom: 20, trailing: 22)).frame(width: 350)
                gifts.padding(EdgeInsets(top: 18, leading: 22, bottom: 20, trailing: 22)).frame(width: 350)
            }
            .fixedSize(horizontal: false, vertical: true)
            .background { Fold() }
        }
    }

    private var memories: some View {
        let lines = diary.lines
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<max(lines.count, 10), id: \.self) { i in
                Text(i < lines.count ? lines[i] : " ").font(.paper(14)).lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: Self.line, alignment: .leading)
                    .overlay(alignment: .bottom) { Paint.rule.frame(height: 1.5) }
                    .accessibilityHidden(i >= lines.count)
            }
        }
    }

    private var gifts: some View {
        let missing = Gift.allCases.count - diary.keepsakes.count
        return VStack(alignment: .leading, spacing: 15) {
            Title("Things \(Preferences.name ?? "your cat") gave you").fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 4), spacing: 10) {
                ForEach(Gift.allCases, id: \.self) { gift in
                    let n = diary.count(gift)
                    VStack(spacing: 4) {
                        Picture.gift(gift, isFound: n > 0).resizable().scaledToFit().background(Paint.deep, in: .rect(cornerRadius: 13))
                        Text(n == 0 ? "?" : n == 1 ? gift.title : "\(gift.title) × \(n)")
                            .font(.paper(11.5, bold: true)).foregroundStyle(n == 0 ? Paint.soft : Paint.ink)
                            .multilineTextAlignment(.center).lineSpacing(-2).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isImage)
                    .accessibilityLabel(n == 0 ? "Not found yet" : n == 1 ? gift.title : "\(gift.title), \(n) of them")
                }
            }
            Text(missing == 0 ? "That is all of them. It keeps bringing more anyway." : "\(missing) more to find. They come sooner if you pet the cat.")
                .font(.paper(12.5)).foregroundStyle(Paint.soft).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Where the two pages meet.
struct Fold: View {
    var body: some View {
        LinearGradient(colors: [Paint.shade.opacity(0.1), .clear], startPoint: .leading, endPoint: .trailing).frame(width: 20).frame(maxHeight: .infinity).offset(x: 10)
    }
}
