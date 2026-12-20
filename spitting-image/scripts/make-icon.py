#!/usr/bin/env python3
"""SpittingImage.icns — a puppet face in Apple's squircle (824x824 shape on a 1024 canvas,
corner radius 0.2237 of the shape; wiki/concepts/macos-app-icon-sizing.md). Every size
rendered natively from the 1024 master, then iconutil."""
import subprocess, sys, tempfile
from pathlib import Path
from PIL import Image, ImageDraw
here = Path(__file__).resolve().parent.parent
src = Path.home() / "work/convey/kb/spitting-image/faces/tom-bearden/caricature-open.jpg"
face = Image.open(src).convert("RGB") if src.exists() else Image.new("RGB", (768, 768), (40, 40, 40))
S, shape = 1024, 824
inset = (S - shape) // 2
w, h = face.size
crop = face.crop((int(w*.1), int(h*.04), int(w*.9), int(h*.84))).resize((shape, shape), Image.LANCZOS)
mask = Image.new("L", (shape, shape), 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, shape-1, shape-1), radius=int(shape*.2237), fill=255)
master = Image.new("RGBA", (S, S), (0, 0, 0, 0))
master.paste(crop, (inset, inset), mask)
iconset = Path(tempfile.mkdtemp()) / "SpittingImage.iconset"
iconset.mkdir()
for px in (16, 32, 128, 256, 512):
    master.resize((px, px), Image.LANCZOS).save(iconset / f"icon_{px}x{px}.png")
    master.resize((px*2, px*2), Image.LANCZOS).save(iconset / f"icon_{px}x{px}@2x.png")
subprocess.run(["iconutil", "-c", "icns", str(iconset), "-o", str(here / "SpittingImage.icns")], check=True)
print("icon:", here / "SpittingImage.icns")
