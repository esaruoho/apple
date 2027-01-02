#!/usr/bin/env python3
"""stickies-exporter — catalog, markdown vault and write actions for Apple Stickies.

Stickies has no AppleScript dictionary, no App Intents, no URL scheme
(macOS 15.6.1 — "Tier 5: Nearly Dark"). Notes live as .rtfd bundles
under the Stickies app container; we read them with macOS-native
`textutil`. No third-party dependencies.

Subcommands (Phase 1, all read-only):
  list       UUID, title, char count, modified, link/text colors
  cat        Print one sticky's text (selector grammar)
  export     Write each sticky to the vault as markdown + frontmatter
  status     Counts overview

Write actions (only with --write; without it they say what they would do):
  create     New sticky, with a colour
  append     Add text to the end of a sticky, its formatting untouched
  delete     Remove a sticky

Stickies rewrites its folder from memory when it quits, so a write quits it
first, backs the folder up, changes the files, and opens it again if it was open.

Selector: UUID prefix / title substring / #N / latest
FEATURE-CARD >> features/exporter-writes.feature
"""

from __future__ import annotations

import argparse
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import time
import uuid as uuidlib
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_ENV = ROOT / ".env"

LIVE_DIR = Path(os.path.expanduser(
    "~/Library/Containers/com.apple.Stickies/Data/Library/Stickies"
))
# Tests point STICKIES_DIR at a scratch folder; the real app is then left alone.
STICKIES_DIR = Path(os.environ.get("STICKIES_DIR") or LIVE_DIR)


def load_env() -> dict[str, str]:
    env: dict[str, str] = {}
    if DEFAULT_ENV.exists():
        for line in DEFAULT_ENV.read_text().splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            env[k.strip()] = os.path.expanduser(v.strip().strip('"').strip("'"))
    env.setdefault("VAULT_PATH", os.path.expanduser("~/work/apple/exported/stickies"))
    env["VAULT_PATH"] = os.path.expanduser(env["VAULT_PATH"])
    return env


# =====================================================================
# Read .rtfd bundles via textutil
# =====================================================================

def textutil_to_text(rtfd: Path) -> str:
    proc = subprocess.run(
        ["textutil", "-convert", "txt", "-encoding", "UTF-8", "-stdout", str(rtfd)],
        capture_output=True, text=True, check=False,
    )
    return proc.stdout if proc.returncode == 0 else ""


def textutil_to_html(rtfd: Path) -> str:
    proc = subprocess.run(
        ["textutil", "-convert", "html", "-encoding", "UTF-8", "-stdout", str(rtfd)],
        capture_output=True, text=True, check=False,
    )
    return proc.stdout if proc.returncode == 0 else ""


def read_rtf(rtfd: Path) -> str:
    inner = rtfd / "TXT.rtf"
    if inner.exists():
        try:
            return inner.read_text(encoding="utf-8", errors="replace")
        except Exception:
            return ""
    return ""


# Pull color table entries — one rgb per slot. First slot is always "default".
COLORTBL_RE = re.compile(r"\\colortbl;([^}]*)}", re.S)
RGB_RE = re.compile(r"\\red(\d+)\\green(\d+)\\blue(\d+)")


def parse_colors(rtf: str) -> list[str]:
    m = COLORTBL_RE.search(rtf)
    if not m:
        return []
    out: list[str] = []
    for r, g, b in RGB_RE.findall(m.group(1)):
        out.append(f"#{int(r):02X}{int(g):02X}{int(b):02X}")
    return out


# =====================================================================
# Data model
# =====================================================================

@dataclass
class Sticky:
    uuid: str
    rtfd_path: Path
    text: str
    modified_iso: str
    char_count: int
    colors: list[str]      # parsed from \colortbl

    @property
    def title(self) -> str:
        for line in (self.text or "").splitlines():
            line = line.strip()
            if line:
                return line[:120]
        return "(empty)"

    @property
    def link_color(self) -> str:
        # Slot 2 in Stickies' colortbl is typically the link color.
        return self.colors[1] if len(self.colors) > 1 else ""

    @property
    def text_color(self) -> str:
        return self.colors[2] if len(self.colors) > 2 else ""


def load_stickies() -> list[Sticky]:
    if not STICKIES_DIR.exists():
        sys.exit(f"Stickies directory not found at {STICKIES_DIR}.\n"
                 "Grant Full Disk Access to Terminal in System Settings → Privacy & Security.")
    out: list[Sticky] = []
    for rtfd in sorted(STICKIES_DIR.glob("*.rtfd")):
        uuid = rtfd.stem
        text = textutil_to_text(rtfd)
        rtf = read_rtf(rtfd)
        colors = parse_colors(rtf)
        try:
            mtime = datetime.fromtimestamp(rtfd.stat().st_mtime, tz=timezone.utc)
            modified_iso = mtime.strftime("%Y-%m-%d %H:%M:%S")
        except OSError:
            modified_iso = ""
        out.append(Sticky(
            uuid=uuid, rtfd_path=rtfd,
            text=text or "",
            modified_iso=modified_iso,
            char_count=len(text or ""),
            colors=colors,
        ))
    out.sort(key=lambda s: s.modified_iso, reverse=True)
    return out


# =====================================================================
# Selectors + slug
# =====================================================================

SLUG_RE = re.compile(r"[^a-zA-Z0-9._-]+")


def slugify(s: str, max_len: int = 50) -> str:
    s = SLUG_RE.sub("-", (s or "").strip()).strip("-")
    return (s[:max_len] or "untitled").lower()


def resolve_selector(stickies: list[Sticky], sel: str) -> Sticky:
    if not stickies:
        raise SystemExit("There are no stickies.")
    if not sel.strip():
        raise SystemExit("Say which sticky: part of its text, its UUID prefix, #N or latest.")
    if re.fullmatch(r"#\d+", sel) and int(sel[1:]) >= len(stickies):
        raise SystemExit(f"There is no sticky {sel}; the last one is #{len(stickies) - 1}.")
    if sel == "latest":
        return stickies[0]
    if re.fullmatch(r"#\d+", sel):
        return stickies[int(sel[1:])]
    if re.fullmatch(r"\d{4}-\d{2}-\d{2}", sel):
        for s in stickies:
            if s.modified_iso.startswith(sel):
                return s
        raise SystemExit(f"No sticky modified on {sel}")
    if re.fullmatch(r"[0-9A-Fa-f-]{4,}", sel):
        sel_u = sel.upper()
        hits = [s for s in stickies if s.uuid.upper().startswith(sel_u)]
        if len(hits) == 1:
            return hits[0]
        if len(hits) > 1:
            raise SystemExit(f"UUID prefix {sel!r} matches {len(hits)} stickies — narrow it.")
    sub = sel.lower()
    hits = [s for s in stickies if sub in (s.title or "").lower()
            or sub in (s.text or "").lower()]
    if len(hits) == 1:
        return hits[0]
    if len(hits) > 1:
        lines = "\n".join(f"  #{i:<3} {s.modified_iso[:10]}  {s.uuid[:8]}  {s.title}"
                          for i, s in enumerate(hits[:10]))
        raise SystemExit(f"Selector {sel!r} matched {len(hits)} stickies. Top results:\n{lines}\n"
                         "Narrow with UUID prefix or '#N' index.")
    raise SystemExit(f"No sticky matches selector {sel!r}.")


# =====================================================================
# Subcommands
# =====================================================================

def cmd_status(args) -> int:
    env = load_env()
    stickies = load_stickies()
    total_chars = sum(s.char_count for s in stickies)
    print("Stickies overview")
    print(f"  Source dir:    {STICKIES_DIR}")
    print(f"  Vault target:  {env['VAULT_PATH']}")
    print(f"  Stickies:      {len(stickies)}")
    print(f"  Total chars:   {total_chars}")
    print(f"  Total bytes on disk: "
          f"{sum(int(p.stat().st_size) for p in STICKIES_DIR.rglob('*') if p.is_file())}")
    if stickies:
        print(f"  Most recent:   {stickies[0].modified_iso} — {stickies[0].title}")
        print(f"  Oldest:        {stickies[-1].modified_iso} — {stickies[-1].title}")
    return 0


def cmd_list(args) -> int:
    stickies = load_stickies()
    if args.match:
        pat = re.compile(args.match, re.I)
        stickies = [s for s in stickies
                    if pat.search(s.title or "") or pat.search(s.text or "")]
    if args.since:
        stickies = [s for s in stickies if s.modified_iso >= args.since]
    if args.json:
        out = [{
            "uuid": s.uuid, "title": s.title, "char_count": s.char_count,
            "modified": s.modified_iso, "rtfd_path": str(s.rtfd_path),
            "colors": s.colors, "link_color": s.link_color,
            "text_color": s.text_color,
        } for s in stickies]
        print(json.dumps(out, indent=2, ensure_ascii=False))
        return 0
    for i, s in enumerate(stickies):
        print(f"  {i:>3}  {s.modified_iso[:16]}  {s.uuid[:8]}  "
              f"{s.char_count:>5}c  {s.title}")
    print(f"\n{len(stickies)} sticky/stickies")
    return 0


def cmd_cat(args) -> int:
    stickies = load_stickies()
    s = resolve_selector(stickies, args.selector)
    if args.rtf:
        print(read_rtf(s.rtfd_path), end="")
        return 0
    if args.html:
        print(textutil_to_html(s.rtfd_path), end="")
        return 0
    if args.with_meta:
        print(f"# {s.title}")
        print(f"# UUID: {s.uuid}")
        print(f"# Modified: {s.modified_iso}")
        print(f"# Path: {s.rtfd_path}")
        if s.colors:
            print(f"# Colors: {s.colors}")
        print()
    print(s.text, end="")
    return 0


def write_md(env: dict, s: Sticky, include_rtf: bool) -> Path:
    out_dir = Path(env["VAULT_PATH"])
    out_dir.mkdir(parents=True, exist_ok=True)
    date_prefix = s.modified_iso[:10] or "undated"
    stem = f"{date_prefix}__{slugify(s.title)}__{s.uuid[:8]}"
    md_path = out_dir / f"{stem}.md"
    fm_lines = ["---",
                f'uuid: "{s.uuid}"',
                f'title: "{s.title.replace(chr(34), chr(92)+chr(34))}"',
                f'modified: "{s.modified_iso}"',
                f"char_count: {s.char_count}",
                f"colors: {json.dumps(s.colors)}"]
    if s.link_color:
        fm_lines.append(f'link_color: "{s.link_color}"')
    if s.text_color:
        fm_lines.append(f'text_color: "{s.text_color}"')
    fm_lines.append(f'rtfd_source: "{s.rtfd_path}"')
    fm_lines.append("---")
    fm_lines.append("")
    fm_lines.append(f"# {s.title}")
    fm_lines.append("")
    body = (s.text or "").rstrip()
    if body and body.split("\n", 1)[0].strip() == s.title:
        # avoid duplicating the title line
        body = body.split("\n", 1)[1] if "\n" in body else ""
    if body:
        fm_lines.append(body)
        fm_lines.append("")
    md_path.write_text("\n".join(fm_lines))

    if include_rtf:
        # Symlink the .rtfd next to the .md so Obsidian users can still
        # double-click to open the live version in TextEdit.
        link_path = out_dir / f"{stem}.rtfd"
        if link_path.exists() or link_path.is_symlink():
            link_path.unlink()
        link_path.symlink_to(s.rtfd_path)
    return md_path


def cmd_export(args) -> int:
    env = load_env()
    stickies = load_stickies()
    if args.match:
        pat = re.compile(args.match, re.I)
        stickies = [s for s in stickies
                    if pat.search(s.title or "") or pat.search(s.text or "")]
    Path(env["VAULT_PATH"]).mkdir(parents=True, exist_ok=True)
    n = 0
    for s in stickies:
        write_md(env, s, include_rtf=args.include_rtf)
        n += 1
    print(f"Wrote {n} sticky/stickies to {env['VAULT_PATH']}")
    if args.include_rtf:
        print("(RTFD bundles symlinked alongside the .md files)")
    return 0


# =====================================================================
# Write actions
# =====================================================================

STATE_NAME = ".SavedStickiesState"
BACKUPS = Path(os.path.expanduser(os.environ.get(
    "STICKIES_BACKUPS", "~/Library/Application Support/stickies-exporter/backups")))
KEEP_BACKUPS = 30

# Read from notes Stickies itself saved: sticky, spine, control, highlight (r, g, b).
PALETTE = {
    "yellow": ((0.9961, 0.9569, 0.6118), (0.9961, 0.9176, 0.2392), (0.8588, 0.7725, 0.0118), (0.7373, 0.6627, 0.0078)),
    "blue": ((0.6784, 0.9569, 1.0), (0.5373, 0.9412, 1.0), (0.1412, 0.8157, 0.9137), (0.0078, 0.7373, 0.8431)),
    "green": ((0.698, 1.0, 0.6314), (0.5137, 0.9961, 0.5137), (0.3176, 0.7333, 0.3176), (0.2824, 0.6353, 0.2824)),
    "pink": ((1.0, 0.7804, 0.7804), (1.0, 0.698, 0.698), (0.9725, 0.498, 0.498), (0.8863, 0.4588, 0.4588)),
}


def rtf_escape(text: str) -> str:
    out = []
    for ch in text.replace("\r\n", "\n").replace("\r", "\n"):
        if ch in "\\{}":
            out.append("\\" + ch)
        elif ch == "\n":
            out.append("\\\n")
        elif ch == "\t":
            out.append("\\tab ")
        elif " " <= ch <= "~":
            out.append(ch)
        elif ord(ch) > 126:
            units = ch.encode("utf-16-be")
            out.append("\\uc0" + "".join(
                f"\\u{int.from_bytes(units[i:i + 2], 'big')} " for i in range(0, len(units), 2)))
    return "".join(out)


def new_rtf(text: str) -> str:
    return ("{\\rtf1\\ansi\\ansicpg1252\\cocoartf2822\n"
            "{\\fonttbl\\f0\\fswiss\\fcharset0 Helvetica;}\n"
            "{\\colortbl;\\red255\\green255\\blue255;}\n"
            "\\pard\\pardirnatural\\partightenfactor0\n\n"
            "\\f0\\fs24 \\cf0 " + rtf_escape(text) + "}")


def appended_rtf(rtf: bytes, text: str, newline: bool) -> bytes:
    """Put text before the closing brace of the document; everything else stays byte for byte."""
    end = rtf.rstrip(b"\x00\r\n \t")
    if not end.startswith(b"{\\rtf") or not end.endswith(b"}"):
        raise SystemExit("This sticky's file is not the RTF I expect; nothing changed.")
    add = ("\\\n" if newline else "") + rtf_escape(text)
    return end[:-1] + add.encode("ascii") + b"}"


def stickies_running() -> bool:
    return STICKIES_DIR == LIVE_DIR and \
        subprocess.run(["/usr/bin/pgrep", "-qx", "Stickies"]).returncode == 0


class StickiesClosed:
    """Quit Stickies (it saves as it quits), back its folder up, reopen it afterwards if it was open."""

    def __enter__(self) -> "StickiesClosed":
        self.was_running = stickies_running()
        if self.was_running:
            subprocess.run(["osascript", "-e", 'tell application "Stickies" to quit'],
                           capture_output=True, text=True, timeout=30)
            end = time.time() + 10
            while stickies_running():
                if time.time() > end:
                    raise SystemExit("Stickies would not quit; nothing changed.")
                time.sleep(0.1)
        try:
            self.backup = BACKUPS / datetime.now().strftime("%Y-%m-%d_%H%M%S_%f")
            shutil.copytree(STICKIES_DIR, self.backup)
            for old in sorted(BACKUPS.iterdir())[:-KEEP_BACKUPS]:
                shutil.rmtree(old)
        except BaseException:
            self.reopen()
            raise
        return self

    def reopen(self) -> None:
        if self.was_running:
            subprocess.run(["open", "-g", "-a", "Stickies"], check=False)

    def __exit__(self, *exc) -> None:
        self.reopen()


def load_window_state() -> list[dict]:
    f = STICKIES_DIR / STATE_NAME
    if not f.exists():
        return []
    try:
        state = plistlib.loads(f.read_bytes())
    except Exception as e:
        raise SystemExit(f"Cannot read {f} ({e}); nothing changed.")
    if not isinstance(state, list):
        raise SystemExit(f"{f} is not laid out as I expect; nothing changed.")
    return state


def save_window_state(state: list[dict]) -> None:
    tmp = STICKIES_DIR / (STATE_NAME + ".new")
    tmp.write_bytes(plistlib.dumps(state))
    os.replace(tmp, STICKIES_DIR / STATE_NAME)


def window_entry(uid: str, color: str, state: list[dict]) -> dict:
    def rgb(c):
        return {"Red": c[0], "Green": c[1], "Blue": c[2], "Alpha": 1}
    sticky, spine, control, highlight = PALETTE[color]
    step = 24 * (len(state) % 10)
    return {
        "UUID": uid, "Frame": "{{%d, %d}, {300, 200}}" % (340 + step, 560 - step),
        "ExpandedSize": "{300, 200}", "ExpandFrameY": 0, "Floating": 0, "Translucent": 0,
        "SpellCheckingTypes": 8487, "ZOrder": max([e.get("ZOrder", 0) for e in state], default=0) + 1,
        "StickyColor": rgb(sticky), "SpineColor": rgb(spine),
        "ControlColor": rgb(control), "HighlightColor": rgb(highlight),
    }


def input_text(words: list[str]) -> str:
    text = sys.stdin.read() if words == ["-"] else " ".join(words)
    text = text.replace("\r\n", "\n").replace("\r", "\n").rstrip("\n")
    if not text.strip():
        raise SystemExit("There is no text to write.")
    return text


def preview(text: str) -> str:
    first = text.strip().splitlines()[0]
    return (first[:70] + "...") if len(first) > 70 or "\n" in text.strip() else first


def rtf_text(rtf: bytes) -> str:
    with tempfile.TemporaryDirectory() as d:
        bundle = Path(d) / "check.rtfd"
        bundle.mkdir()
        (bundle / "TXT.rtf").write_bytes(rtf)
        return textutil_to_text(bundle)


def dry(msg: str) -> int:
    print(f"Would {msg}\nNothing changed. Add --write to do it.")
    return 0


def cmd_create(args) -> int:
    text = input_text(args.text)
    if not args.write:
        return dry(f"create a {args.color} sticky: {preview(text)}")
    rtf = new_rtf(text).encode("ascii")
    if rtf_text(rtf).rstrip("\n") != text:
        raise SystemExit("The text did not survive conversion to RTF; nothing changed.")
    uid = str(uuidlib.uuid4()).upper()
    with StickiesClosed() as s:
        state = load_window_state()
        bundle = STICKIES_DIR / f"{uid}.rtfd"
        bundle.mkdir()
        (bundle / "TXT.rtf").write_bytes(rtf)
        save_window_state(state + [window_entry(uid, args.color, state)])
    print(f"Created a {args.color} sticky: {preview(text)}  [{uid[:8]}]")
    print(f"Backup: {s.backup}")
    return 0


def cmd_append(args) -> int:
    text = input_text(args.text)
    note = resolve_selector(load_stickies(), args.selector)
    if not args.write:
        return dry(f"add to “{note.title}” [{note.uuid[:8]}]: {preview(text)}")
    with StickiesClosed() as s:
        # Quitting saves what was being typed, so read the note again now.
        f = note.rtfd_path / "TXT.rtf"
        if not f.exists():
            raise SystemExit("That sticky is gone; nothing changed.")
        before = textutil_to_text(note.rtfd_path)
        rtf = appended_rtf(f.read_bytes(), text, newline=bool(before) and not before.endswith("\n"))
        # Same reader for both, so attachments cannot make them differ.
        old = rtf_text(f.read_bytes())
        want = old + ("\n" if before and not before.endswith("\n") else "") + text
        if rtf_text(rtf).rstrip("\n") != want.rstrip("\n"):
            raise SystemExit("The result did not read back correctly; nothing changed.")
        tmp = note.rtfd_path / "TXT.rtf.new"
        tmp.write_bytes(rtf)
        os.replace(tmp, f)
        os.utime(note.rtfd_path)
    print(f"Added to “{note.title}” [{note.uuid[:8]}]: {preview(text)}")
    print(f"Backup: {s.backup}")
    return 0


def cmd_delete(args) -> int:
    note = resolve_selector(load_stickies(), args.selector)
    if not args.write:
        return dry(f"delete “{note.title}” [{note.uuid[:8]}], {note.char_count} characters")
    with StickiesClosed() as s:
        state = load_window_state()
        shutil.rmtree(note.rtfd_path)
        if state:
            save_window_state([e for e in state if e.get("UUID") != note.uuid])
    print(f"Deleted “{note.title}” [{note.uuid[:8]}]")
    print(f"It is still in the backup: {s.backup / note.rtfd_path.name}")
    return 0


# =====================================================================
# argparse
# =====================================================================

def main() -> int:
    p = argparse.ArgumentParser(prog="stickies-exporter")
    sub = p.add_subparsers(dest="cmd", required=True)

    sp = sub.add_parser("status", help="Counts overview")
    sp.set_defaults(func=cmd_status)

    sp = sub.add_parser("list", help="List all stickies")
    sp.add_argument("--match", help="Regex over title or body (case-insensitive)")
    sp.add_argument("--since", help="Modified on/after YYYY-MM-DD")
    sp.add_argument("--json", action="store_true")
    sp.set_defaults(func=cmd_list)

    sp = sub.add_parser("cat", help="Print one sticky's text")
    sp.add_argument("selector", help="UUID prefix / title substring / #N / latest")
    sp.add_argument("--rtf", action="store_true", help="Print raw RTF instead of plain text")
    sp.add_argument("--html", action="store_true", help="Print HTML conversion")
    sp.add_argument("--with-meta", action="store_true",
                    help="Prepend metadata header lines")
    sp.set_defaults(func=cmd_cat)

    sp = sub.add_parser("export", help="Write each sticky to vault as markdown + frontmatter")
    sp.add_argument("--match", help="Regex over title or body")
    sp.add_argument("--include-rtf", action="store_true",
                    help="Symlink each .rtfd next to its .md (Obsidian-friendly)")
    sp.set_defaults(func=cmd_export)

    sp = sub.add_parser("create", help="New sticky (needs --write)")
    sp.add_argument("text", nargs="+", help="The text, or - to read it from stdin")
    sp.add_argument("--color", choices=list(PALETTE), default="yellow")
    sp.add_argument("--write", action="store_true", help="Really do it")
    sp.set_defaults(func=cmd_create)

    sp = sub.add_parser("append", help="Add text to the end of a sticky (needs --write)")
    sp.add_argument("selector", help="UUID prefix / title substring / #N / latest")
    sp.add_argument("text", nargs="+", help="The text, or - to read it from stdin")
    sp.add_argument("--write", action="store_true", help="Really do it")
    sp.set_defaults(func=cmd_append)

    sp = sub.add_parser("delete", help="Delete a sticky; a backup is kept (needs --write)")
    sp.add_argument("selector", help="UUID prefix / title substring / #N / latest")
    sp.add_argument("--write", action="store_true", help="Really do it")
    sp.set_defaults(func=cmd_delete)

    args = p.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
