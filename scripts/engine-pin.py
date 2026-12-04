#!/usr/bin/env python3
"""Exact Cargo pin is authoritative; check package and lockfile against it."""
import pathlib
import re
import sys
import tomllib
root = pathlib.Path(__file__).resolve().parents[1]
cargo = tomllib.loads((root / "rust/Cargo.toml").read_text())
pin = cargo["dependencies"]["gigachess"]
assert re.fullmatch(r"=\d+\.\d+\.\d+", pin), pin
v = pin[1:]
if sys.argv[1:] == ["version"]:
    print(v)
elif sys.argv[1:] == ["check"]:
    package = (root / "Package.swift").read_text()
    lock = tomllib.loads((root / "rust/Cargo.lock").read_text())
    assert cargo["package"]["version"] == v
    assert f'let gigachessVersion = "{v}"' in package
    assert f'let ffiReleaseTag = "gigachess-ffi-{v}-1"' in package
    assert any(p["name"] == "gigachess" and p["version"] == v and p.get("checksum") for p in lock["package"])
    print(f"Engine pin {v} consistent with SPM and Cargo.lock")
else:
    raise SystemExit("usage: engine-pin.py version|check")
