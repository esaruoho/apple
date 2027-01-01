#!/usr/bin/env python3
# -----------------------------------------------------------------------------
# gen-sessions.py -- plug the Claude CONVERSATIONS into the card tooling. Scans
# THIS repo's Claude transcripts and GENERATES SESSIONS.generated.md: every
# card-relevant session with its date span, a `claude --resume <id>` get-back
# command, and the card artifacts it touched. Conversation <-> tooling,
# auto-linked -- nobody hand-types the session list.
#
# This is what makes the ".session" leg of the triad recoverable: a card can
# always point back at the conversation that spawned it, by ID, clickably.
#
# Reads ONLY metadata + filename mentions; it never copies conversation content
# into the repo. Transcripts live OUTSIDE the repo and are machine-local, so this
# is defensive: if the transcripts dir is absent (another clone / CI) it leaves
# the existing generated file untouched and exits 0.
#
# Output is STABLE (date-level spans, sorted sets -- no minute timestamps or line
# counts) so it only changes when a new session appears or an existing one
# reaches a new day / touches a new artifact. No commit churn.
#
# FAST: remembers each transcript in ~/.cache/report-card/ and reads only what was
# added since the last commit. Card: esaruoho/apple features/session-cards-fast.feature
#
# Portable. Usage: python3 gen-sessions.py [--cards-dir <dir>]
# Card home: --cards-dir  >  $REPORT_CARDS_DIR  >  this script's dir.
# -----------------------------------------------------------------------------
import json, glob, os, re, sys

# Superset of every key the impulse-tracker original used, so migrating a repo
# onto this script can only ever ADD a session to the list, never drop one.
RELEVANCE = ('.feature', 'report card', 'report-card', 'convey', 'features/')
FEATURE_RE = re.compile(r'[A-Za-z0-9_./-]+\.feature')
TOOL_HINTS = ('gen-status.py', 'gen-sessions.py', 'print-card.py', 'STATUS.md',
              'INDEX.md', '.githooks/pre-commit', '.githooks/post-merge',
              'report-card-stamp.sh', 'cards.conf')


def resolve_cards_dir(args):
    if '--cards-dir' in args:
        i = args.index('--cards-dir')
        d = args[i + 1]
        del args[i:i + 2]
        return os.path.abspath(d)
    env = os.environ.get('REPORT_CARDS_DIR')
    if env:
        return os.path.abspath(env)
    return os.path.dirname(os.path.abspath(__file__))


RUN_CHARS = frozenset('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_./-')


def feature_names(line):
    """Same matches as FEATURE_RE.findall(line), in linear time: the regex is quadratic on the
    long unbroken runs (pasted images) that fill transcripts."""
    out, pos, n = [], 0, len(line)
    while True:
        i = line.find('.feature', pos)
        if i < 0:
            return out
        start = i
        while start > pos and line[start - 1] in RUN_CHARS:
            start -= 1
        end = i + 8
        while end < n and line[end] in RUN_CHARS:
            end += 1
        k = line.rfind('.feature', start, end)
        if k > start:
            out.append(line[start:k + 8])
        pos = end


def new_state():
    return {'size': 0, 'mtime': 0, 'tail': '', 'first': None, 'last': None,
            'relevant': False, 'touched': []}


def scan(path, state=None):
    """Bring `state` up to date, reading only what was added since last time.
    Transcripts only grow; if the bytes before the old end differ, start over."""
    st = os.stat(path)
    if state and state['size'] == st.st_size and state['mtime'] == st.st_mtime_ns:
        return state
    with open(path, 'rb') as f:
        off = state['size'] if state else 0
        if off:
            f.seek(max(0, off - 64))
            if st.st_size < off or f.read(min(64, off)).hex() != state['tail']:
                state, off = None, 0
        state = dict(state or new_state())
        touched = set(state['touched'])
        f.seek(off)
        tail = bytes.fromhex(state['tail'])
        for raw in f:
            if not raw.endswith(b'\n'):
                break                      # half-written last line: next run reads it whole
            off += len(raw)
            tail = (tail + raw[-64:])[-64:]
            line = raw.decode('utf-8', 'replace')
            try:
                ts = json.loads(line).get('timestamp')
            except Exception:
                continue
            if ts:
                d = ts[:10]
                if state['first'] is None or d < state['first']: state['first'] = d
                if state['last'] is None or d > state['last']: state['last'] = d
            if not state['relevant']:
                lo = line.lower()
                state['relevant'] = any(k in lo for k in RELEVANCE)
            for m in feature_names(line):
                touched.add(m.split('/')[-1])
            for t in TOOL_HINTS:
                if t in line:
                    touched.add(t)
    state.update(size=off, mtime=st.st_mtime_ns, tail=tail.hex(), touched=sorted(touched))
    return state


def memo_path(root):
    # Outside the repo: machine-local, rebuilt from scratch if missing or damaged.
    slug = re.sub(r'[^A-Za-z0-9]', '-', root)
    return os.path.expanduser(f'~/.cache/report-card/sessions{slug}.json')


def load_memo(path):
    try:
        with open(path, encoding='utf-8') as f:
            m = json.load(f)
        return m['files'] if m.get('version') == 1 else {}
    except Exception:
        return {}


def save_memo(path, files):
    try:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        tmp = f'{path}.{os.getpid()}.tmp'
        with open(tmp, 'w', encoding='utf-8') as f:
            json.dump({'version': 1, 'files': files}, f)
        os.replace(tmp, path)
    except OSError:
        pass


def main():
    args = sys.argv[1:]
    cards_dir = resolve_cards_dir(args)
    # repo root = parent of the cards dir (features/ lives at the repo top)
    root = os.path.dirname(cards_dir)

    # Output filename is configurable so a repo that already references a
    # different name (e.g. CONVEY-SESSIONS.generated.md) can migrate onto this
    # script without breaking every doc that links to it.
    #   cards.conf:  sessions_file = CONVEY-SESSIONS.generated.md
    conf = {}
    cpath = os.path.join(cards_dir, 'cards.conf')
    if os.path.exists(cpath):
        for line in open(cpath, encoding='utf-8'):
            s = line.strip()
            if s and not s.startswith('#') and '=' in s:
                k, v = s.split('=', 1)
                conf[k.strip().lower()] = v.strip()
    dst = os.path.join(cards_dir, conf.get('sessions_file', 'SESSIONS.generated.md'))

    # Where Claude keeps this project's transcripts. Two traps, both real:
    #  1. the dir name sanitises EVERY non-alphanumeric to '-' (dots, tildes and
    #     spaces included) -- not just '/'.
    #  2. a repo reached through a symlink (e.g. ~/work/paketti -> an iCloud
    #     folder) has TWO valid slugs, and sessions are split across them.
    # So: build candidates from the literal path AND the resolved path, plus any
    # extra paths named in cards.conf (project_dirs = /a/b,/c/d), and merge.
    base = os.path.expanduser('~/.claude/projects')
    cands, seen = [], set()
    paths = [os.path.abspath(root), os.path.realpath(root)]
    paths += [os.path.expanduser(p.strip())
              for p in conf.get('project_dirs', '').split(',') if p.strip()]
    for p in paths:
        slug = re.sub(r'[^A-Za-z0-9]', '-', p)
        d = os.path.join(base, slug)
        if d not in seen and os.path.isdir(d):
            seen.add(d)
            cands.append(d)
    if not cands:
        tried = ', '.join(sorted({re.sub(r'[^A-Za-z0-9]', '-', p) for p in paths}))
        print(f'[gen-sessions] no transcripts dir for this repo (tried: {tried}); '
              'leaving file as-is')
        return 0

    # Only count cards that ACTUALLY EXIST -- a conversation often mentions
    # example filenames (widget.feature, a.feature) that aren't real.
    real_cards = {os.path.basename(p) for p in glob.glob(os.path.join(cards_dir, '*.feature'))}
    rows = []
    done = set()
    mpath = memo_path(root)
    memo = load_memo(mpath)
    for tx_dir in cands:
        for path in sorted(glob.glob(os.path.join(tx_dir, '*.jsonl'))):
            sid = os.path.basename(path)[:-6]
            if sid in done:      # same session id under two slugs — count once
                continue
            try:
                r = memo[path] = scan(path, memo.get(path))
            except Exception:
                continue
            if not r['relevant'] or r['first'] is None:
                continue
            done.add(sid)
            first, last, touched = r['first'], r['last'], r['touched']
            span = first if first == last else f'{first} → {last}'
            feats = sorted(t for t in touched
                           if t.endswith('.feature') and t in real_cards)
            tools = sorted(t for t in touched if not t.endswith('.feature'))
            rows.append((first, sid, span, feats, tools, tx_dir))
    save_memo(mpath, {p: m for p, m in memo.items() if os.path.exists(p)})
    rows.sort()

    out = []
    out.append('# Report-Card Sessions (GENERATED, DO NOT EDIT BY HAND)')
    out.append('')
    out.append("> Auto-discovered by `gen-sessions.py` from this machine's Claude")
    out.append('> transcripts. Every card-relevant conversation is plugged in here with a')
    out.append('> `claude --resume` get-back command and the artifacts it touched. This is')
    out.append('> the recoverable ".session" leg of the triad. Hand edits are overwritten.')
    out.append('>')
    out.append('> Metadata only -- no conversation content is copied into the repo. The list')
    out.append('> reflects the machine it was generated on (transcripts are local).')
    out.append('')
    out.append(f'**{len(rows)} card conversations** plugged in:')
    out.append('')
    for first, sid, span, feats, tools, txd in rows:
        out.append(f'### `{sid}`  ({span})')
        out.append(f'- Resume: `claude --resume {sid}`')
        out.append(f'- Transcript: file://{os.path.join(txd, sid)}.jsonl')
        if tools:
            out.append(f'- Tooling touched: {", ".join(tools)}')
        if feats:
            shown = ", ".join(feats[:14]) + (f' … (+{len(feats)-14})' if len(feats) > 14 else '')
            out.append(f'- Cards touched ({len(feats)}): {shown}')
        out.append('')
    text = '\n'.join(out)

    old = open(dst, encoding='utf-8').read() if os.path.exists(dst) else ''
    if text != old:
        open(dst, 'w', encoding='utf-8').write(text)
        print(f'[gen-sessions] {os.path.basename(dst)} regenerated ({len(rows)} sessions)')
    else:
        print(f'[gen-sessions] {os.path.basename(dst)} already current')
    return 0


if __name__ == '__main__':
    sys.exit(main())
