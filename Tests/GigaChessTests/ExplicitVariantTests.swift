import XCTest
import Foundation
@testable import GigaChess

final class ExplicitVariantTests: XCTestCase {
    func testSharedExplicitVariantVectors() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "explicit-variant-v1", withExtension: "tsv", subdirectory: "Fixtures"))
        let rows = try String(contentsOf: url, encoding: .utf8).split(separator: "\n")
        for row in rows where !row.hasPrefix("#") {
            let f = row.split(separator: "\t")
            XCTAssertEqual(f.count, 4)
            guard f.count == 4 else { continue }
            let fen = String(f[0])
            let variant: Variant = f[1] == "chess960" ? .chess960 : .standard
            let old = try Board(fen: fen)
            let original = try old.board96()
            XCTAssertEqual(old.isChess960, f[3] == "1", String(row))
            if f[2] == "0" {
                XCTAssertThrowsError(try Board(fen: fen, variant: variant), String(row))
                XCTAssertThrowsError(try old.withVariant(variant), String(row))
                continue
            }
            var b = try Board(fen: fen, variant: variant)
            XCTAssertEqual(b.variant, variant)
            var expected = original
            expected[78] = variant.rawValue
            XCTAssertEqual(try b.board96(), expected)
            XCTAssertEqual(try old.withVariant(variant).board96(), expected)
            XCTAssertEqual(try old.board96(), original)
            XCTAssertEqual(b.zobrist, old.zobrist)
            XCTAssertEqual(b.repetitionKey, old.repetitionKey)
            XCTAssertEqual(try Board(board96: expected).variant, variant)
            XCTAssertEqual(b.legalMoveCount, old.legalMoveCount)
            for move in b.legalMoves() + (b.isLegal(.null) ? [.null] : []) {
                let undo = try b.play(move)
                XCTAssertEqual(b.variant, variant)
                b.unmake(move, undo: undo)
                XCTAssertEqual(try b.board96(), expected)
            }
        }
    }
}
