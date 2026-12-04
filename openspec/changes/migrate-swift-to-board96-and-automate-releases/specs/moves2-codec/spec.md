## ADDED Requirements

### Requirement: Shared moves2 wire parity
The Swift wrapper SHALL preserve the canonical Rust and JavaScript moves2 wire representation and replay semantics without a parallel encoding.

#### Scenario: Shared replay fixture
- **WHEN** Swift replays a cross-language moves2 fixture
- **THEN** every observed position and canonical Board96 output agrees with the pinned Rust engine
