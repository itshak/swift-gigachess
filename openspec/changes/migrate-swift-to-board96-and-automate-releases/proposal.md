# Modernize Swift GigaChess and synchronize native releases

## Why
Swift GigaChess is a native Swift 6 wrapper around the Rust engine, but the current published XCFramework and Rust dependency remain pinned to 0.1.2 with a 144-byte board. Rust 0.3.1 supplies the 96-byte native board, canonical portable Board96 codec, performance improvements and null-move correction. The Swift package must not lag behind manually. Its public repository also needs consistent GigaChess branding, discoverable metadata, usable semantic version tags and accurate performance documentation.

## What changes
- Target Rust 0.3.1 (verify crates.io availability and checksum first), with exact dependency pin and committed lockfile. Adopt native Board96 and the current native Rust API without a second implementation or legacy 144-byte compatibility layer.
- Expose canonical portable Board96 and moves2 interoperability, with validated imports, value semantics and safe FFI. Do not serialize raw native memory as the portable wire format.
- Rebuild and validate the Apple XCFramework; publish an actual SPM semantic release v0.3.1 only after the downloadable asset and checksum are verified.
- Automate discovery of stable Rust releases, opening/updating a single upgrade PR, testing and publishing a matching Swift version when compatible; explicitly report incompatible upgrades and require review.
- Modernize README, documentation, repository description, GitHub topics, release/tag presentation, social preview and ecosystem links. Reuse the official logo already copied from Rust; no substitute logo.
- Preserve honest performance comparisons and documented platform limitations.

## Impact
Affected: Rust FFI, C header, Swift API, package manifest, build scripts, tests, benchmark harness, CI/release workflows, documentation and GitHub metadata. Breaking layout/API migration; no silent compatibility fallback. Published older releases remain accessible; no registry republishing of existing versions.
