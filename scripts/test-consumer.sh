#!/usr/bin/env bash
# A clean package fetches the real binary URL from the exact candidate revision.
set -euo pipefail
revision="${1:?pass exact source revision}"
case "$revision" in (*[!a-f0-9]*|"") echo "invalid source revision" >&2; exit 1;; esac
test "${#revision}" = 40
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/Sources/Consumer"
cat > "$root/Package.swift" <<SWIFT
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "Consumer",
    platforms: [.macOS(.v13), .iOS(.v16)],
    dependencies: [.package(url: "https://github.com/itshak/swift-gigachess.git", revision: "$revision")],
    targets: [.executableTarget(name: "Consumer", dependencies: [.product(name: "GigaChess", package: "swift-gigachess")])]
)
SWIFT
cat > "$root/Sources/Consumer/main.swift" <<'SWIFT'
import GigaChess
var board = Board()
precondition(board.legalMoveCount == 20)
precondition(board.perft(depth: 3) == 8902)
let portable = try board.board96()
let decoded = try Board(board96: portable)
precondition(board == decoded)
let undo = try board.makeNullMove()
try board.unmakeNullMove(undo)
precondition(board == decoded)
print("Verified external Swift consumer, Board96 and null moves")
SWIFT
(cd "$root" && swift run -c release Consumer)
