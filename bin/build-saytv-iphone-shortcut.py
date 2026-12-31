#!/usr/bin/env python3
"""Build shortcuts/iphone/SayTV.shortcut: say a picture in Finnish on the iPhone, see it drawn.

TestFlight needs the paid Apple Developer Program and this Mac's team is a free Personal Team
(wiki/concepts/ios-free-provisioning-limits.md), so the iPhone gets SayTV as a Shortcut. Everything
runs on the phone; no Mac or Mini takes part:
  Dictate Text (fi-FI) -> Use Model (Private Cloud Compute) -> Create Image (Image Playground) -> Quick Look
"Apple Intelligence" is the stored name of the PCC model (Shortcuts' own action catalogue on macOS 27).
Card: features/saytv.feature
"""
import plistlib, subprocess, sys, uuid
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "shortcuts/iphone"
PROMPT = ('You help a drawing app. A person, often a small child, asked in Finnish or English for a picture. The text comes '
          'from speech recognition and can be misheard; repair obvious mistakes. Answer with ONLY a short English description '
          'of the picture, on one line: keep every animal, thing, colour, count and action, add nothing, and leave out words '
          'like "draw". No quotes, no explanation.\n\nThe request: ')

def action(kind, **params):
    return {"WFWorkflowActionIdentifier": kind, "WFWorkflowActionParameters": {"UUID": str(uuid.uuid4()).upper(), **params}}

def output(of, name):
    return {"OutputUUID": of["WFWorkflowActionParameters"]["UUID"], "Type": "ActionOutput", "OutputName": name}

def text(before, attachment):
    return {"Value": {"string": before + "\ufffc", "attachmentsByRange": {"{%d, 1}" % len(before): attachment}},
            "WFSerializationType": "WFTextTokenString"}

hear = action("is.workflow.actions.dictatetext", WFSpeechLanguage="fi-FI", WFDictateTextStopListening="After Pause")
think = action("is.workflow.actions.askllm", WFLLMModel="Apple Intelligence", WFGenerativeResultType="Automatic",
               FollowUp=False, WFLLMPrompt=text(PROMPT, output(hear, "Dictated Text")))
# Stored exactly as iOS 27 stores it (read from a Create Image shortcut made on the phone, synced over iCloud).
draw = action("com.apple.GenerativePlaygroundApp.GenerateImageIntent", prompt=text("", output(think, "Response")),
              AppIntentDescriptor={"AppIntentIdentifier": "GenerateImageIntent", "BundleIdentifier": "com.apple.GenerativePlaygroundApp",
                                   "Name": "Playground", "TeamIdentifier": "0000000000"})
show = action("is.workflow.actions.previewdocument",
              WFInput={"Value": output(draw, "Image"), "WFSerializationType": "WFTextTokenAttachment"})

plist = {
    "WFWorkflowActions": [hear, think, draw, show],
    "WFWorkflowClientVersion": "2612.0.4",
    "WFWorkflowHasOutputFallback": False,
    "WFWorkflowHasShortcutInputVariables": False,
    "WFWorkflowIcon": {"WFWorkflowIconGlyphNumber": 59511, "WFWorkflowIconStartColor": 4282601983},
    "WFWorkflowImportQuestions": [],
    "WFWorkflowInputContentItemClasses": ["WFStringContentItem"],
    "WFWorkflowMinimumClientVersion": 900,
    "WFWorkflowMinimumClientVersionString": "900",
    "WFWorkflowOutputContentItemClasses": [],
    "WFWorkflowTypes": [],
}

# Only macOS 26 and later will sign the Use Model action, so the signing happens on the Mini (macOS 27).
SIGN = """set -e; d=$(mktemp -d); trap 'rm -rf "$d"' EXIT; cat > "$d/SayTV.unsigned.shortcut"
/usr/bin/shortcuts sign --mode anyone --input "$d/SayTV.unsigned.shortcut" --output "$d/SayTV.shortcut" >&2
cat "$d/SayTV.shortcut" """
r = subprocess.run(["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=5", "cloudcity", SIGN],
                   input=plistlib.dumps(plist, fmt=plistlib.FMT_BINARY), capture_output=True, timeout=60)
if r.returncode or not r.stdout.startswith(b"AEA1"):
    sys.exit(f"sign failed ({r.returncode}): {r.stderr.decode(errors='replace')[-600:]}")
OUT.mkdir(parents=True, exist_ok=True)
signed = OUT / "SayTV.shortcut"
signed.write_bytes(r.stdout)
print(f"Built: {signed} ({len(r.stdout)} bytes)")
