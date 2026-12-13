#!/usr/bin/env python3
"""Stage LiLite media-kernel sources into Packages/AliothMedia.

Usage: python3 Tools/stage_media.py [--check]

Reads Tools/media_files.txt. Files are copied to
Packages/AliothBiliCore/Sources/AliothBiliCore/Media/<path>, unless
Tools/overrides-media/<path> exists (hand-split). AliothMedia sources compile
as part of the app module (see ARCHITECTURE.md module strategy).
"""
import os, shutil, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(ROOT, "..", "_reference", "LiLite", "Sources", "PiliNative")
DST = os.path.join(ROOT, "Packages", "AliothBiliCore", "Sources", "AliothBiliCore", "Media")
OVR = os.path.join(ROOT, "Tools", "overrides-media")
MANIFEST = os.path.join(ROOT, "Tools", "media_files.txt")

def transform(data: bytes) -> bytes:
    return (data.replace(b"import PiliWire", b"import AliothWire")
                .replace(b"import PiliArchive", b"import AliothArchive"))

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
