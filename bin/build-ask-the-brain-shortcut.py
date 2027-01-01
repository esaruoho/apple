#!/usr/bin/env python3
"""Build shortcuts/homepod/Ask the Brain.shortcut: ask Gemini a question by voice, hear the answer.

"Hey Siri, Ask the Brain" on a HomePod -> the iPhone runs this (Personal Requests) ->
  Ask for Input -> POST to the Gemini Interactions API -> last step's text -> Show Result (Siri reads it out).
The API key is NEVER in the file: Shortcuts asks for it when the shortcut is added (import question).
Uses /v1beta/interactions because its request is flat; generateContent needs nested lists.

  build-ask-the-brain-shortcut.py           build and sign
  build-ask-the-brain-shortcut.py --pcc     build "Brainbox" instead: same idea, answered by Apple's Private Cloud Compute,
                                            no API key (iPhone with Apple Intelligence; signed on the Mini, macOS 27)
  build-ask-the-brain-shortcut.py --check   send the same request from this Mac ($GEMINI_API_KEY), no build
Card: features/ask-the-brain.feature
"""
import json, os, plistlib, subprocess, sys, tempfile, urllib.request, uuid
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "shortcuts/homepod/Ask the Brain.shortcut"
URL = "https://generativelanguage.googleapis.com/v1beta/interactions"
MODEL = "gemini-3.5-flash-lite"
STYLE = ("You answer out loud through a smart speaker. At most two short sentences, plain words, no formatting. "
         "If the answer needs live information you do not have, say so.")

def check():
    body = {"model": MODEL, "system_instruction": STYLE, "store": False, "input": "What is the population of the Earth?"}
    req = urllib.request.Request(URL, json.dumps(body).encode(),
                                 {"Content-Type": "application/json", "x-goog-api-key": os.environ["GEMINI_API_KEY"]})
    with urllib.request.urlopen(req, timeout=25) as r:
        print(json.load(r)["steps"][-1]["content"][-1]["text"])

def action(kind, **params):
    return {"WFWorkflowActionIdentifier": "is.workflow.actions." + kind,
            "WFWorkflowActionParameters": {"UUID": str(uuid.uuid4()).upper(), **params}}

def ref(of, name):
    return {"OutputUUID": of["WFWorkflowActionParameters"]["UUID"], "Type": "ActionOutput", "OutputName": name}

def whole(of, name):
    return {"Value": ref(of, name), "WFSerializationType": "WFTextTokenAttachment"}

def text(of, name):
    return {"Value": {"string": "\ufffc", "attachmentsByRange": {"{0, 1}": ref(of, name)}},
            "WFSerializationType": "WFTextTokenString"}

def plain(s):
    return {"Value": {"string": s}, "WFSerializationType": "WFTextTokenString"}

def fields(*items):
    return {"Value": {"WFDictionaryFieldValueItems": [
        {"WFItemType": kind, "WFKey": plain(key), "WFValue": value} for key, kind, value in items]},
        "WFSerializationType": "WFDictionaryFieldValue"}

def build():
    key = action("gettext", WFTextActionText="")
    ask = action("ask", WFAskActionPrompt="What's the question?", WFInputType="Text")
    post = action("downloadurl", WFURL=URL, WFHTTPMethod="POST", ShowHeaders=True, WFHTTPBodyType="JSON",
                  WFHTTPHeaders=fields(("x-goog-api-key", 0, text(key, "Text"))),
                  WFJSONValues=fields(
                      ("model", 0, plain(MODEL)),
                      ("system_instruction", 0, plain(STYLE)),
                      ("store", 4, {"Value": False, "WFSerializationType": "WFNumberSubstitutableState"}),
                      ("input", 0, text(ask, "Provided Input"))))
    # The number of steps varies (a "thought" step may come first), so take the last one.
    steps = action("getvalueforkey", WFDictionaryKey="steps", WFInput=whole(post, "Contents of URL"))
    step = action("getitemfromlist", WFItemSpecifier="Last Item", WFInput=whole(steps, "Dictionary Value"))
    parts = action("getvalueforkey", WFDictionaryKey="content", WFInput=whole(step, "Item from List"))
    part = action("getitemfromlist", WFItemSpecifier="Last Item", WFInput=whole(parts, "Dictionary Value"))
    answer = action("getvalueforkey", WFDictionaryKey="text", WFInput=whole(part, "Item from List"))
    show = action("showresult", Text=text(answer, "Dictionary Value"))
    plist = {
        "WFWorkflowActions": [key, ask, post, steps, step, parts, part, answer, show],
        "WFWorkflowClientVersion": "2612.0.4",
        "WFWorkflowHasOutputFallback": False,
        "WFWorkflowHasShortcutInputVariables": False,
        "WFWorkflowIcon": {"WFWorkflowIconGlyphNumber": 59458, "WFWorkflowIconStartColor": 4292093695},
        "WFWorkflowImportQuestions": [{"ActionIndex": 0, "Category": "Parameter", "ParameterKey": "WFTextActionText",
                                       "DefaultValue": "", "Text": "Paste your Gemini API key"}],
        "WFWorkflowInputContentItemClasses": ["WFStringContentItem"],
        "WFWorkflowMinimumClientVersion": 900,
        "WFWorkflowMinimumClientVersionString": "900",
        "WFWorkflowOutputContentItemClasses": [],
        "WFWorkflowTypes": [],
    }
    raw = plistlib.dumps(plist, fmt=plistlib.FMT_BINARY)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        unsigned = Path(d) / "unsigned.shortcut"
        unsigned.write_bytes(raw)
        r = subprocess.run(["/usr/bin/shortcuts", "sign", "--mode", "anyone", "--input", str(unsigned), "--output", str(OUT)],
                           capture_output=True, text=True, timeout=90)
    if r.returncode or not OUT.exists() or not OUT.read_bytes().startswith(b"AEA1"):
        sys.exit(f"sign failed ({r.returncode}): {r.stderr[-500:]}")
    print(f"Built: {OUT} ({OUT.stat().st_size} bytes)")

def build_pcc():
    ask = action("ask", WFAskActionPrompt="What's the question?", WFInputType="Text")
    prompt = STYLE + "\n\nThe question: "
    # "Apple Intelligence" is the stored name of the PCC model (see build-saytv-iphone-shortcut.py).
    think = action("askllm", WFLLMModel="Apple Intelligence", WFGenerativeResultType="Automatic", FollowUp=False,
                   WFLLMPrompt={"Value": {"string": prompt + "\ufffc",
                                          "attachmentsByRange": {"{%d, 1}" % len(prompt): ref(ask, "Provided Input")}},
                                "WFSerializationType": "WFTextTokenString"})
    show = action("showresult", Text=text(think, "Response"))
    plist = {
        "WFWorkflowActions": [ask, think, show],
        "WFWorkflowClientVersion": "2612.0.4",
        "WFWorkflowHasOutputFallback": False,
        "WFWorkflowHasShortcutInputVariables": False,
        "WFWorkflowIcon": {"WFWorkflowIconGlyphNumber": 59458, "WFWorkflowIconStartColor": 2071128063},
        "WFWorkflowImportQuestions": [],
        "WFWorkflowInputContentItemClasses": ["WFStringContentItem"],
        "WFWorkflowMinimumClientVersion": 900,
        "WFWorkflowMinimumClientVersionString": "900",
        "WFWorkflowOutputContentItemClasses": [],
        "WFWorkflowTypes": [],
    }
    # Only macOS 26 and later will sign the Use Model action, so the Mini signs it.
    sign = """set -e; d=$(mktemp -d); trap 'rm -rf "$d"' EXIT; cat > "$d/in.shortcut"
/usr/bin/shortcuts sign --mode anyone --input "$d/in.shortcut" --output "$d/out.shortcut" >&2
cat "$d/out.shortcut" """
    r = subprocess.run(["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=5", "cloudcity", sign],
                       input=plistlib.dumps(plist, fmt=plistlib.FMT_BINARY), capture_output=True, timeout=90)
    if r.returncode or not r.stdout.startswith(b"AEA1"):
        sys.exit(f"sign failed ({r.returncode}): {r.stderr.decode(errors='replace')[-500:]}")
    out = OUT.with_name("Brainbox.shortcut")
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(r.stdout)
    print(f"Built: {out} ({len(r.stdout)} bytes)")

if "--check" in sys.argv[1:]:
    check()
elif "--pcc" in sys.argv[1:]:
    build_pcc()
else:
    build()
