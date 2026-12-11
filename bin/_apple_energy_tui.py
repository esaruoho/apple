"""2026 TUI look for `apple-energy now` (and `apple-energy live`).

Same data as the classic table (top's POWER column = Activity Monitor's
Energy Impact, annotated by _apple_energy.describe), drawn as a dashboard:
header bar, power-source chips, rounded panel, per-row impact bars.
Back-link: FEATURE-CARD >> features/apple-energy.feature
"""
import os, re, select, shutil, subprocess, sys, termios, time, tty
from datetime import datetime

import _apple_energy as ae

def fg(r, g, b): return f"\033[38;2;{r};{g};{b}m"
def bg(r, g, b): return f"\033[48;2;{r};{g};{b}m"
RST, BOLD = "\033[0m", "\033[1m"
C = dict(text=fg(205, 214, 244), sub=fg(127, 132, 156), line=fg(69, 71, 90),
         blue=fg(137, 180, 250), green=fg(166, 227, 161), red=fg(243, 139, 168),
         yellow=fg(249, 226, 175), mauve=fg(203, 166, 247), teal=fg(148, 226, 213),
         peach=fg(250, 179, 135))
BAR_BG = bg(30, 30, 46)
ANSI = re.compile(r"\033\[[0-9;]*m|\033\]8;;[^\033]*\033\\")

def vlen(s): return len(ANSI.sub("", s))

def fit(s, w):
    s = ANSI.sub(lambda m: m.group(0) if m.group(0).endswith("m") else "", s)  # drop OSC links
    if vlen(s) <= w: return s + " " * (w - vlen(s))
    out, n, i = "", 0, 0
    while i < len(s) and n < w - 1:
        if s[i] == "\033":
            j = s.index("m", i) + 1; out += s[i:j]; i = j; continue
        out += s[i]; n += 1; i += 1
    return out + "…" + RST

def panel(title, lines, w, accent):
    t = f" {accent}{BOLD}{title}{RST} "
    out = [C["line"] + "╭─" + RST + t + C["line"] + "─" * max(0, w - 3 - vlen(t)) + "╮" + RST]
    out += [C["line"] + "│" + RST + " " + fit(l, w - 4) + " " + C["line"] + "│" + RST for l in lines]
    return out + [C["line"] + "╰" + "─" * (w - 2) + "╯" + RST]

def heat(t):
    """0..1 → green → yellow → red."""
    stops = [(166, 227, 161), (249, 226, 175), (243, 139, 168)]
    t = max(0.0, min(1.0, t)); k = 0 if t < .5 else 1; u = (t - .5 * k) * 2
    a, b = stops[k], stops[k + 1]
    return fg(*(int(a[i] + (b[i] - a[i]) * u) for i in range(3)))

def bar(v, vmax, w):
    f = v / vmax if vmax else 0
    n = f * w
    return heat(f) + "█" * int(n) + ("▌" if n - int(n) >= .5 else "") + C["line"] + "·" * (w - int(n) - (1 if n - int(n) >= .5 else 0)) + RST

def sample(n):
    top = subprocess.run(["top", "-l", "2", "-s", "1", "-n", str(n), "-o", "power",
                          "-stats", "pid,command,power"], capture_output=True, text=True).stdout.splitlines()
    hdrs = [i for i, l in enumerate(top) if l.strip().startswith("PID")]
    rows = []
    if hdrs:
        for l in top[hdrs[-1] + 1:]:
            p = l.split()
            if len(p) >= 3 and p[0].isdigit():
                try: rows.append((p[0], " ".join(p[1:-1]), float(p[-1])))
                except ValueError: pass
    info, args = ae.proc_maps()
    sm = ae.session_map(info)
    out = []
    for pid, topcmd, pw in rows[:n]:
        proc, detail = ae.describe(pid, info, args, sm, False, topcmd)
        out.append((pid, proc, detail, pw))
    return out

def power_source():
    t = subprocess.run(["pmset", "-g", "batt"], capture_output=True, text=True).stdout
    src = "AC" if "AC Power" in t else "battery" if "Battery Power" in t else "?"
    m = re.search(r"(\d+)%;\s*([^;]+);\s*([^\n]*)", t)
    return src, (m.group(1) if m else None), (m.group(2).strip() if m else ""), (m.group(3).strip() if m else "")

def render(rows, live=False, interval=2):
    cols, lines = shutil.get_terminal_size((120, 40))
    W = min(cols, 140)
    out = []
    left = f"{BAR_BG} {C['mauve']}{BOLD}◆ energy{RST}{BAR_BG} {C['sub']}top processes by Energy Impact{RST}{BAR_BG}"
    right = f"{C['sub']}{datetime.now():%H:%M:%S}{' · every %gs' % interval if live else ''} {RST}{BAR_BG}"
    out.append(left + BAR_BG + " " * max(1, W - vlen(left) - vlen(right)) + right + RST)
    src, pct, state, rem = power_source()
    total = sum(r[3] for r in rows)
    chips = [f"{C['yellow'] if src == 'battery' else C['green']}●{RST} {BOLD}{src}{RST}"]
    if pct: chips.append(f"{C['teal']}●{RST} {BOLD}{pct}%{RST} {C['sub']}{state}{(' · ' + rem) if rem and 'present' not in rem else ''}{RST}")
    chips.append(f"{C['peach']}●{RST} {BOLD}{total:.0f}{RST} {C['sub']}total impact (top {len(rows)}){RST}")
    if rows: chips.append(f"{C['red']}●{RST} {C['sub']}hog{RST} {BOLD}{rows[0][1]}{RST}")
    out += ["", " " + "   ".join(chips), ""]

    vmax = max((r[3] for r in rows), default=1) or 1
    bw = max(10, min(24, W // 6))
    pw, nw = 7, 24
    dw = W - 4 - 3 - pw - nw - bw - 8 - 3
    body = [f"{C['sub']}{'#':>2} {'PID':>{pw}}  {'process':<{nw}} {'what it is':<{dw}} {'impact':>{bw + 7}}{RST}"]
    for i, (pid, proc, detail, p) in enumerate(rows, 1):
        name = proc if len(proc) <= nw else proc[: nw - 1] + "…"
        det = ANSI.sub("", detail or "")
        det = det if len(det) <= dw else det[: dw - 1] + "…"
        body.append(f"{C['sub']}{i:>2}{RST} {C['sub']}{pid:>{pw}}{RST}  {C['text']}{BOLD}{name:<{nw}}{RST} "
                    f"{C['sub']}{det:<{dw}}{RST} {bar(p, vmax, bw)} {heat(p / vmax)}{BOLD}{p:6.1f}{RST}")
    if not rows: body.append(f"{C['sub']}no samples from top{RST}")
    out += panel(f"⚡ NOW · {len(rows)}", body, W, C["peach"])
    k = lambda x: f"{BOLD}{C['text']}{x}{RST}{C['sub']}"
    if live:
        out.append(f"{C['sub']} {k('q')} quit  {k('r')} refresh  {k('+/-')} interval   ·   jump/kill: apple-energy jump|kill <pid>{RST}")
    else:
        out.append(f"{C['sub']} {k('apple-energy live')} auto-refresh   {k('jump')} <pid|tty|name>   {k('kill')} <pid>   {k('off')} <name>   {k('claude')} sessions{RST}")
    return "\n".join(out)

def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "now"
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 15
    if mode != "live":
        print(render(sample(n))); return
    interval = 2.0
    fd = sys.stdin.fileno(); old = termios.tcgetattr(fd)
    sys.stdout.write("\033[?1049h\033[?25l")
    try:
        tty.setcbreak(fd)
        while True:
            frame = render(sample(n), True, interval)
            sys.stdout.write("\033[H\033[2J" + frame); sys.stdout.flush()
            r, _, _ = select.select([sys.stdin], [], [], interval)
            if r:
                k = os.read(fd, 8).decode(errors="ignore")
                if k in ("q", "Q", "\x1b"): break
                if k == "+": interval = min(30, interval + 1)
                if k == "-": interval = max(1, interval - 1)
    except KeyboardInterrupt:
        pass
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, old)
        sys.stdout.write("\033[?25h\033[?1049l"); sys.stdout.flush()

if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
    main()
