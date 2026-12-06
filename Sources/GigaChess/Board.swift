// Board.swift — value-type chess position over the native `gigachess` engine.
// `Board` is a Swift struct holding Swift-owned 96-byte storage
// (layout-identical to the Copy Rust board): assignment and parameter passing
// snapshot bit-for-bit (search-stack safe). All FFI traffic bridges through
// scoped pointer rebinding, so Swift 6 `Sendable` holds by checking.
// No heap allocation, no deinit/free, no opaque-pointer handles.
//
// Hot paths are zero-alloc: `withLegalMoves` (visitor), caller-owned FEN/SAN
// buffers, UInt64-by-value Zobrist. `legalMoves()` allocates and is documented
// as the cold-path convenience.
//
// SPDX-License-Identifier: MIT
import CGigaChessFFI

/// Swift-owned 96-byte board storage, layout-identical to `GigaBoard`
/// (12 × UInt64, no padding possible). Every FFI call bridges through the
/// scoped helpers below — never a language-level struct value — so there is
/// zero field-offset coupling between Swift and Rust.
struct BoardStorage: Sendable {
    var w00: UInt64 = 0
    var w01: UInt64 = 0
    var w02: UInt64 = 0
    var w03: UInt64 = 0
    var w04: UInt64 = 0
    var w05: UInt64 = 0
    var w06: UInt64 = 0
    var w07: UInt64 = 0
    var w08: UInt64 = 0
    var w09: UInt64 = 0
    var w10: UInt64 = 0
    var w11: UInt64 = 0

    /// Scoped read-only access as `GigaBoard`.
    func withGigaBoard<R>(_ body: (UnsafePointer<GigaBoard>) throws -> R) rethrows -> R {
        try withUnsafePointer(to: self) {
            try $0.withMemoryRebound(to: GigaBoard.self, capacity: 1, body)
        }
    }

    /// Scoped mutable access as `GigaBoard`.
    mutating func withMutableGigaBoard<R>(_ body: (UnsafeMutablePointer<GigaBoard>) throws -> R) rethrows -> R {
        try withUnsafeMutablePointer(to: &self) {
            try $0.withMemoryRebound(to: GigaBoard.self, capacity: 1, body)
        }
    }
}

/// Side to move. Raw values match the engine (Black = 0, White = 1).
public enum Color: UInt8, Sendable, Hashable, CustomStringConvertible {
    /// Black to move.
    case black = 0
    /// White to move.
    case white = 1

    /// `"w"` or `"b"`.
    public var description: String { self == .white ? "w" : "b" }

    /// The opposite color.
    public var other: Color { self == .white ? .black : .white }
}

/// Piece role. Discriminants match the moves2 promo nibble
/// (0 = pawn/none, 1 = N, 2 = B, 3 = R, 4 = Q, 5 = king).
public enum Role: UInt8, Sendable, Hashable, CustomStringConvertible {
    /// Pawn (moves2 promo 0 / none).
    case pawn = 0
    /// Knight (moves2 promo 1).
    case knight = 1
    /// Bishop (moves2 promo 2).
    case bishop = 2
    /// Rook (moves2 promo 3).
    case rook = 3
    /// Queen (moves2 promo 4).
    case queen = 4
    /// King (never a promotion).
    case king = 5

    /// Uppercase piece letter.
    public var description: String {
        switch self {
        case .pawn: return "P"
        case .knight: return "N"
        case .bishop: return "B"
        case .rook: return "R"
        case .queen: return "Q"
        case .king: return "K"
        }
    }
}

/// A colored piece.
public struct Piece: Hashable, Equatable, Sendable, CustomStringConvertible {
    /// Piece color.
    public let color: Color
    /// Piece role.
    public let role: Role

    /// Creates a piece from color and role.
    public init(color: Color, role: Role) {
        self.color = color
        self.role = role
    }

    /// Mailbox code (color * 6 + role): Black 0…5, White 6…11.
    var code: UInt8 { color.rawValue * 6 + role.rawValue }

    static func fromCode(_ code: Int32) -> Piece? {
        guard (0..<12).contains(code) else { return nil }
        let color: Color = code >= 6 ? .white : .black
        guard let role = Role(rawValue: UInt8(code % 6)) else { return nil }
        return Piece(color: color, role: role)
    }

    /// FEN-style letter (uppercase for White, lowercase for Black).
    public var description: String {
        let c = role.description
        return color == .white ? c : c.lowercased()
    }
}

/// Authoritative ruleset identity, independent of active castling rights.
public enum Variant: UInt8, Sendable, Hashable {
    case standard = 0
    case chess960 = 1
}

/// A chess position (96-byte value snapshot).
public struct Board: Sendable {
    var storage: BoardStorage

    // MARK: - Construction

    init(storage: BoardStorage) {
        self.storage = storage
    }

    /// The standard starting position.
    public init() {
        var s = BoardStorage()
        s.withMutableGigaBoard { gigachess_board_startpos($0) }
        self.storage = s
    }

    /// The standard starting position (explicit spelling).
    public static func startpos() -> Board { Board() }

    /// Empty board, White to move.
    public static func empty() -> Board {
        var s = BoardStorage()
        s.withMutableGigaBoard { gigachess_board_empty($0) }
        return Board(storage: s)
    }

    /// Parse a FEN string. Throws `GigaChessError.invalidFen` (with engine
    /// detail when available) instead of trapping.
    public init(fen: String) throws {
        var s = BoardStorage()
        var detail: String?
        let status: Int32 = fen.withCString { fenPtr in
            withUnsafeTemporaryAllocation(of: CChar.self, capacity: 256) { errBuf in
                guard let base = errBuf.baseAddress else { return GIGA_E_PANICKED }
                base.pointee = 0
                let st: Int32 = s.withMutableGigaBoard {
                    gigachess_board_from_fen($0, fenPtr, base, errBuf.count)
                }
                if st != GIGA_OK, base.pointee != 0 {
                    detail = String(cString: base)
                }
                return st
            }
        }
        if status != GIGA_OK {
            if status == GIGA_E_INVALID_FEN { throw GigaChessError.invalidFen(detail) }
            if let err = GigaChessError.fromStatus(status) { throw err }
            throw GigaChessError.enginePanicked
        }
        self.storage = s
    }

    /// Parse a playable FEN with an explicit ruleset. FEN alone cannot
    /// preserve a castling-free Chess960 identity. This cold construction
    /// path uses the existing checked portable codec, not native layout.
    public init(fen: String, variant: Variant) throws {
        self = try Board(fen: fen).withVariant(variant)
    }

    /// Return a validated value snapshot with authoritative variant identity.
    /// The portable Board96 v1 variant byte is byte 78; native Rust's decoder
    /// validates active rights and all playable invariants. No hash changes.
    public func withVariant(_ variant: Variant) throws -> Board {
        var bytes = try board96()
        bytes[78] = variant.rawValue
        return try Board(board96: bytes)
    }

    public var variant: Variant { isChess960 ? .chess960 : .standard }

    /// Decode canonical Board96 v1 bytes, validated by native Rust.
    public init(board96 bytes: [UInt8]) throws {
        var s = BoardStorage()
        let status = bytes.withUnsafeBufferPointer { buf in
            s.withMutableGigaBoard { gigachess_board_from_board96($0, buf.baseAddress, buf.count) }
        }
        if let err = GigaChessError.fromStatus(status) { throw err }
        self.storage = s
    }

    /// Export the canonical 96-byte portable representation, not native memory.
    public func board96() throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 96)
        let status = bytes.withUnsafeMutableBufferPointer { buf in
            storage.withGigaBoard { gigachess_board_to_board96($0, buf.baseAddress, buf.count) }
        }
        if let err = GigaChessError.fromStatus(status) { throw err }
        return bytes
    }

    /// Make a native null move. Rejected while in check.
    public mutating func makeNullMove() throws -> Undo {
        var u = UndoStorage()
        let status = storage.withMutableGigaBoard { b in
            u.withMutableGigaUndo { gigachess_board_make_null(b, $0) }
        }
        if let err = GigaChessError.fromStatus(status) { throw err }
        return Undo(storage: u)
    }

    /// Restore a position using its matching null-move token.
    public mutating func unmakeNullMove(_ undo: Undo) throws {
        let status = storage.withMutableGigaBoard { b in
            undo.storage.withGigaUndo { gigachess_board_unmake_null(b, $0) }
        }
        if let err = GigaChessError.fromStatus(status) { throw err }
    }

    // MARK: - Queries

    /// Side to move.
    public var turn: Color {
        let raw = storage.withGigaBoard { gigachess_board_turn($0) }
        return Color(rawValue: raw) ?? .white
    }

    /// Piece on a square (0 = a1 … 63 = h8), or nil when empty.
    public func piece(at square: UInt8) -> Piece? {
        guard square < 64 else { return nil }
        let code = storage.withGigaBoard { gigachess_board_piece_at($0, square) }
        if code == 12 { return nil }
        return Piece.fromCode(code)
    }

    /// King square for a color.
    public func kingSquare(_ color: Color) -> UInt8 {
        storage.withGigaBoard { gigachess_board_king_square($0, color.rawValue) }
    }

    /// Castling-rights bitmask (bit0 WK, bit1 WQ, bit2 BK, bit3 BQ).
    public var castlingRights: UInt8 {
        storage.withGigaBoard { gigachess_board_castling_rights($0) }
    }

    /// En-passant square, or nil when none.
    public var enPassant: UInt8? {
        let ep = storage.withGigaBoard { gigachess_board_en_passant($0) }
        if ep < 0 { return nil }
        return UInt8(ep)
    }

    /// Halfmove clock.
    public var halfmoveClock: UInt16 {
        var half: UInt16 = 0
        var full: UInt16 = 0
        storage.withGigaBoard { gigachess_board_clocks($0, &half, &full) }
        return half
    }

    /// Fullmove number.
    public var fullmoveNumber: UInt16 {
        var half: UInt16 = 0
        var full: UInt16 = 0
        storage.withGigaBoard { gigachess_board_clocks($0, &half, &full) }
        return full
    }

    /// Export FEN (canonical form, incl. EP normalization). Throws only on
    /// engine panic; the 96-byte caller buffer always suffices for valid input.
    public func fen() throws -> String {
        try storage.withGigaBoard { boardPtr in
            try withUnsafeTemporaryAllocation(of: CChar.self, capacity: 128) { buf in
                guard let base = buf.baseAddress else { throw GigaChessError.enginePanicked }
                var outLen = 0
                let status = gigachess_board_to_fen(boardPtr, base, buf.count, &outLen)
                if let err = GigaChessError.fromStatus(status) { throw err }
                return String(cString: base)
            }
        }
    }

    /// True when the side to move is in check.
    public var isCheck: Bool {
        storage.withGigaBoard { gigachess_board_in_check($0) != 0 }
    }

    /// True when the side to move is checkmated (in check, no legal moves).
    /// Zero-alloc: asks the engine for the move count without materializing moves.
    public var isCheckmate: Bool {
        guard isCheck else { return false }
        return storage.withGigaBoard { gigachess_board_legal_moves($0, nil, 0) == 0 }
    }

    /// True on stalemate (no legal moves, not in check). Zero-alloc.
    public var isStalemate: Bool {
        guard !isCheck else { return false }
        return storage.withGigaBoard { gigachess_board_legal_moves($0, nil, 0) == 0 }
    }

    /// FIDE repetition-equivalence key (legal en-passant semantics).
    public var repetitionKey: UInt64 {
        storage.withGigaBoard { gigachess_board_repetition_key($0) }
    }

    /// Cached bitboard of enemy pieces checking the mover's king.
    public var checkers: UInt64 {
        storage.withGigaBoard { gigachess_board_checkers($0) }
    }

    /// Bitboard of every occupied square.
    public var occupied: UInt64 {
        storage.withGigaBoard { gigachess_board_occupied($0) }
    }

    /// Whether the position uses Chess960 castling geometry.
    public var isChess960: Bool {
        storage.withGigaBoard { gigachess_board_is_chess960($0) != 0 }
    }

    /// Count legal moves without allocating a move list.
    public var legalMoveCount: UInt32 {
        storage.withGigaBoard { gigachess_board_count_legal_moves($0) }
    }

    /// Recompute the full Polyglot hash using native Rust.
    public var fullZobrist: UInt64 {
        storage.withGigaBoard { gigachess_board_zobrist_full($0) }
    }

    /// Rook square for an active castling right (0...3 = WK/WQ/BK/BQ).
    public func castlingRookSquare(_ right: UInt8) -> UInt8? {
        let sq = storage.withGigaBoard { gigachess_board_castling_rook_square($0, right) }
        return sq < 0 ? nil : UInt8(sq)
    }

    /// Occupancy bitboard for one color.
    public func occupancy(_ color: Color) -> UInt64 {
        storage.withGigaBoard { gigachess_board_occupancy($0, color.rawValue) }
    }

    /// Bitboard for a specific color and role.
    public func pieceBitboard(color: Color, role: Role) -> UInt64 {
        storage.withGigaBoard { gigachess_board_piece_bitboard($0, color.rawValue, role.rawValue) }
    }

    // MARK: - Movegen

    /// True when the move is legal in this position.
    public func isLegal(_ move: Move) -> Bool {
        storage.withGigaBoard { gigachess_board_is_legal($0, move.word) != 0 }
    }

    /// Play a legal move, returning its Undo token. Throws
    /// `GigaChessError.illegalMove` with the board unchanged on illegal input.
    @discardableResult
    public mutating func play(_ move: Move) throws -> Undo {
        var undoStorage = UndoStorage()
        let status = storage.withMutableGigaBoard { boardPtr in
            undoStorage.withMutableGigaUndo { undoPtr in
                gigachess_board_play(boardPtr, move.word, undoPtr)
            }
        }
        if let err = GigaChessError.fromStatus(status) { throw err }
        return Undo(storage: undoStorage)
    }

    /// Unchecked make for search (caller guarantees legality).
    public mutating func makeMoveUnchecked(_ move: Move) -> Undo {
        var undoStorage = UndoStorage()
        storage.withMutableGigaBoard { boardPtr in
            undoStorage.withMutableGigaUndo { undoPtr in
                gigachess_board_make_unchecked(boardPtr, move.word, undoPtr)
            }
        }
        return Undo(storage: undoStorage)
    }

    /// Unmake a move made with `play` or `makeMoveUnchecked`.
    public mutating func unmake(_ move: Move, undo: Undo) {
        let undoCopy = undo.storage
        storage.withMutableGigaBoard { boardPtr in
            undoCopy.withGigaUndo { undoPtr in
                gigachess_board_unmake(boardPtr, move.word, undoPtr)
            }
        }
    }

    /// Hot-path visitor: enumerates legal moves with no Swift heap allocation
    /// (caller stack buffer of 256 words, mirroring native generate_visitor).
    public func withLegalMoves<R>(_ body: (UnsafeBufferPointer<Move>) throws -> R) rethrows -> R {
        try withUnsafeTemporaryAllocation(of: UInt16.self, capacity: 256) { words in
            guard let base = words.baseAddress else {
                return try body(UnsafeBufferPointer(start: nil, count: 0))
            }
            let count: Int = storage.withGigaBoard { gigachess_board_legal_moves($0, base, words.count) }
            let n = min(count, words.count)
            return try base.withMemoryRebound(to: Move.self, capacity: n) { moveBase in
                let buf = UnsafeBufferPointer(start: moveBase, count: n)
                return try body(buf)
            }
        }
    }

    /// Cold-path convenience: returns allocated `[Move]`. For hot loops use
    /// `withLegalMoves` instead (documented allocation).
    public func legalMoves() -> [Move] {
        withLegalMoves { Array($0) }
    }

    /// Perft node count (identical to native Rust perft at every depth).
    public func perft(depth: UInt32) -> UInt64 {
        storage.withGigaBoard { gigachess_board_perft($0, depth) }
    }
}

// MARK: - Equatable (observable state, never raw bytes)

extension Board: Equatable {
    public static func == (lhs: Board, rhs: Board) -> Bool {
        // Raw storage bytes MUST NOT be compared: Rust padding bytes
        // may contain padding and
        // differ between identical constructions. Compare the full
        // observable state instead. Not a hot path — search compares
        // Zobrist keys, which are part of the comparison below.
        guard lhs.turn == rhs.turn,
              lhs.castlingRights == rhs.castlingRights,
              lhs.enPassant == rhs.enPassant,
              lhs.halfmoveClock == rhs.halfmoveClock,
              lhs.fullmoveNumber == rhs.fullmoveNumber,
              lhs.zobrist == rhs.zobrist else { return false }
        guard lhs.isChess960 == rhs.isChess960 else { return false }
        for right: UInt8 in 0..<4 {
            if lhs.castlingRookSquare(right) != rhs.castlingRookSquare(right) { return false }
        }
        for sq: UInt8 in 0..<64 {
            if lhs.piece(at: sq) != rhs.piece(at: sq) { return false }
        }
        return true
    }
}

extension Board: Hashable {
    public func hash(into hasher: inout Hasher) {
        // Hash via the Zobrist key (incrementally maintained, bit-exact).
        hasher.combine(zobrist)
    }
}
