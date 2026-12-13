#!/usr/bin/env python3
"""Stage LiLite source files into the AliothCore target.

Usage: python3 Tools/stage.py [--check]

Reads Tools/core_files.txt (one LiLite-relative path per line, '#' comments).
Files are copied to Packages/AliothBiliCore/Sources/AliothBiliCore/Core/<path>.
If Tools/overrides/<path> exists it is copied instead, so hand-edited splits
survive restaging. --check only reports drift.
"""
import os, shutil, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(ROOT, "..", "_reference", "LiLite", "Sources", "PiliNative")
DST = os.path.join(ROOT, "Packages", "AliothBiliCore", "Sources", "AliothBiliCore", "Core")
OVR = os.path.join(ROOT, "Tools", "overrides")
MANIFEST = os.path.join(ROOT, "Tools", "core_files.txt")

def transform(data: bytes) -> bytes:
    """Module renames only; access levels stay upstream (single app module)."""
    return data.replace(b"import PiliWire", b"import AliothWire").replace(b"import PiliArchive", b"import AliothArchive")

check = "--check" in sys.argv
entries = []
for line in open(MANIFEST):
    line = line.strip()
    if line and not line.startswith("#"):
        entries.append(line)

missing, copied = [], 0
for rel in entries:
    src = os.path.join(OVR, rel) if os.path.exists(os.path.join(OVR, rel)) else os.path.join(REF, rel)
    if not os.path.exists(src):
        missing.append(rel)
        continue
    dst = os.path.join(DST, rel)
    if check:
        want = transform(open(src, "rb").read())
        if not os.path.exists(dst) or open(dst, "rb").read() != want:
            print("drift:", rel)
        continue
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    open(dst, "wb").write(transform(open(src, "rb").read()))
    copied += 1

print(f"{'checked' if check else 'staged'} {len(entries)} entries, {copied} files copied")
if missing:
    print("MISSING:")
    for m in missing:
        print("  ", m)
    sys.exit(1)
