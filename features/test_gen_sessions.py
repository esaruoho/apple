"""Checks for gen-sessions.py. Card: session-cards-fast.feature. Run: python3 -m pytest -q features/test_gen_sessions.py"""
import importlib.util, json, os, random

_sp = importlib.util.spec_from_file_location('gen_sessions', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen-sessions.py'))
G = importlib.util.module_from_spec(_sp); _sp.loader.exec_module(G)


def line(day, text):
    return json.dumps({'timestamp': f'2027-01-{day:02d}T10:00:00Z', 'text': text}) + '\n'


def facts(s):
    return {k: s[k] for k in ('first', 'last', 'relevant', 'touched', 'size')}


def test_names_match_the_regex():
    rnd = random.Random(1)
    parts = ['.feature', 'a', '/', '.', ' ', '"', 'b-c_', 'é', '.featur']
    for _ in range(20000):
        s = ''.join(rnd.choice(parts) for _ in range(rnd.randint(0, 14)))
        assert G.feature_names(s) == G.FEATURE_RE.findall(s), s


def test_resume_equals_reading_everything(tmp_path):
    p = tmp_path / 'a.jsonl'
    p.write_text(line(3, 'features/one.feature'))
    s = G.scan(str(p))
    with p.open('a') as f: f.write(line(5, 'x/two.feature and STATUS.md') + line(1, 'zzz'))
    assert facts(G.scan(str(p), s)) == facts(G.scan(str(p)))
    assert G.scan(str(p), s)['touched'] == ['STATUS.md', 'one.feature', 'two.feature']


def test_half_written_line_is_read_next_time(tmp_path):
    p = tmp_path / 'a.jsonl'; whole = line(4, 'late.feature')
    p.write_text(line(3, 'convey') + whole[:20])
    s = G.scan(str(p)); assert s['last'] == '2027-01-03'
    with p.open('a') as f: f.write(whole[20:])
    s = G.scan(str(p), s); assert (s['last'], s['touched']) == ('2027-01-04', ['late.feature'])


def test_rewritten_or_shortened_file_starts_over(tmp_path):
    p = tmp_path / 'a.jsonl'
    p.write_text(line(3, 'old.feature') * 3); s = G.scan(str(p))
    for text in (line(6, 'new.feature'), line(6, 'new.feature') * 9):
        p.write_text(text); assert G.scan(str(p), s)['touched'] == ['new.feature']


def test_damaged_memo_is_ignored(tmp_path):
    p = tmp_path / 'm.json'; p.write_text('{oops'); assert G.load_memo(str(p)) == {}
