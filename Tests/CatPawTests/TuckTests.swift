import XCTest
@testable import CatPaw

final class TuckTests: XCTestCase {
    private let away = CGPoint(x: 400, y: 500)

    private func player(face: Bool, _ temperament: Temperament = .feline, toward cursor: CGPoint = CGPoint(x: 60, y: 200)) -> TuckPlayer {
        var rng = SeededGenerator(seed: 1)
        return TuckPlayer(edge: .top, toward: cursor, showsFace: face, temperament: temperament, using: &rng)
    }

    func testTheMouseEndsUpUnderTheCat() {
        for temperament in Temperament.allCases {
            for x in [-60.0, 60] {
                for face in [false, true] {
                    var player = player(face: face, temperament, toward: CGPoint(x: x, y: 200))
                    let start = player.spot
                    XCTAssertEqual(start.x < 0, x < 0, "on your side")
                    var last = start
                    while !player.hasLeft, player.time < 15 {
                        player.advance(1.0 / 60, cursor: away)
                        XCTAssertLessThan(hypot(player.spot.x - last.x, player.spot.y - last.y), 25, "the mouse is pulled, it doesn't jump")
                        last = player.spot
                    }
                    XCTAssertTrue(player.isFinished)
                    XCTAssertLessThan(player.spot.y, -20, "\(temperament) \(face) left the mouse behind")
                    XCTAssertNil(player.dropped)
                }
            }
        }
    }

    func testTheFaceOnlyComesFromAboveAndNotEveryTime() {
        for edge in Edge.allCases {
            var rng = SeededGenerator(seed: 5)
            let faces = (0..<100).filter { _ in
                TuckPlayer(edge: edge, toward: .zero, temperament: .feline, using: &rng).face != nil
            }.count
            XCTAssertTrue(edge == .top ? (30...70).contains(faces) : faces == 0, "\(edge): \(faces)")
        }
    }

    func testAClickOnThePawMakesItDropTheMouse() {
        for face in [false, true] {
            var player = player(face: face)
            while player.time < (face ? 2.5 : 1.5) { player.advance(1.0 / 60, cursor: away) }
            player.poke(at: CGPoint(x: -300, y: 300))
            XCTAssertNil(player.dropped, "that was nowhere near")
            let shoulder: Double = face ? 26 : 18
            // The toes, clear of the chin.
            let toes = CGPoint(x: shoulder + player.body.pose.x, y: player.body.pose.y + 25)
            XCTAssertFalse(player.catchesClick(at: toes), "clicks on a paw go through")
            player.poke(at: toes)
            XCTAssertNotNil(player.dropped)
            let spot = player.spot, clicked = player.time
            while !player.isFinished, player.time < 10 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertLessThan(player.time - clicked, 2)
            XCTAssertEqual(player.spot, spot, "it stays where it was dropped")
            XCTAssertTrue(player.isFinished)
        }
    }

    func testPettingMakesItForgetTheMouse() {
        var player = player(face: true)
        while player.time < 3 {
            player.advance(1.0 / 60, cursor: player.time < 0.6 ? away : CGPoint(x: 20 * sin(player.time * 13), y: 80))
        }
        XCTAssertTrue(player.isPurring)
        XCTAssertEqual(player.collectHappenings(), [.petted])
        XCTAssertNotNil(player.dropped)
        while !player.isFinished, player.time < 15 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertTrue(player.isFinished)
    }
}
