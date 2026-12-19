#!/bin/bash
# Headless BookScanEngine test — no camera, no phone. FEATURE-CARD >> bookscan/bookscan.feature
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
BIN="${TMPDIR:-/tmp}/bookscan-engine-test"
/usr/bin/swiftc -O "$HERE/main.swift" "$HERE/../../shared/BookScanEngine.swift" -o "$BIN" \
  -framework AVFoundation -framework Vision -framework CoreImage -framework AppKit -framework CoreText 2>&1 | grep -F error: || true
"$BIN"
