import AppKit

// CatPaw — a cat lives behind the edge of your screen.
//
//   CatPaw                    run as a menu-bar app
//   CatPaw play <move> [x y]  perform one move at the cursor (or a point), then quit
//   CatPaw render <folder>    draw every move to image files, no window
//   CatPaw icon <file> <px>   draw the app icon

private func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(64)
}

let app = NSApplication.shared
let delegate = AppDelegate()
let arguments = CommandLine.arguments.dropFirst()

switch arguments.first {
case "render":
    guard let folder = arguments.dropFirst().first else { fail("usage: CatPaw render <folder>") }
    try PreviewRenderer.render(to: URL(filePath: folder))
    exit(0)
case "icon":
    guard let file = arguments.dropFirst().first, let pixels = arguments.dropFirst(2).first.flatMap(Int.init)
    else { fail("usage: CatPaw icon <file> <pixels>") }
    try PreviewRenderer.write(PreviewRenderer.icon(pixels: pixels), to: URL(filePath: file))
    exit(0)
case "play":
    guard let move = arguments.dropFirst().first.flatMap(Move.init) else {
        fail("usage: CatPaw play <\(Move.allCases.map(\.rawValue).joined(separator: "|"))>")
    }
    let point = arguments.dropFirst(2).prefix(2).compactMap(Double.init)
    delegate.encore = (move, point.count == 2 ? CGPoint(x: point[0], y: point[1]) : nil)
default:
    break
}

app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
app.delegate = delegate
app.run()
