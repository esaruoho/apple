#!/usr/bin/env python3
"""Generate wiki/INDEX.md from a filesystem walk.

Karpathy-style content-oriented index: one line per page, grep-friendly,
grouped by category. Source of truth is the filesystem; the index is
re-derived on every run.

For each .md page under wiki/:
- Title: H1 line ("# X") OR YAML frontmatter `name:` field
- Summary: YAML frontmatter `description:` field OR first non-heading paragraph
- Path: relative to wiki/

Categories are top-level subdirs. README.md and INDEX.md (this output) are excluded.

Usage:
    python3 bin/wiki-index.py                 # write ./wiki/INDEX.md (default: apple wiki)
    python3 bin/wiki-index.py --stdout        # print to stdout
    python3 bin/wiki-index.py <wiki-dir>      # target another wiki/ (e.g. merlib-dump/wiki)
    python3 bin/wiki-index.py <wiki-dir> --stdout
    python3 bin/wiki-index.py <wiki-dir> --tracked-only   # list only pages git knows about (public repos)
"""
import re, subprocess, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
DEFAULT_WIKI = ROOT / "wiki"

CATEGORY_ORDER = ["devices", "entities", "people", "concepts", "eli3", "lessons", "operations", "compiled"]
CATEGORY_TAGLINE = {
    "devices":    "one page per device family — Mac, iPhone, iPad, Watch, AirPods, TV, Vision, HomePod",
    "entities":   "one page per thing — person, app, package",
    "people":     "one page per person — the figure, the work, the claims",
    "concepts":   "how X works — atlases, principles, patterns",
    "eli3":       "plain-language explainers — archive-grounded, MiniLM-retrieved, local-MLX-written",
    "lessons":    "didactic / narrative — runbooks and curriculum",
    "operations": "active project state — current work, status, plans",
    "compiled":   "auto-generated, do not hand-edit",
}


def resolve_wiki() -> pathlib.Path:
    """First non-flag argv token is an optional target wiki dir; else the apple default."""
    for arg in sys.argv[1:]:
        if arg.startswith("-"):
            continue
        p = pathlib.Path(arg).expanduser().resolve()
        return p if p.name == "wiki" else (p / "wiki" if (p / "wiki").is_dir() else p)
    return DEFAULT_WIKI

FRONTMATTER = re.compile(r"\A---\n(.*?)\n---\n", re.S)
H1 = re.compile(r"(?m)^# (.+)$")


def yaml_lite(block: str) -> dict:
    """Tiny YAML parser — top-level key: value only, single-line values."""
    out = {}
    for line in block.splitlines():
        m = re.match(r"^([a-zA-Z_][a-zA-Z0-9_-]*):\s*(.*)$", line)
        if m:
            key, val = m.group(1), m.group(2).strip()
            # Strip surrounding quotes
            if (val.startswith('"') and val.endswith('"')) or (val.startswith("'") and val.endswith("'")):
                val = val[1:-1]
            out[key] = val
    return out


def first_paragraph(body: str) -> str:
    """First tagline-blockquote (`> ...`) OR first non-heading paragraph; ~120 chars."""
    paras = re.split(r"\n\s*\n", body.strip())
    # First pass: prefer a leading blockquote tagline (`> Foo bar.`)
    for p in paras:
        p = p.strip()
        if p.startswith(">"):
            line = re.sub(r"^>\s?", "", p, flags=re.M)
            line = re.sub(r"\s+", " ", line).strip()
            line = re.sub(r"\*\*([^*]+)\*\*", r"\1", line)
            line = re.sub(r"\*([^*]+)\*", r"\1", line)
            line = re.sub(r"`([^`]+)`", r"\1", line)
            line = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", line)
            if len(line) > 120:
                line = line[:117].rstrip() + "..."
            return line
        if not p.startswith("#") and p:
            break  # stop scanning for blockquote once we hit real content
    # Second pass: first real paragraph
    for p in paras:
        p = p.strip()
        if not p or p.startswith("#") or p.startswith(">") or p.startswith("|") or p.startswith("- "):
            continue
        line = re.sub(r"\s+", " ", p)
        line = re.sub(r"\*\*([^*]+)\*\*", r"\1", line)
        line = re.sub(r"\*([^*]+)\*", r"\1", line)
        line = re.sub(r"`([^`]+)`", r"\1", line)
        line = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", line)
        if len(line) > 120:
            line = line[:117].rstrip() + "..."
        return line
    return ""


def extract(path: pathlib.Path) -> tuple[str, str]:
    text = path.read_text(encoding="utf-8")
    fm = FRONTMATTER.match(text)
    meta = {}
    body = text
    if fm:
        meta = yaml_lite(fm.group(1))
        body = text[fm.end():]
    # Title
    h1 = H1.search(body)
    title = (h1.group(1).strip() if h1 else meta.get("name", path.stem))
    # Description — apple pages use `description:`, merlib pages use `one_liner:`
    desc = meta.get("description") or meta.get("one_liner") or first_paragraph(body) or ""
    if len(desc) > 200:
        desc = desc[:197].rstrip() + "..."
    return title, desc


def tracked_files(folder: pathlib.Path):
    """Files under `folder` that git tracks or has staged; None when git can't say."""
    try:
        out = subprocess.run(["git", "-C", str(folder), "ls-files", "-z", "--", "."],
                             capture_output=True, text=True, check=True).stdout
    except (OSError, subprocess.CalledProcessError):
        return None
    return {folder / p for p in out.split("\0") if p}


def main():
    WIKI = resolve_wiki()
    tracked = tracked_files(WIKI) if "--tracked-only" in sys.argv else None
    pages_by_cat: dict[str, list[tuple[str, str, str]]] = {c: [] for c in CATEGORY_ORDER}
    extras: dict[str, list[tuple[str, str, str]]] = {}

    for path in sorted(WIKI.rglob("*.md")):
        rel = path.relative_to(WIKI)
        if tracked is not None and path not in tracked:
            continue
        if rel.name in {"INDEX.md", "README.md", "log.md"} or rel.name.endswith(".lesser.md"):
            continue  # .lesser.md = subordinate fm-mlx takes, not canonical pages
        parts = rel.parts
        if len(parts) < 2:
            continue  # top-level files (none expected)
        cat = parts[0]
        title, desc = extract(path)
        entry = (str(rel), title, desc)
        if cat in pages_by_cat:
            pages_by_cat[cat].append(entry)
        else:
            extras.setdefault(cat, []).append(entry)

    lines = [
        "# Wiki Index",
        "",
        "*Auto-generated by `bin/wiki-index.py`. Do not hand-edit — your changes will be overwritten.*",
        "",
    ]

    for cat in CATEGORY_ORDER:
        entries = pages_by_cat[cat]
        if not entries:
            continue
        tagline = CATEGORY_TAGLINE.get(cat, "")
        lines.append(f"## `{cat}/` — {tagline}" if tagline else f"## `{cat}/`")
        lines.append("")
        for rel, title, desc in entries:
            if desc:
                lines.append(f"- `{rel}` — **{title}** — {desc}")
            else:
                lines.append(f"- `{rel}` — **{title}**")
        lines.append("")

    for cat in sorted(extras):
        lines.append(f"## `{cat}/`")
        lines.append("")
        for rel, title, desc in extras[cat]:
            if desc:
                lines.append(f"- `{rel}` — **{title}** — {desc}")
            else:
                lines.append(f"- `{rel}` — **{title}**")
        lines.append("")

    output = "\n".join(lines).rstrip() + "\n"
    if "--stdout" in sys.argv:
        sys.stdout.write(output)
    else:
        out_path = resolve_wiki() / "INDEX.md"
        out_path.write_text(output, encoding="utf-8")
        n = output.count("\n- ")
        print(f"wrote {out_path} ({n} entries, {len(output.splitlines())} lines)")


if __name__ == "__main__":
    main()
