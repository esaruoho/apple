#!/usr/bin/env python3
# Rebuild wiki/INDEX.md — runs convey's wiki-index.py, or the bundled copy where convey is absent (GitHub).
#
# The source of truth is ~/work/convey/bin/wiki-index.py (moved there 2026-07-28). convey is a
# private repo, so the GitHub Action cannot see it: for months every rebuild there died with
# "can't open file". So: on a machine that has convey, run it from there AND refresh the copy
# next to this file; anywhere else, run the copy. Never edit the copy by hand.
# Card: features/auto-regen-indexes.feature
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CANON = Path.home() / "work/convey/bin/wiki-index.py"
COPY = HERE / "_wiki_index_bundled.py"

if CANON.is_file():
    text = CANON.read_text(encoding="utf-8")
    if not COPY.is_file() or COPY.read_text(encoding="utf-8") != text:
        COPY.write_text(text, encoding="utf-8")
    script = CANON
else:
    script = COPY

args = sys.argv[1:]
if not any(not a.startswith("-") for a in args):
    # This repo is public: list only pages git tracks, so the laptop and GitHub agree.
    args = [str(HERE.parent / "wiki"), "--tracked-only", *args]
os.execv(sys.executable, [sys.executable, str(script), *args])
