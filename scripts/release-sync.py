#!/usr/bin/env python3
"""Stage tested XCFramework assets and synchronize stable upstream crate releases.

Run from a clean trusted checkout. Initial migration may be staged explicitly:
  python3 scripts/release-sync.py stage 1
  python3 scripts/release-sync.py publish
Scheduled sync advances only automation/rust-v* branches created by this script.
"""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import urllib.request

REPO = "itshak/swift-gigachess"
ZERO = "0" * 64
ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)

def cmd(*args, capture=True, check=True):
    p = subprocess.run(args, text=True, capture_output=capture, check=check)
    return p.stdout.strip() if capture else ""

def gh(*args, **kwargs):
    return cmd("gh", *args, **kwargs)

def git(*args, **kwargs):
    return cmd("git", *args, **kwargs)

def obj(*args):
    return json.loads(gh(*args))

def sha():
    return git("rev-parse", "HEAD")

def branch():
    return git("branch", "--show-current")

def pin():
    return cmd(sys.executable, "scripts/engine-pin.py", "version")

def checksum():
    return re.search(r'let ffiChecksum = "([0-9a-f]{64})"', Path("Package.swift").read_text())[1]

def clean():
    if git("status", "--porcelain"):
        raise RuntimeError("Refusing to release from a dirty checkout")

def latest_run(workflow, head):
    runs = obj("run", "list", "--repo", REPO, "--workflow", workflow,
               "--commit", head, "--limit", "10", "--json", "databaseId,headSha,status,conclusion")
    return next((r for r in runs if r["headSha"] == head), None)

def green(head):
    runs = [latest_run(w, head) for w in ("ci.yml", "bench.yml")]
    if not all(r and r["status"] == "completed" and r["conclusion"] == "success" for r in runs):
        print("Awaiting successful CI and benchmark runs for", head, runs)
        return None
    return runs[0]["databaseId"]

def dispatch(ref):
    # A maintainer's ordinary push already triggers CI. GITHUB_TOKEN pushes
    # do not, so the automation explicitly dispatches the two workflows.
    if os.environ.get("GITHUB_ACTIONS") != "true":
        return
    for w in ("ci.yml", "bench.yml"):
        gh("workflow", "run", w, "--repo", REPO, "--ref", ref, capture=False)

def ensure_runs(ref, head):
    # Recover an interrupted dispatch, without hiding failed checks.
    for w in ("ci.yml", "bench.yml"):
        if latest_run(w, head) is None:
            gh("workflow", "run", w, "--repo", REPO, "--ref", ref, capture=False)

def release_exists(tag):
    p = subprocess.run(["gh", "release", "view", tag, "--repo", REPO, "--json", "tagName"],
                       text=True, capture_output=True)
    if p.returncode == 0:
        return True
    if "release not found" in p.stderr.lower() or "http 404" in p.stderr.lower():
        return False
    raise RuntimeError(p.stderr)

def tag_commit(tag):
    return git("ls-remote", "origin", "refs/tags/" + tag).split()[0]

def digest(p):
    with p.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def asset(tag, out):
    gh("release", "download", tag, "--repo", REPO, "--pattern",
       "CGigaChessFFI.xcframework.zip", "--dir", str(out), capture=False)
    return out / "CGigaChessFFI.xcframework.zip"

def pr_info(n):
    return obj("pr", "view", str(n), "--repo", REPO, "--json",
               "number,state,headRefName,headRefOid,baseRefName,isCrossRepository,author")

def stage(n):
    clean()
    p = pr_info(n)
    head = sha()
    if p["state"] != "OPEN" or p["isCrossRepository"] or p["baseRefName"] != "main" or p["headRefOid"] != head or p["headRefName"] != branch():
        raise RuntimeError("Require exact same-repository open PR head")
    if checksum() != ZERO:
        print("Candidate already staged"); return
    ensure_runs(branch(), head)
    run = green(head)
    if run is None: return
    v = pin()
    tag = f"gigachess-ffi-{v}-1"
    with tempfile.TemporaryDirectory() as d:
        d = Path(d)
        if not release_exists(tag):
            gh("run", "download", str(run), "--repo", REPO, "--name", "CGigaChessFFI-xcframework", "--dir", str(d), capture=False)
            zipfile = d / "CGigaChessFFI.xcframework.zip"
            h = digest(zipfile)
            gh("release", "create", tag, str(zipfile), "--repo", REPO, "--target", head,
               "--prerelease", "--latest=false", "--title", f"Native FFI {v} candidate",
               "--notes", f"Validated CI run {run}; source {head}; SHA256 {h}. Not the Swift semantic package release.", capture=False)
            zipfile.unlink()
        if tag_commit(tag) != head:
            raise RuntimeError("Existing FFI tag does not identify tested source; never overwrite it")
        h = digest(asset(tag, d))
    path = Path("Package.swift")
    path.write_text(path.read_text().replace(f'let ffiChecksum = "{ZERO}"', f'let ffiChecksum = "{h}"'))
    docs = Path("README.md")
    s = docs.read_text()
    s = re.sub(r'^> Development candidate:.*\n\n', '', s, flags=re.M)
    s = s.replace(' // once released', '')
    docs.write_text(s)
    git("add", "Package.swift", "README.md")
    git("commit", "-m", f"[release] Pin verified XCFramework checksum for {v}", capture=False)
    git("push", "origin", "HEAD", capture=False)
    dispatch(branch())

def publish():
    clean()
    if branch() != "main" or sha() != git("ls-remote", "origin", "refs/heads/main").split()[0]:
        raise RuntimeError("Publish requires current remote main")
    v = pin()
    tag = f"v{v}"
    if release_exists(tag):
        print("Semantic release already exists", tag); return True
    if checksum() != ZERO: ensure_runs("main", sha())
    if checksum() == ZERO or green(sha()) is None:
        print("Not ready for semantic publication"); return False
    ffi = f"gigachess-ffi-{v}-1"
    with tempfile.TemporaryDirectory() as d:
        if digest(asset(ffi, Path(d))) != checksum():
            raise RuntimeError("Released FFI asset checksum mismatch")
    # A new semantic tag is never moved or reused.
    if git("ls-remote", "origin", "refs/tags/" + tag):
        raise RuntimeError("Semantic tag already exists without release; inspect manually")
    gh("release", "create", tag, "--repo", REPO, "--target", sha(),
       "--title", f"GigaChess for Swift {v}",
       "--notes", f"Native GigaChess Rust {v}, Board96 and moves2. Verified XCFramework SHA256: {checksum()}. Install using Swift Package Manager.",
       capture=False)
    return True

def newest():
    req = urllib.request.Request("https://crates.io/api/v1/crates/gigachess", headers={"User-Agent": "swift-gigachess-release-sync (github.com/itshak/swift-gigachess)"})
    with urllib.request.urlopen(req, timeout=20) as r:
        data = json.load(r)
    versions = [v["num"] for v in data["versions"] if not v["yanked"] and re.fullmatch(r"\d+\.\d+\.\d+", v["num"])]
    return max(versions, key=lambda v: tuple(map(int, v.split("."))))

def poll():
    if branch() != "main": raise RuntimeError("poll requires main")
    current = pin()
    new = newest()
    if tuple(map(int, new.split("."))) <= tuple(map(int, current.split("."))):
        print("Upstream is current:", current); return
    ref = f"automation/rust-v{new}"
    if git("ls-remote", "origin", "refs/heads/" + ref):
        existing = obj("pr", "list", "--repo", REPO, "--head", ref, "--state", "all", "--json", "number,state")
        if existing:
            print("Existing upgrade PR", existing); return
        raise RuntimeError(f"Upgrade branch {ref} exists without a PR; inspect and recover, never overwrite it")
    if not release_exists("v" + current):
        print("Current engine not yet published as Swift"); return
    git("switch", "-c", ref, capture=False)
    p = Path("rust/Cargo.toml")
    s = p.read_text().replace(f'version = "{current}"', f'version = "{new}"').replace(f'gigachess = "={current}"', f'gigachess = "={new}"')
    p.write_text(s)
    p = Path("Package.swift")
    s = p.read_text().replace(current, new)
    p.write_text(re.sub(r'let ffiChecksum = "[0-9a-f]{64}"', f'let ffiChecksum = "{ZERO}"', s))
    p = Path("README.md")
    p.write_text(p.read_text().replace(current, new))
    cmd("cargo", "update", "--manifest-path", "rust/Cargo.toml", "-p", "gigachess", capture=False)
    git("add", "rust/Cargo.toml", "rust/Cargo.lock", "Package.swift", "README.md")
    git("commit", "-m", f"[release-sync] Update Rust engine to {new}", capture=False)
    git("push", "-u", "origin", ref, capture=False)
    gh("pr", "create", "--repo", REPO, "--base", "main", "--head", ref,
       "--title", f"Synchronize Rust engine {new}", "--body",
       "Automated exact crate pin. ABI/API, Apple, parity and consumer gates must pass before publication.", capture=False)
    dispatch(ref)

def sync():
    clean()
    if branch() != "main": raise RuntimeError("sync requires main")
    if not publish(): return
    prs = obj("pr", "list", "--repo", REPO, "--state", "open", "--limit", "100",
              "--json", "number,headRefName,headRefOid,isCrossRepository,baseRefName,author")
    auto = [p for p in prs if not p["isCrossRepository"] and p["baseRefName"] == "main"
            and re.fullmatch(r"automation/rust-v\d+\.\d+\.\d+", p["headRefName"])
            and p["author"]["login"] in ("github-actions[bot]", "app/github-actions")]
    if not auto:
        poll(); return
    # Never advance multiple independent version upgrades.
    if len(auto) != 1:
        raise RuntimeError("Multiple automated upgrade PRs; review manually")
    p = auto[0]
    git("fetch", "origin", p["headRefName"], capture=False)
    git("switch", "--detach", p["headRefOid"], capture=False)
    git("switch", "-c", p["headRefName"], capture=False)
    if not git("merge-base", "HEAD", "origin/main") == git("rev-parse", "origin/main"):
        raise RuntimeError("Upgrade is behind main; update manually")
    if checksum() == ZERO:
        stage(p["number"]); return
    ensure_runs(branch(), sha())
    if green(sha()) is None: return
    # Require the staged asset to identify the immediately preceding tested
    # source, and verify the actual downloaded checksum before merging.
    ffi = f"gigachess-ffi-{pin()}-1"
    if tag_commit(ffi) != git("rev-parse", "HEAD^"):
        raise RuntimeError("Candidate source changed after binary staging; review manually")
    with tempfile.TemporaryDirectory() as d:
        if digest(asset(ffi, Path(d))) != checksum():
            raise RuntimeError("Candidate asset checksum mismatch")
    gh("pr", "merge", str(p["number"]), "--repo", REPO, "--merge",
       "--match-head-commit", sha(), capture=False)
    dispatch("main")

if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "stage":
        stage(int(sys.argv[2]))
    elif sys.argv[1:] == ["publish"]:
        publish()
    elif sys.argv[1:] == ["poll"]:
        clean(); poll()
    elif sys.argv[1:] == ["sync"]:
        sync()
    else:
        raise SystemExit("usage: release-sync.py poll|sync|stage PR|publish")
