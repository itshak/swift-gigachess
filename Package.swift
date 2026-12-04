// swift-tools-version: 6.0
// GigaChess — thin Swift wrapper over the native `gigachess` Rust engine (v0.3.1).
// SPDX-License-Identifier: MIT
import PackageDescription

// Engine pin (must match exact rust/Cargo.toml pin).
let gigachessVersion = "0.3.1"
let ffiReleaseTag = "gigachess-ffi-0.3.1-1"
// Checksum of CGigaChessFFI.xcframework.zip attached to the Release below
// (pending until tested artifact is staged). Refresh from
// scripts/build-xcframework.sh output whenever the pin changes.
let ffiChecksum = "0000000000000000000000000000000000000000000000000000000000000000"

let package = Package(
    name: "GigaChess",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(name: "GigaChess", targets: ["GigaChess"]),
    ],
    targets: [
        // Prebuilt Rust staticlib (Release asset; consumers need no Rust toolchain).
        // Local dev: `scripts/build-xcframework.sh` drops the built XCFramework
        // into Frameworks/ and zips it for upload. CI downloads via this URL.
        .binaryTarget(
            name: "CGigaChessFFI",
            url: "https://github.com/itshak/swift-gigachess/releases/download/\(ffiReleaseTag)/CGigaChessFFI.xcframework.zip",
            checksum: ffiChecksum
        ),
        // Pure Swift wrapper: value types only, Swift 6 strict concurrency clean.
        .target(
            name: "GigaChess",
            dependencies: ["CGigaChessFFI"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "GigaChessTests",
            dependencies: ["GigaChess"],
            resources: [.copy("Fixtures")],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        // Parity benchmark harness (release only, not shipped to consumers).
        .executableTarget(
            name: "GigaBenchmarks",
            dependencies: ["GigaChess"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
    ]
)
