import XCTest
import Foundation
@testable import GigaChess

final class Board96Tests: XCTestCase {
    func testPortableRoundTripAndNullMoves() throws {
        var b = Board()
        XCTAssertEqual(b.legalMoveCount, 20)
        XCTAssertEqual(b.fullZobrist, b.zobrist)
        XCTAssertEqual(b.repetitionKey, b.zobrist)
        XCTAssertEqual(b.occupied.nonzeroBitCount, 32)
        XCTAssertEqual(b.occupancy(.white).nonzeroBitCount, 16)
        XCTAssertEqual(b.pieceBitboard(color: .white, role: .pawn).nonzeroBitCount, 8)
        XCTAssertEqual(b.castlingRookSquare(0), 7)
        XCTAssertNil(b.castlingRookSquare(4))
        XCTAssertFalse(b.isChess960)
        XCTAssertEqual(b.checkers, 0)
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
    func testCrossLanguageGoldenVectors() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "board96-v1", withExtension: "tsv", subdirectory: "Fixtures"))
        let rows = try String(contentsOf: url, encoding: .utf8).split(separator: "\n")
        func hex(_ bytes: [UInt8]) -> String {
            bytes.map { String(format: "%02x", $0) }.joined()
        }
        for row in rows where !row.hasPrefix("#") {
            let fields = row.split(separator: "\t", omittingEmptySubsequences: false)
            XCTAssertEqual(fields.count, 5)
            guard fields.count == 5 else { continue }
            var board = try Board(fen: String(fields[1]))
            let before = try board.board96()
            XCTAssertEqual(hex(before), String(fields[3]), String(fields[0]))
            XCTAssertEqual(try Board(board96: before), board)
            let word = try XCTUnwrap(UInt16(fields[2], radix: 16))
            let move = Move(word: word)
            let undo = try board.play(move)
            XCTAssertEqual(hex(try board.board96()), String(fields[4]), String(fields[0]))
            board.unmake(move, undo: undo)
            XCTAssertEqual(try board.board96(), before)
        }
    }
}
