import SwiftUI

/// Something you should know about, brought by the cat.
struct Notice {
    enum Answer { case yes, no, more }
    enum Mood {
        /// Holds it up for you to read.
        case holding
        /// It isn't worth getting up for.
        case asleep
        /// Would rather not be seen with it.
        case sheepish
    }

    var mood: Mood
    var title: String
    var text: String
    var yes: String?
    /// What closing it means, too.
    var no: String
    var more: String?

    /// The same, but there is something you can do about it.
    func offering(_ yes: String) -> Notice {
        var notice = self
        notice.yes = yes
        notice.no = "Later"
        return notice
    }
}

struct NoticeView: View {
    let notice: Notice
    let look: Look
    let isCalm: Bool
    let answer: (Notice.Answer) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Portrait(look: look, size: 0.0055, sink: notice.mood == .sheepish ? 21 : 0, isAsleep: notice.mood == .asleep, isCalm: isCalm)
                .frame(width: 170, height: 118)
                .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, -14)
            VStack(alignment: .leading, spacing: 5) {
                Title(notice.title, size: 21).fixedSize(horizontal: false, vertical: true)
                Text(notice.text).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    if let yes = notice.yes { Button(yes) { answer(.yes) }.buttonStyle(.ginger).keyboardShortcut(.defaultAction) }
                    let no = Button(notice.no) { answer(.no) }.buttonStyle(.quiet)
                    if notice.yes == nil { no.keyboardShortcut(.defaultAction) } else { no.keyboardShortcut(.cancelAction) }
                }
                .padding(.top, 10)
                if let more = notice.more { Button(more) { answer(.more) }.buttonStyle(.underlined).padding(.top, 7) }
            }
            .padding(EdgeInsets(top: 17, leading: 20, bottom: 18, trailing: 20))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Handle())
            .modifier(Paper(radius: 20))
            .background { RoundedRectangle(cornerRadius: 20).fill(.black).padding(8).shadow(color: Color(0x3A2350).opacity(0.5), radius: 15, y: 15) }
            .overlay(alignment: .topTrailing) {
                if notice.mood == .holding {
                    HStack(spacing: 33) { Picture.grip(look.coat); Picture.grip(look.coat) }
                        .padding(.trailing, 6).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
        }
        .frame(width: 342)
        .padding(EdgeInsets(top: 0, leading: 40, bottom: 50, trailing: 40))
    }
}
