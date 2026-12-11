"""_termcolor — pick the colour depth the CURRENT terminal can actually draw.

Rule (wiki/concepts/findterm-terminal-tab-search.md, "TUI colour rule"):
  iTerm2 (TERM_PROGRAM=iTerm.app), or COLORTERM=truecolor/24bit outside Terminal.app
      → 24-bit  ESC[38;2;R;G;Bm
  Terminal.app (TERM_PROGRAM=Apple_Terminal) and anything unknown
      → 256-colour  ESC[38;5;Nm   (Terminal.app garbles 24-bit; COLORTERM is
        often inherited from an iTerm parent shell, so never trust it there)
Override: FINDTERM_COLOR=truecolor|256.

Every TUI in this repo should build its colours with fg()/bg() from here.
"""
import os


def truecolor():
    force = os.environ.get("FINDTERM_COLOR", "").lower()
    if force in ("truecolor", "24bit"):
        return True
    if force == "256":
        return False
    prog = os.environ.get("TERM_PROGRAM", "")
    if prog == "Apple_Terminal":
        return False
    if prog in ("iTerm.app", "WezTerm", "ghostty", "vscode"):
        return True
    return os.environ.get("COLORTERM", "").lower() in ("truecolor", "24bit")


def rgb_to_256(r, g, b):
    """Nearest xterm-256 index: 6x6x6 cube or the 24-step grey ramp."""
    def q(v):
        return 0 if v < 48 else 1 if v < 115 else (v - 35) // 40
    cr, cg, cb = q(r), q(g), q(b)
    lv = [0, 95, 135, 175, 215, 255]
    cube = (lv[cr], lv[cg], lv[cb])
    grey_i = max(0, min(23, round((((r + g + b) / 3) - 8) / 10)))
    grey = 8 + grey_i * 10
    d = lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2
    if d((grey, grey, grey)) < d(cube):
        return 232 + grey_i
    return 16 + 36 * cr + 6 * cg + cb


TRUE = truecolor()


def fg(r, g, b):
    return f"\033[38;2;{r};{g};{b}m" if TRUE else f"\033[38;5;{rgb_to_256(r, g, b)}m"


def bg(r, g, b):
    return f"\033[48;2;{r};{g};{b}m" if TRUE else f"\033[48;5;{rgb_to_256(r, g, b)}m"
