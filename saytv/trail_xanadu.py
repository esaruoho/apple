#!/usr/bin/env python3
# FEATURE-CARD >> features/saytv.feature
"""SayTV's branches into the Xanadu archive. This Mac only; nothing goes out.

  trail_xanadu.py "<trail name>" <anchor> "<where it was reached from>" [--dry]

Adds the passage to the named Xanadu trail and keeps a remark on it saying which board and which
marked part led there, both signed "SayTV". Xanadu only ever appends to its files in xanadu/mine/;
a step is taken out again in the Xanadu reader. The same step or remark is not written twice.
Prints one line of JSON: {"trail": id|null, "remark": id|null} or {"error": ...}.
"""
import contextlib, io, json, os, sys
from pathlib import Path

def main():
    args = [a for a in sys.argv[1:] if a != '--dry']; dry = '--dry' in sys.argv
    if len(args) < 2: print(json.dumps(dict(error='usage: trail_xanadu.py "<trail>" <anchor> "<from>"'))); return
    trail, anchor, note = ' '.join(args[0].split())[:80], args[1], (args[2] if len(args) > 2 else '').strip()
    home = Path(os.environ.get('SAYTV_XANADU_HOME') or Path.home() / 'work/xanadu')
    try:
        sys.path.insert(0, str(home / 'docuverse'))
        with contextlib.redirect_stdout(io.StringIO()): import server as S
        seen = [json.loads(l) for l in (home / 'mine/lists.jsonl').read_text(encoding='utf-8').splitlines() if l.strip()] if (home / 'mine/lists.jsonl').exists() else []
        has_step = any(e.get('do') == 'add' and e.get('trail') == trail and e.get('anchor') == anchor for e in seen)
        has_note = any(e.get('do') == 'note' and e.get('anchor') == anchor and e.get('words') == note for e in seen)
        out = dict(trail=None, remark=None, dry=dry)
        if dry: S.where(dict(anchor=anchor)); out.update(would_add=not has_step, would_remark=bool(note) and not has_note)
        else:
            if not has_step: out['trail'] = S.act(dict(do='add', trail=trail, anchor=anchor), by='SayTV', via='saytv')
            if note and not has_note: out['remark'] = S.act(dict(do='note', anchor=anchor, text=note, sort='note'), by='SayTV', via='saytv')
        print(json.dumps(out, ensure_ascii=False, default=str))
    except Exception as e:
        print(json.dumps(dict(error=f'{type(e).__name__}: {e}'), ensure_ascii=False))

if __name__ == '__main__': main()
