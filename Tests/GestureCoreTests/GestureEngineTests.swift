import XCTest
@testable import GestureCore

final class GestureEngineTests: XCTestCase {
    // Surface du MacBook Air M2.
    let w = 121.94, h = 74.08
    lazy var engine = GestureEngine(width: w, height: h)

    /// Joue une suite de positions à 100 images/s, puis lève le doigt.
    func play(_ points: [(Double, Double)], allowStart: Bool = true) -> [GestureEvent] {
        var out: [GestureEvent] = [], t = 0.0
        for p in points {
            out += engine.process([Contact(id: 1, x: p.0, y: p.1)], at: t, allowStart: allowStart)
            t += 0.01
        }
        return out + engine.process([], at: t)
    }
    func line(_ a: (Double, Double), _ b: (Double, Double), n: Int = 40) -> [(Double, Double)] {
        (0...n).map { let k = Double($0) / Double(n); return (a.0 + (b.0 - a.0) * k, a.1 + (b.1 - a.1) * k) }
    }
    func travel(_ e: [GestureEvent]) -> Double {
        e.reduce(0) { if case .slideMoved(_, let d) = $1 { return $0 + d }; return $0 }
    }

    func testLeftSlideUp() {
        let e = play(line((3, 10), (3, 50)))
        XCTAssertTrue(e.contains(.slideBegan(.left)))
        XCTAssertEqual(e.last, .slideEnded(.left))
        XCTAssertEqual(travel(e), 37, accuracy: 1.1)
    }
    func testRightSlideDown() {
        let e = play(line((w - 3, 50), (w - 3, 10)))
        XCTAssertTrue(e.contains(.slideBegan(.right)))
        XCTAssertLessThan(travel(e), -30)
    }
    func testSlideFromCornerIsSlideNotTap() {
        let e = play(line((3, h - 2), (3, 30)))
        XCTAssertTrue(e.contains(.slideBegan(.left)))
        XCTAssertFalse(e.contains(.cornerTapped(.topLeft)))
    }
    func testSlideSurvivesSidewaysDrift() {
        let e = play(line((3, 10), (3, 30)) + line((3, 30), (20, 60)))
        XCTAssertGreaterThan(travel(e), 45)
    }
    func testCornerTaps() {
        XCTAssertEqual(play(Array(repeating: (5, h - 5), count: 10)), [.touchBegan, .cornerTapped(.topLeft)])
        XCTAssertEqual(play(Array(repeating: (w - 5, h - 5), count: 10)), [.touchBegan, .cornerTapped(.topRight)])
    }
    func testLongPressBottomCornerAndCenterDoNothing() {
        XCTAssertEqual(play(Array(repeating: (5, h - 5), count: 60)), [.touchBegan])
        XCTAssertEqual(play(Array(repeating: (5, 5), count: 10)), [.touchBegan])
        XCTAssertEqual(play(Array(repeating: (60, 40), count: 10)), [.touchBegan])
    }
    func testPointerMovementsDoNothing() {
        XCTAssertEqual(play(line((60, 10), (60, 60))), [.touchBegan])   // centre
        XCTAssertEqual(play(line((60, 40), (2, 40)) + line((2, 40), (2, 70))), [.touchBegan]) // arrive au bord
        XCTAssertEqual(play(line((3, 40), (60, 40))), [.touchBegan])    // part du bord à l'horizontale
    }
    func testTopSwipes() {
        XCTAssertEqual(play(line((40, h - 3), (90, h - 4), n: 20)), [.touchBegan, .topSwiped(.right), .topSwipeEnded])
        XCTAssertEqual(play(line((90, h - 3), (30, h - 4), n: 20)), [.touchBegan, .topSwiped(.left), .topSwipeEnded])
        // Départ dans un coin : ni appui sur le coin, ni glissement vertical.
        XCTAssertEqual(play(line((3, h - 3), (50, h - 3), n: 20)), [.touchBegan, .topSwiped(.right), .topSwipeEnded])
    }
    func testTopMovementsThatAreNotSwipes() {
        XCTAssertEqual(play(line((40, h - 3), (90, h - 3), n: 200)), [.touchBegan]) // lent
        XCTAssertEqual(play(line((40, h - 3), (50, h - 3), n: 10)), [.touchBegan])  // court
        XCTAssertEqual(play(line((40, h - 3), (80, h - 18), n: 20)), [.touchBegan]) // s'écarte du bord
        XCTAssertEqual(play(line((40, h - 15), (90, h - 15), n: 20)), [.touchBegan]) // pas au bord
    }
    func testTopSwipeCanBeDisabled() {
        engine.config.topSwipeEnabled = false
        XCTAssertEqual(play(line((40, h - 3), (90, h - 3), n: 20)), [.touchBegan])
    }
    func testTypingBlocksStart() {
        XCTAssertEqual(play(line((3, 10), (3, 50)), allowStart: false), [.touchBegan])
    }
    func testSecondFingerCancels() {
        let a = Contact(id: 1, x: 3, y: 20), b = Contact(id: 2, x: 25, y: 20)
        _ = engine.process([a], at: 0)
        XCTAssertEqual(engine.process([a, b], at: 0.01), [])
        XCTAssertEqual(engine.process([Contact(id: 1, x: 3, y: 60)], at: 0.1), [])
        XCTAssertEqual(engine.process([], at: 0.2), [])
    }
    func testSecondFingerEndsSlide() {
        _ = engine.process([Contact(id: 1, x: 3, y: 20)], at: 0)
        _ = engine.process([Contact(id: 1, x: 3, y: 30)], at: 0.05)
        let e = engine.process([Contact(id: 1, x: 3, y: 31), Contact(id: 2, x: 50, y: 31)], at: 0.06)
        XCTAssertEqual(e, [.slideEnded(.left)])
    }
    func testPhysicalClickFiresOnce() {
        let p = Contact(id: 1, x: w - 4, y: h - 4)
        _ = engine.process([p], at: 0)
        XCTAssertEqual(engine.claimClick(at: 0.1), .topRight)
        XCTAssertNil(engine.claimClick(at: 0.11))
        XCTAssertEqual(engine.process([], at: 0.15), [])
    }
}
