#!/usr/bin/env python3
"""Fail closed on same-size native ABI drift before using pinned opaque storage."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
meta = json.loads(subprocess.check_output(["cargo", "metadata", "--locked", "--format-version", "1", "--manifest-path", str(root / "rust/Cargo.toml")], text=True))
packages = [p for p in meta["packages"] if p["name"] == "gigachess"]
assert len(packages) == 1 and packages[0]["source"].startswith("registry+"), "Expected a single registry engine"
source = Path(packages[0]["manifest_path"]).parent / "src/board.rs"
text = re.sub(r"//[^\n]*", "", source.read_text())
board = re.search(r'#\[repr\(C\)\]\s*#\[repr\(align\(32\)\)\]\s*pub struct Board\s*\{([^}]+)\}', text)
undo = re.search(r'pub struct Undo\s*\{([^}]+)\}', text)
assert board and undo, "Native Board or Undo declaration changed"
layout = re.sub(r'\s+', '', board[1] + "|" + undo[1])
fingerprint = hashlib.sha256(layout.encode()).hexdigest()
if sys.argv[1:] == ["fingerprint"]:
    print(fingerprint)
else:
    expected = (root / "rust/native-layout.sha256").read_text().strip()
    assert fingerprint == expected, f"Native layout changed: {fingerprint}; review opaque ABI before updating fingerprint"
    print("Native field layout matches reviewed Board96 and Undo ABI")
