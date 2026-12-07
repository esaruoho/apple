#!/usr/bin/env python3
"""Bound a Flubuild request using the server's own tokenizer before generation."""
import json
import sys
import urllib.error
import urllib.request

BASE = "http://127.0.0.1:8000"


def prepare(body, rpc):
    models = rpc("/v1/models")["data"]
    model = next((item for item in models if item["id"] == body["model"]), None)
    if model is None:
        raise ValueError("Requested model is not served: " + body["model"])
    limit = model.get("max_model_len")
    if not limit:
        return body, ""
    body = dict(body, messages=[dict(message) for message in body["messages"]])
    budget = int(limit) - int(body["max_tokens"])
    if budget <= 0:
        raise ValueError(f"Reply allowance {body['max_tokens']} leaves no input space in the {limit}-token context.")

    def count(messages):
        return rpc("/tokenize", {"model": body["model"], "messages": messages,
                                 "add_generation_prompt": True})["count"]

    messages = body["messages"]
    if count(messages) > budget:
        raise ValueError("Complete prompt exceeds Flubuild context; refusing a partial analysis.")
    return body, ""


OLLAMA = "http://127.0.0.1:11434"


def ollama_chat(body, timeout):
    """gemma4 etc. live in Ollama: native /api/chat so num_ctx is honoured (no silent cropping)."""
    model = body["model"]
    try:  # gemma4:26b only exists after bluefield-gemma-gpu.sh; until then use the installed 8B
        with urllib.request.urlopen(OLLAMA + "/api/tags", timeout=10) as t:
            have = {m["name"] for m in json.load(t)["models"]}
        if model not in have and "gemma4:latest" in have:
            model = "gemma4:latest"
    except Exception:
        pass
    payload = {"model": model, "messages": body["messages"], "stream": False, "think": False,
               "options": {"num_ctx": 16384, "num_predict": int(body["max_tokens"]),
                           "temperature": body.get("temperature", .3)}}
    request = urllib.request.Request(OLLAMA + "/api/chat", data=json.dumps(payload).encode(),
                                     headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        r = json.load(response)
    done = r.get("done_reason")
    return {"model": r.get("model", body["model"]),
            "choices": [{"message": {"role": "assistant", "content": r["message"]["content"]},
                         "finish_reason": "length" if done == "length" else "stop"}],
            "usage": {"prompt_tokens": r.get("prompt_eval_count"),
                      "completion_tokens": r.get("eval_count")}}


def main():
    timeout = float(sys.argv[1])

    def rpc(path, payload=None):
        data = json.dumps(payload).encode() if payload is not None else None
        request = urllib.request.Request(BASE + path, data=data,
                                         headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(request, timeout=timeout) as response:
            return json.load(response)

    try:
        body = json.load(sys.stdin)
        if not body["model"].startswith("inkling"):
            print(json.dumps(ollama_chat(body, timeout)))
            return 0
        body, note = prepare(body, rpc)
        reply = rpc("/v1/chat/completions", body)
        if note:
            reply["fm_context_note"] = note
        print(json.dumps(reply))
    except urllib.error.HTTPError as error:
        detail = error.read().decode(errors="replace")[:6000]
        print(f"Flubuild HTTP {error.code}: {detail}", file=sys.stderr)
        return 1
    except Exception as error:
        print(f"Flubuild request failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
