"""_tui2026 — the ONE shared look for every terminal dashboard in apple/bin + convey.

Change a colour or a border here and every tool follows. Stdlib only.

ANSI tools (print / full-screen loop):  ocrs, apple-energy now/live, convey status,
    guidance, disk-overview, voicebox-status
curses tools (pickers):                  sessions, wav  → use curses_theme()

Building blocks
    C / RST / BOLD             palette (Catppuccin Mocha, truecolor)
    vlen(s) / fit(s, w)        visible width / clip+pad, ANSI-aware
    header(title, sub, right)  the top bar
    chip(label, n, color)      "● 12 pending"
    chips([...])               a row of chips
    panel(title, lines, w, h=None, accent, focused)   rounded box
    bar(frac, w) / heat(frac)  gradient bar / green→yellow→red
    meter(frac, w)             usage bar coloured by how full it is
    sparkline(vals)
    keys([("q","quit"), ...])  footer key hints
    live(fetch, draw, interval, on_key) alt-screen refresh loop
    curses_theme()             same palette as curses colour pairs
Import from anywhere:
    sys.path.insert(0, os.path.expanduser("~/work/apple/bin")); import _tui2026 as T
"""
import os, re, select, shutil, sys, termios, time, tty, unicodedata
from datetime import datetime

# ── palette ──────────────────────────────────────────────────────────
# Terminal.app (2.14, macOS 15) garbles 24-bit colour → nearest xterm-256 there.
# Rulebook: wiki/concepts/tui-rulebook.md. Terminal.app → 256 EVEN IF COLORTERM=truecolor
# (inherited from iTerm shells, it lies). Override: TUI_COLOR=truecolor|256.
_force = os.environ.get("TUI_COLOR", "").lower()
TRUECOLOR = (_force in ("truecolor", "24bit")) or (
    _force != "256" and os.environ.get("TERM_PROGRAM") != "Apple_Terminal")

def _x256(r, g, b):
    """Nearest xterm-256 index: 6x6x6 cube or 24-step grey ramp."""
    lv = [0, 95, 135, 175, 215, 255]
    q = lambda v: min(range(6), key=lambda i: abs(lv[i] - v))
    ci = 16 + 36 * q(r) + 6 * q(g) + q(b)
    cd = (lv[q(r)] - r) ** 2 + (lv[q(g)] - g) ** 2 + (lv[q(b)] - b) ** 2
    gi = max(0, min(23, round(((r + g + b) / 3 - 8) / 10)))
    gv = 8 + 10 * gi
    gd = (gv - r) ** 2 + (gv - g) ** 2 + (gv - b) ** 2
    return 232 + gi if gd < cd else ci

def fg(r, g, b):
    return f"\033[38;2;{r};{g};{b}m" if TRUECOLOR else f"\033[38;5;{_x256(r, g, b)}m"
def bg(r, g, b):
    return f"\033[48;2;{r};{g};{b}m" if TRUECOLOR else f"\033[48;5;{_x256(r, g, b)}m"

RGB = dict(text=(205, 214, 244), sub=(127, 132, 156), line=(69, 71, 90),
           blue=(137, 180, 250), green=(166, 227, 161), red=(243, 139, 168),
           yellow=(249, 226, 175), mauve=(203, 166, 247), teal=(148, 226, 213),
           peach=(250, 179, 135))
XTERM256 = dict(text=189, sub=103, line=239, blue=111, green=151, red=211,
                yellow=223, mauve=183, teal=116, peach=216, bar=235, sel=237)
C = {k: fg(*v) for k, v in RGB.items()}
RST, BOLD, UL = "\033[0m", "\033[1m", "\033[4m"
BAR_BG, SEL_BG, MARK_BG = bg(30, 30, 46), bg(49, 50, 68), bg(62, 56, 92)

_ANSI = re.compile(r"\033\[[0-9;:]*m|\033\]8;;[^\033]*\033\\")

def strip(s): return _ANSI.sub("", s)
def vlen(s):
    """Visible columns: emoji / CJK count as 2, combining marks as 0."""
    n = 0
    for ch in strip(s):
        if unicodedata.combining(ch) or ch in "\u200b\u200c\u200d\ufe0f":
            continue
        n += 2 if unicodedata.east_asian_width(ch) in ("W", "F") else 1
    return n

def fit(s, w):
    """Clip to w visible columns (… if cut) and pad to exactly w."""
    s = _ANSI.sub(lambda m: m.group(0) if m.group(0).endswith("m") else "", s)
    if vlen(s) <= w: return s + " " * (w - vlen(s))
    out, n, i = "", 0, 0
    while i < len(s) and n < w - 1:
        if s[i] == "\033":
            j = s.index("m", i) + 1; out += s[i:j]; i = j; continue
        cw = vlen(s[i])
        if n + cw > w - 1: break
        out += s[i]; n += cw; i += 1
    return out + "…" + RST

def width(cap=None):
    w = shutil.get_terminal_size((120, 40)).columns
    return min(w, cap) if cap else w

def height(): return shutil.get_terminal_size((120, 40)).lines

# ── pieces ───────────────────────────────────────────────────────────
def header(title, sub="", right=None, w=None):
    w = w or width()
    right = right if right is not None else datetime.now().strftime("%H:%M:%S")
    l = f"{BAR_BG} {C['mauve']}{BOLD}◆ {title}{RST}{BAR_BG}" + (f"  {C['sub']}{sub}{RST}{BAR_BG}" if sub else "")
    r = f"{C['sub']}{right} {RST}{BAR_BG}"
    return l + BAR_BG + " " * max(1, w - vlen(l) - vlen(r)) + r + RST

def chip(label, n=None, color="blue"):
    col = C.get(color, color)
    num = f" {BOLD}{n}{RST}" if n is not None else ""
    return f"{col}●{RST}{num} {C['sub']}{label}{RST}"

def chips(items, sep="   "):
    return " " + sep.join(items)

def panel(title, lines, w, h=None, accent="line", focused=False):
    """Rounded box. lines may be str or (str, bg_escape) for a highlighted row."""
    acc = C.get(accent, accent)
    lc = acc if focused else C["line"]
    t = f" {acc}{BOLD}{title}{RST} " if title else ""
    out = [lc + "╭─" + RST + t + lc + "─" * max(0, w - 3 - vlen(t)) + "╮" + RST]
    body = list(lines)
    if h is not None: body = (body + [""] * h)[: max(0, h - 2)]
    for l in body:
        bgc = ""
        if isinstance(l, tuple): l, bgc = l
        inner = fit(l, w - 4)
        if bgc: inner = bgc + inner.replace(RST, RST + bgc) + RST
        out.append(lc + "│" + RST + " " + inner + " " + lc + "│" + RST)
    return out + [lc + "╰" + "─" * (w - 2) + "╯" + RST]

def side_by_side(L, R, lw, gap=1):
    return [(L[i] if i < len(L) else " " * lw) + " " * gap + (R[i] if i < len(R) else "")
            for i in range(max(len(L), len(R)))]

def heat(frac):
    """0..1 → green → yellow → red escape."""
    st = [RGB["green"], RGB["yellow"], RGB["red"]]
    t = max(0.0, min(1.0, frac)); k = 0 if t < .5 else 1; u = (t - .5 * k) * 2
    a, b = st[k], st[k + 1]
    return fg(*(int(a[i] + (b[i] - a[i]) * u) for i in range(3)))

def bar(frac, w, track="─"):
    """Blue→green gradient progress bar."""
    frac = max(0.0, min(1.0, frac)); out = ""
    a, b = RGB["blue"], RGB["green"]
    for i in range(w):
        t = i / max(1, w - 1)
        col = fg(*(int(a[j] + (b[j] - a[j]) * t) for j in range(3)))
        if i < int(frac * w): out += col + "█"
        elif i < frac * w: out += col + "▌"
        else: out += C["line"] + track
    return out + RST

def meter(frac, w, track="·"):
    """Usage bar coloured by fullness (green ok → red full)."""
    frac = max(0.0, min(1.0, frac)); n = frac * w; full = int(n); half = n - full >= .5
    return heat(frac) + "█" * full + ("▌" if half else "") + C["line"] + track * (w - full - half) + RST

SPARK = "▁▂▃▄▅▆▇█"
def sparkline(vals):
    m = max(vals) if vals else 0
    m = m or 1
    return "".join((C["teal"] + SPARK[min(7, int(v / m * 7.999))]) if v else (C["line"] + "·") for v in vals) + RST

def keys(pairs, extra=""):
    k = "  ".join(f"{BOLD}{C['text']}{a}{RST} {C['sub']}{b}{RST}" for a, b in pairs)
    return " " + k + (f"   {extra}" if extra else "")

def dim(s): return f"{C['sub']}{s}{RST}"
def col(name, s, bold=False): return f"{C[name]}{BOLD if bold else ''}{s}{RST}"

def hm(sec):
    """Compact duration: 45s · 12m · 3h05m · 2d04h."""
    if sec is None or sec < 0: return "—"
    sec = int(sec)
    if sec < 60: return f"{sec}s"
    d, sec = divmod(sec, 86400); h, sec = divmod(sec, 3600); m = sec // 60
    return f"{d}d{h:02d}h" if d else f"{h}h{m:02d}m" if h else f"{m}m"

# ── full-screen loop ─────────────────────────────────────────────────
def live(fetch, draw, interval=2.0, on_key=None, auto=True, on_mouse=None, capture=None):
    """Alt-screen loop. fetch() -> state (slow: network/subprocess); draw(state, interval) -> str.
    on_key(k, state) -> 'quit' | 'refresh' | None (None = just redraw).
    Built in: q/Esc/Ctrl-C quit, r refresh, +/- interval. Refetches every `interval` s.
    auto=False: NO timer at all — fetch only on start and on r (for tools that must
    never poll, e.g. guidance).
    on_mouse(button, x, y, pressed, state) -> same returns as on_key. Opt-in: only
    when given is SGR mouse reporting turned on (rulebook rule 3). x/y are 1-based
    screen cells; button 0 = left, 64/65 = wheel up/down.
    capture(k) -> True takes the key before the built-ins (for a text field: q, r, Esc)."""
    fd = sys.stdin.fileno(); old = termios.tcgetattr(fd)
    sys.stdout.write("\033[?1049h\033[?25l" + ("\033[?1000h\033[?1006h" if on_mouse else ""))
    try:
        tty.setcbreak(fd)
        st = fetch(); last = time.time(); dirty = True; size = None
        while True:
            cur = shutil.get_terminal_size((120, 40))
            if dirty or cur != size:          # redraw on change or window resize
                sys.stdout.write("\033[H\033[2J" + draw(st, interval)); sys.stdout.flush()
                dirty, size = False, cur
            r, _, _ = select.select([sys.stdin], [], [], 0.25)
            if not r:
                if auto and time.time() - last >= interval:
                    st = fetch(); last = time.time(); dirty = True
                continue
            dirty = True
            k = os.read(fd, 64).decode(errors="ignore")
            if on_mouse and k.startswith("\x1b[<"):
                act = None
                for m in re.finditer(r"\x1b\[<(\d+);(\d+);(\d+)([Mm])", k):
                    act = on_mouse(int(m[1]), int(m[2]), int(m[3]), m[4] == "M", st) or act
                if act == "quit": break
                if act == "refresh": st = fetch(); last = time.time()
                continue
            if capture and capture(k): continue
            if k in ("q", "Q") or k == "\x1b": break
            if auto and k == "+": interval = min(60, interval + 1); continue
            if auto and k == "-": interval = max(1, interval - 1); continue
            act = on_key(k, st) if on_key else None
            if act == "quit": break
            if k in ("r", "R") or act == "refresh":
                st = fetch(); last = time.time()
    except KeyboardInterrupt:
        pass
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, old)
        sys.stdout.write(("\033[?1006l\033[?1000l" if on_mouse else "") + "\033[?25h\033[?1049l"); sys.stdout.flush()


# ── curses ───────────────────────────────────────────────────────────
def curses_theme(extra=None):
    """Same palette as curses attrs. Returns dict: text sub line title key hit teal
    bar bar_hi bar_txt line_hi + s_* (selected-row variants) + any extra
    {name: colorname} pairs (also with s_ variants)."""
    import curses
    th = {}
    try:
        curses.use_default_colors()
        rich = curses.COLORS >= 256
        basic = dict(text=curses.COLOR_WHITE, sub=8, line=8, blue=curses.COLOR_BLUE,
                     green=curses.COLOR_GREEN, red=curses.COLOR_RED, yellow=curses.COLOR_YELLOW,
                     mauve=curses.COLOR_MAGENTA, teal=curses.COLOR_CYAN, peach=curses.COLOR_YELLOW,
                     bar=curses.COLOR_BLACK, sel=curses.COLOR_BLUE)
        P = XTERM256 if rich else basic
        n = [10]
        def pair(f, b=-1, extra_attr=0):
            curses.init_pair(n[0], P[f] if isinstance(f, str) else f, P[b] if isinstance(b, str) else b)
            n[0] += 1
            return curses.color_pair(n[0] - 1) | extra_attr
        B = curses.A_BOLD
        th.update(bar=pair("sub", "bar"), bar_hi=pair("mauve", "bar", B), bar_txt=pair("text", "bar"),
                  line=pair("line"), line_hi=pair("mauve"), text=pair("text"), sub=pair("sub"),
                  title=pair("mauve", -1, B), key=pair("text", -1, B), hit=pair("yellow", -1, B),
                  teal=pair("teal"),
                  s_text=pair("text", "sel", B), s_sub=pair("sub", "sel"),
                  s_title=pair("mauve", "sel", B), s_hit=pair("yellow", "sel", B))
        for name, cname in (extra or {}).items():
            th[name] = pair(cname, -1, B)
            th["s_" + name] = pair(cname, "sel", B)
        curses.init_pair(2, P["teal"], -1); curses.init_pair(3, P["sub"], -1)  # legacy pairs
    except Exception:
        for k in ("bar", "bar_hi", "bar_txt", "line", "line_hi", "text", "sub", "title", "key",
                  "hit", "teal", "s_text", "s_sub", "s_title", "s_hit"):
            th[k] = 0
        for name in (extra or {}):
            th[name] = 0; th["s_" + name] = 0
        import curses as _c
        for k in list(th):
            if k.startswith("s_"): th[k] = _c.A_REVERSE
    return th

def curses_box(put, top, bottom, W, title, title_attr, line_attr):
    """Draw the rounded panel in curses via put(y, x, text, attr)."""
    put(top, 0, "╭─", line_attr)
    x = put(top, 2, title, title_attr)
    put(top, x, "─" * max(0, W - x - 1), line_attr); put(top, W - 1, "╮", line_attr)
    for y in range(top + 1, bottom):
        put(y, 0, "│", line_attr); put(y, W - 1, "│", line_attr)
    put(bottom, 0, "╰" + "─" * max(0, W - 2) + "╯", line_attr)
