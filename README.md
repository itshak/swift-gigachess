<p align="center"><img src="assets/logo.png" alt="GigaChess" width="180"></p>

# GigaChess for Swift

[![MIT License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Swift 6](https://img.shields.io/badge/Swift-6-orange.svg)](https://www.swift.org/)
[![CI](https://github.com/itshak/swift-gigachess/actions/workflows/ci.yml/badge.svg)](https://github.com/itshak/swift-gigachess/actions/workflows/ci.yml)

**High-performance, MIT-licensed chess library for Swift, iOS and macOS.**

Native Rust performance with a compact Swift value-type API. Generate legal moves, play and undo moves, work with FEN and SAN, replay compact moves2 game streams, and access Polyglot hashes without installing a Rust toolchain.

## Features

- Native [GigaChess Rust](https://github.com/itshak/gigachess-rs) engine via a thin C ABI, with no second chess implementation.
- Swift 6 value semantics and Sendable types; caller-owned board storage and allocation-free legal-move buffer access.
- Standard chess and Chess960 castling, legal move generation, perft, SAN/FEN and moves2 movetext conversion.
- Prebuilt XCFramework for Apple platforms: macOS 13+ and iOS 16+, currently Apple Silicon.
- Permissive [MIT license](LICENSE).

## New: Board96 modernization

The [Rust 0.3.1 upgrade](https://github.com/itshak/swift-gigachess/pull/1) is implemented in a release candidate. Local Rust FFI validation has passed; Apple CI, binary distribution and semantic release publication are pending.

| Feature | Current published binary | 0.3.1 candidate |
|---|---|---|
| Native Rust engine | 0.1.2 | 0.3.1 |
| Native board storage | 144 bytes | 96 bytes (33% smaller) |
| Portable Board96 interchange | — | Rust / Swift / JavaScript |
| Null moves | — | Canonical moves2 0xffff, UCI 0000 |
| FIDE repetition key | — | Yes |
| Bitboard queries | Limited | Extended |
| Upstream release synchronization | Manual | Automated gated pipeline |

The candidate includes shared golden fixtures, validated Board96 import/export, native ABI guards and null-move counter tests. Its planned XCFramework adds Intel macOS and simulator slices, subject to Apple validation.

## Installation

Requires Swift 6 / Xcode 16 or newer. The current working manifest references the existing Rust 0.1.2 binary. Until the first semantic Swift release is published, pin this source revision in Swift Package Manager:

```swift
dependencies: [
    .package(
        url: "https://github.com/itshak/swift-gigachess.git",
        revision: "512df661b604ea3168a2e255f0557ec3bc4671e8"
    ),
],
targets: [
    .target(name: "MyApp", dependencies: [
        .product(name: "GigaChess", package: "swift-gigachess")
    ]),
]
```

SPM downloads the prebuilt XCFramework using its published checksum. No Rust compiler is required for consumers. The planned semantic package tag is v0.3.1; it is not available yet.

## Quick start

```swift
import GigaChess

var board = Board()
let move = try board.move(fromSan: "e4")
let undo = try board.play(move)
print(try board.fen())
board.unmake(move, undo: undo)

board.withLegalMoves { moves in
    print(moves.count) // 20
}
print(board.perft(depth: 3)) // 8902
```

## Board96 interoperability (0.3.1 candidate)

```swift
var board = Board()
let bytes = try board.board96()
let restored = try Board(board96: bytes)
let undo = try board.makeNullMove()
try board.unmakeNullMove(undo)
```

The portable representation is validated by Rust and shared across GigaChess libraries. Native opaque storage is not a serialization format.

## Performance

Historical measurements on macOS arm64 CI (September 15, 2026, Rust 0.1.2):

| Workload | Native Rust | Swift |
|---|---:|---:|
| Perft depth 5 | 12.32 ms | 10.92 ms |
| Move generation fill | 112.3 ns | 142.7 ns |
| Make/unmake | 26.6 ns | 22.1 ns |
| SAN rendering | 58.2 ns | 107.6 ns |

These are indicative same-runner measurements, not guaranteed speedups. See [all historical benchmark results and caveats](Benchmarks/README.md). New 0.3.1 measurements are pending; no unsupported performance claims are made.

## Architecture and development

The native engine owns chess rules and move semantics. Swift owns value storage and buffers. Castling uses canonical king-to-rook moves (e.g. e1h1), with standard SAN O-O and O-O-O. The library is a chess rules and move-generation library, not a playing/search engine or a complete PGN parser.

See the [modernization OpenSpec](openspec/changes/migrate-swift-to-board96-and-automate-releases/proposal.md) for the migration and automated release design. Future stable Rust releases will be evaluated through compatibility, correctness, benchmark and real Swift consumer gates before publication.

## GigaChess ecosystem

- [GigaChess Rust](https://github.com/itshak/gigachess-rs) — native core.
- [GigaChess JavaScript / TypeScript](https://github.com/itshak/gigachess) — JavaScript chess library.
- **GigaChess Swift** — native Apple-platform wrapper.

## License

[MIT](LICENSE).

## ForcePly ecosystem

[ForcePly](https://github.com/forceply) develops interoperable chess infrastructure:
[GigaChess Rust](https://github.com/itshak/gigachess-rs) and
[TypeScript](https://github.com/itshak/gigachess) provide chess rules and compact board representations;
[ChessDB](https://github.com/forceply/chessdb) defines shared database contracts;
[CBVault](https://github.com/itshak/cbvault), [PlyByte](https://github.com/forceply/plybyte)
and [ScidVault](https://github.com/forceply/scidvault) provide native database implementations
at their respective published or development stages.
[PlyBridge](https://github.com/itshak/plybridge) is a conversion application in development.
Each project has independent release and qualification criteria.
