# Implementation tasks

## 1. Audit and contract
- [ ] Verify published Rust 0.3.1 crate checksum, release source and native API; inventory FFI/Swift deltas, including null moves and Board96.
- [ ] Measure Board/Undo layout on supported targets; define one version/ABI source of truth and migration policy.
- [ ] Establish baseline Swift 0.1.2 correctness/performance and inspect existing CI, package tag and release asset.

## 2. Implement native parity
- [x] Upgrade exact Cargo dependency and lockfile; update FFI layout, C header, Swift types and build scripts together.
- [x] Implement portable Board96 validated import/export; share Rust/JS golden fixtures; never expose native padding as wire bytes.
- [ ] Bring all applicable current native methods, moves2, null moves, hashes, SAN/FEN and Chess960 behavior to parity; remove obsolete compatibility paths.
- [ ] Audit FFI memory safety, pointer/buffer contracts, error conversion and Swift concurrency; document public API with DocC.

## 3. Build and validate
- [ ] Run Rust FFI tests, header/symbol/size/alignment checks, Swift unit tests, perft, Chess960, randomized replay, malformed input, Board96 cross-language and null-move regression gates.
- [ ] Build XCFramework for all supported Apple slices, verify architecture list and test macOS/iOS simulator consumers.
- [ ] Benchmark old Swift, new Swift and pinned native Rust on matched workloads; archive reproducible measurements and honest performance tables.

## 4. Automated upstream releases
- [x] Add stable crate release polling/manual dispatch, exact pin update and deduplicated PR generation.
- [ ] Gate compatible upgrades on CI and protection; halt incompatible changes with actionable reports; use least-privilege credentials and concurrency controls.
- [ ] Implement staged idempotent XCFramework build, checksum, asset upload, manifest update, external SPM consumer test and matching semantic version publication.
- [ ] Exercise success, duplicate, incompatible ABI, failed upload and recovery paths without publishing a test release to the production tag namespace.
- [ ] Publish v0.3.1 only after full acceptance, verify GitHub release, artifact checksum, SPM consumer and final docs.

## 5. Repository discoverability and branding
- [x] Copy official GigaChess logo from the Rust repo, byte-identical.
- [ ] Use official logo in polished README and consistent social preview; include concise positioning, badges, working installation/example, supported features/platforms and ecosystem links.
- [ ] Update repository description and relevant GitHub topics; verify discoverability, no unsupported PGN or fastest claims.
- [ ] Audit semantic release tags, release notes, license, package metadata, README links and contributor documentation.
- [ ] Verify metadata live; document any social-preview action requiring owner UI.

## 6. Acceptance
- [ ] All relevant tests and CI green, no hidden compatibility path, no regression in canonical Board96/moves2 semantics, no unsupported release claim.
- [ ] Verify real Swift v0.3.1 SPM installation and Rust engine parity; archive evidence and synchronize normative OpenSpec requirements.

## Implementation evidence (candidate, not released)

- Rust 0.3.1 downloaded from crates.io; locked dependency and checksum; native Board 96 bytes/alignment 32, Undo 24 bytes on Linux x86_64. Apple compile-time guards and source ABI fingerprint configured.
- Rust FFI release tests 7/7, including randomized 500-ply parity, null-move restoration and shared Board96 golden vectors; JS and Rust fixture bytes identical. Swift tests include the same fixtures and null-move regression.
- C header syntax, 37 FFI symbol names, Rust benchmark compilation and pin consistency verified.
- Release synchronization, staged asset and external consumer workflows implemented; safety smoke tests passed locally; actual GitHub end-to-end validation outstanding.
- README candidate redesign, official logo and social-preview asset, MIT license, repository description and 16 search topics updated. GitHub social-preview upload requires repository settings UI; asset is ready.
- PR #1 is the migration candidate. Do not merge or publish until Apple CI, benchmark and downloaded binary consumer gates succeed. Full API inventory and same-runner historical benchmark comparison remain open.
