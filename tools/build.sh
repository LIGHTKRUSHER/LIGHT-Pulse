#!/usr/bin/env bash
# Build LIGHT Pulse release zip with correct permissions (no external zip tool needed).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="$(sed -n 's/^version=//p' module.prop | tr -d '\r')"
OUT="dist/LIGHT-Pulse-${VERSION}.zip"
mkdir -p dist

python3 - "$ROOT" "$OUT" <<'PY'
import os, sys, zipfile

root, out = sys.argv[1], sys.argv[2]
skip_top = {"dist", ".git", "tools", ".github", ".state"}
files = []
for base, dirs, names in os.walk(root):
    rel_base = os.path.relpath(base, root)
    if rel_base == ".":
        dirs[:] = [d for d in dirs if d not in skip_top]
    dirs.sort()
    for n in sorted(names):
        if n.startswith("."):
            continue
        if n.endswith((".tmp", ".pyc")):
            continue
        rel = os.path.normpath(os.path.join(rel_base, n))
        if rel_base == "." and n in skip_top:
            continue
        files.append(rel)

with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for rel in files:
        full = os.path.join(root, rel)
        info = zipfile.ZipInfo(rel, date_time=(2026, 12, 28, 0, 0, 0))
        info.compress_type = zipfile.ZIP_DEFLATED
        mode = 0o755 if (rel.endswith(".sh") or rel.startswith("scripts/")) else 0o644
        info.external_attr = (0o100000 | mode) << 16
        with open(full, "rb") as f:
            z.writestr(info, f.read())

print("Built", out, "with", len(files), "files")
PY

ls -lh "$OUT"
