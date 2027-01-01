#!/usr/bin/env python3
# FEATURE-CARD >> ../features/saytv.feature
"""SayTV zoom, with Gemini reading the marked part of a board in its context.

  zoom_gemini.py "<words read from the marked part>" [crop.png]

1. Gemini (gemini-2.5-flash) looks at the marked part and its words, says in a sentence or two what
   it claims, and writes three search questions.
2. The Xanadu archive answers each question (xanadu_mcp.call('ask')), on this Mac.
3. Gemini picks the passages that bear on the claim, best first, with one line each on why.
The quotations themselves always come from Xanadu, word for word; Gemini only chooses and explains.
Prints JSON: {"about": str, "questions": [str], "quotes": [{"id","who","title","words","why"}]}.
What leaves the Mac: the marked picture, its words, and the candidate passages, to Google.
"""
import base64, importlib.util, json, os, sys, urllib.request
from pathlib import Path

HOME = Path.home()
MODEL = os.environ.get("SAYTV_GEMINI_MODEL", "gemini-2.5-flash")


def key():
    spec = importlib.util.spec_from_file_location("room", HOME / "work/convey/convey/actions/generate-8bit-room.py")
    room = importlib.util.module_from_spec(spec); spec.loader.exec_module(room)
    return room.get_gemini_api_key()          # the one place the key is looked up (convey 8bit)


def gemini(api_key, parts):
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent?key={api_key}"
    body = {"contents": [{"parts": parts}], "generationConfig": {"responseMimeType": "application/json", "temperature": 0.2}}
    req = urllib.request.Request(url, data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(json.load(r)["candidates"][0]["content"]["parts"][0]["text"])


def main():
    text = sys.argv[1] if len(sys.argv) > 1 else ""
    crop = sys.argv[2] if len(sys.argv) > 2 else ""
    k = key()
    if not k:
        print(json.dumps({"error": "No Gemini key was found (the same one convey 8bit uses)."})); return
    parts = [{"text": "This is a part of a research whiteboard that someone marked because they want more about it. "
              "The words read from it: " + json.dumps(text) + "\n"
              "Return JSON with two keys. \"about\": one or two plain sentences saying what this part claims or shows. "
              "\"questions\": exactly three short search questions in English, each from a different angle, for an archive of "
              "verified quotations by physicists, engineers and inventors (Tesla, Maxwell, Faraday, Steinmetz, Feynman, "
              "Schauberger, Keely, Russell and many more). Name the physics, not the whiteboard. State the claim in its own terms, as the researcher means it. "
              "Do not judge it and do not label it (no 'fringe', 'pseudoscience', 'anti-establishment', 'controversial')."}]
    if crop and Path(crop).is_file():
        parts.append({"inline_data": {"mime_type": "image/png", "data": base64.b64encode(Path(crop).read_bytes()).decode()}})
    first = gemini(k, parts)
    if isinstance(first, list): first = first[0] if first and isinstance(first[0], dict) else {}
    about, questions = str(first.get("about", "")), [str(q) for q in first.get("questions", [])][:3]

    sys.path.insert(0, str(HOME / "work/xanadu/mentors"))
    import xanadu_mcp
    found = {}
    for q in questions + ([text] if text else []):
        try:
            for row in xanadu_mcp.call("ask", {"question": q, "k": 6}):
                found.setdefault(row["id"], row)
        except Exception:
            pass
    if not found:
        print(json.dumps({"about": about, "questions": questions, "quotes": []})); return

    listing = "\n".join(f'{i} | {r.get("who", "")} | {r.get("words", "")[:600]}' for i, r in found.items())
    second = gemini(k, [{"text": "A reader marked this part of a research whiteboard: " + json.dumps(about + " Words: " + text) + "\n"
                         "Below are candidate quotations, one per line as: id | who | words.\n" + listing + "\n"
                         "Choose the ones that truly bear on what the marked part claims (for it, against it, or the same "
                         "phenomenon from another side), at most eight, best first. Leave out the ones that only share a word. "
                         "In each why, say what the quotation adds, in plain words, without judging the claim or labelling it. "
                         "Return JSON: {\"picks\": [{\"id\": the id exactly as given, \"why\": one short plain sentence on how it bears on the claim}]}"}])
    quotes = []
    picks = second if isinstance(second, list) else second.get("picks", [])      # it sometimes returns the list bare
    for pick in picks:
        if not isinstance(pick, dict): continue
        row = found.get(str(pick.get("id", "")))
        if row and row["id"] not in [q["id"] for q in quotes]:
            quotes.append({"id": row["id"], "who": row.get("who", ""), "title": row.get("title", ""), "words": row.get("words", ""), "why": str(pick.get("why", ""))})
    print(json.dumps({"about": about, "questions": questions, "quotes": quotes}, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        print(json.dumps({"error": f"{type(e).__name__}: {e}"}))
