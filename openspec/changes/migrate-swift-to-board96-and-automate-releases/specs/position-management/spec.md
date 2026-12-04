## ADDED Requirements

### Requirement: Canonical Board96 interchange
The Swift library SHALL expose validated import and export of the canonical 96-byte portable Board96 format using the pinned Rust engine; it SHALL NOT treat raw native storage or padding as the serialized format.

#### Scenario: Cross-language interchange
- **WHEN** a valid Rust or JavaScript Board96 fixture is imported and exported
- **THEN** canonical bytes, legal moves, hashes, clocks and castling state match the shared fixture

#### Scenario: Invalid portable bytes
- **WHEN** malformed or invalid Board96 bytes are supplied
- **THEN** the API returns a structured error without undefined behavior, corruption or process termination

### Requirement: Native API parity
Swift SHALL use the current pinned native Rust API for all chess semantics without a legacy 144-byte board or separate chess engine.

#### Scenario: Native null move
- **WHEN** Swift performs a supported null move
- **THEN** counters, turn, en passant and hashes match native Rust including the corrected fullmove semantics
