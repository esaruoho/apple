"""2026 TUI look for `apple-energy now` (and `apple-energy live`).

Same data as the classic table (top's POWER column = Activity Monitor's
Energy Impact, annotated by _apple_energy.describe), drawn as a dashboard:
header bar, power-source chips, rounded panel, per-row impact bars.
Back-link: FEATURE-CARD >> features/apple-energy.feature
"""
import os, re, select, shutil, subprocess, sys, termios, time, tty
from datetime import datetime

import _apple_energy as ae

sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
import _tui2026 as T                       # the one shared look
from _tui2026 import C, RST, BOLD, vlen, panel, heat
ANSI = T._ANSI
def bar(v, vmax, w): return T.meter(v / vmax if vmax else 0, w)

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
    out.append(T.header("energy", "top processes by Energy Impact",
                        f"{datetime.now():%H:%M:%S}{' · every %gs' % interval if live else ''}", W))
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
    out += panel(f"⚡ NOW · {len(rows)}", body, W, accent="peach")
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
    T.live(lambda: sample(n), lambda rows, iv: render(rows, True, iv), 2.0)

if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
    main()
