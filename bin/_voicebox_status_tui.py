"""voicebox-status in the shared 2026 look (apple/bin/_tui2026.py).

Same sources as the bash version: /health + /profiles on the local server,
the Syncthing queue dirs, voicebox-log.jsonl, the heartbeat.
Usage (via voicebox-status): once, or --watch (live, 10 s).
"""
import glob, json, os, subprocess, sys, time, urllib.request
from datetime import datetime

sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
import _tui2026 as T
from _tui2026 import C, RST, BOLD

EP = os.environ.get("VOICEBOX_ENDPOINT", "http://127.0.0.1:17493")
Q = os.path.expanduser("~/work/comms/queue")
D = {k: os.path.join(Q, "voicebox-" + k) for k in ("inbox", "processed", "failed", "results")}
LOG, HB = os.path.join(Q, "voicebox-log.jsonl"), os.path.join(Q, "voicebox-heartbeat.json")


def get(path):
    try:
        with urllib.request.urlopen(EP + path, timeout=1) as r:
            return json.loads(r.read())
    except Exception:
        return None


def size(n):
    return f"{n/1048576:.1f}M" if n >= 1048576 else f"{n//1024}K" if n >= 1024 else f"{n}B"


def fetch():
    st = {"health": get("/health")}
    st["profiles"] = get("/profiles") if st["health"] else None
    st["count"] = {k: len(glob.glob(os.path.join(d, "*.wav" if k == "results" else "*.json"))) for k, d in D.items()}
    st["pending"] = []
    for f in sorted(glob.glob(os.path.join(D["inbox"], "*.json")))[:8]:
        try:
            d = json.load(open(f))
            st["pending"].append((d.get("id") or "?", d.get("profile") or d.get("profile_id") or "?", len(d.get("text") or "")))
        except Exception:
            pass
    wavs = sorted(glob.glob(os.path.join(D["results"], "*.wav")), key=lambda p: -os.path.getmtime(p))[:6]
    st["results"] = [(os.path.basename(p)[:-4], os.path.getsize(p), os.path.getmtime(p)) for p in wavs]
    st["events"] = []
    try:
        for ln in open(LOG).readlines()[-5:]:
            st["events"].append(json.loads(ln))
    except Exception:
        pass
    try:
        st["hb"] = json.load(open(HB)).get("ts", "")
    except Exception:
        st["hb"] = ""
    port = EP.rsplit(":", 1)[-1]
    st["pid"] = subprocess.run(["lsof", "-nP", f"-iTCP:{port}", "-sTCP:LISTEN", "-t"],
                               capture_output=True, text=True).stdout.split("\n")[0]
    return st


def draw(st, iv=None):
    W = T.width(150)
    h = st["health"]
    out = [T.header("voicebox", "local text-to-speech",
                    datetime.now().strftime("%H:%M:%S") + (f" · every {iv:g}s" if iv else ""), W), ""]
    c = st["count"]
    run = (T.chip(f"running · {h.get('status', '?')}", None, "green") if h
           else T.chip("NOT running — start with: voicebox-start", None, "red"))
    out.append(T.chips([run, T.chip("inbox", c["inbox"], "yellow" if c["inbox"] else "sub"),
                        T.chip("processed", c["processed"], "teal"), T.chip("failed", c["failed"], "red"),
                        T.chip("results", c["results"], "mauve")]))
    out.append("")
    half = (W - 1) // 2
    L = []
    if h:
        rows = []
        for key, label in (("model_loaded", "model loaded"), ("model_downloaded", "model on disk"),
                           ("model_size", "model size"), ("backend_type", "backend"),
                           ("backend_variant", "variant"), ("gpu_available", "GPU"), ("gpu_type", "GPU type"),
                           ("vram_used_mb", "VRAM used")):
            if h.get(key) not in (None, ""):
                v = h[key]
                if isinstance(v, bool):
                    v = f"{C['green']}✓{RST}" if v else f"{C['red']}✗{RST}"
                rows.append(f"{C['sub']}{label:<15}{RST} {C['text']}{v}{RST}")
        if h.get("gpu_compatibility_warning"):
            rows.append(f"{C['yellow']}⚠ {h['gpu_compatibility_warning']}{RST}")
        L += T.panel("✚ HEALTH", rows, half, accent="green")
        pr = [f"{C['sub']}{(p.get('id') or '?')[:8]}{RST}  {C['text']}{BOLD}{(p.get('name') or '')}{RST}  "
              f"{C['sub']}{p.get('sample_count', 0)} samples{RST}" for p in (st["profiles"] or [])]
        L += T.panel(f"◉ PROFILES · {len(pr)}", pr or [T.dim("none")], half, accent="blue")
    else:
        L += T.panel("✚ HEALTH", [T.dim(f"server not answering on {EP}")], half, accent="red")
    pend = [f"{C['yellow']}{i:>2}{RST} {C['text']}{pid}{RST}  {C['sub']}{prof} · {n}ch{RST}"
            for i, (pid, prof, n) in enumerate(st["pending"], 1)]
    L += T.panel(f"◷ PENDING · {c['inbox']}", pend or [T.dim("inbox empty")], half, accent="yellow")
    R = []
    res = [f"{C['green']}✓{RST} {C['text']}{n}{RST}  {C['sub']}{size(sz)} · {T.hm(time.time() - m)} ago{RST}"
           for n, sz, m in st["results"]]
    R += T.panel(f"♪ RESULTS · {c['results']}", res or [T.dim("none yet")], W - half - 1, accent="mauve")
    ev = []
    for d in st["events"]:
        e = d.get("event", "?")
        col = {"done": "green", "failed": "red", "start": "blue"}.get(e, "sub")
        extra = ""
        if e == "done":
            extra = f"{(d.get('bytes') or 0)//1024}K · {d.get('elapsed_s') or 0:.0f}s"
        elif e == "start":
            extra = f"{d.get('chars') or 0}ch"
        elif e == "failed":
            extra = (d.get("error") or "")[:50]
        ev.append(f"{C['sub']}{(d.get('ts') or '')[11:19]}{RST} {C[col]}{e:<7}{RST} {C['text']}{(d.get('id') or '')[:40]}{RST} {C['sub']}{extra}{RST}")
    R += T.panel("≡ EVENTS", ev or [T.dim("no log yet")], W - half - 1, accent="teal")
    out += T.side_by_side(L, R, half)
    foot = T.dim(f"heartbeat {st['hb'] or '?'}" + (f" · PID {st['pid']}" if st["pid"] else ""))
    out.append(T.keys([("q", "quit"), ("r", "refresh")], foot) if iv else " " + foot)
    return "\n".join(out)


if __name__ == "__main__":
    if "--watch" in sys.argv or "-w" in sys.argv:
        T.live(fetch, draw, 10)
    else:
        print(draw(fetch()))
