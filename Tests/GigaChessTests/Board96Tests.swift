import XCTest
@testable import GigaChess

final class Board96Tests: XCTestCase {
    func testPortableRoundTripAndNullMoves() throws {
        var b = Board()
        let initial = try b.board96()
        XCTAssertEqual(initial.count, 96)
        XCTAssertEqual(try Board(board96: initial), b)
        XCTAssertThrowsError(try Board(board96: Array(initial.dropLast())))
        var bad = initial
        bad[0] = 255
        XCTAssertThrowsError(try Board(board96: bad))
        XCTAssertEqual(Move(uci: "0000"), .null)
        XCTAssertEqual(Move.null.uci, "0000")
        XCTAssertTrue(b.isLegal(.null))
        XCTAssertFalse(b.legalMoves().contains(.null))
        let a = try b.makeNullMove()
        XCTAssertEqual(b.turn, .black)
        XCTAssertEqual(b.fullmoveNumber, 1)
        let c = try b.play(.null)
        XCTAssertEqual(b.turn, .white)
        XCTAssertEqual(b.fullmoveNumber, 2)
        b.unmake(.null, undo: c)
        try b.unmakeNullMove(a)
        XCTAssertEqual(try b.board96(), initial)
    }
}
