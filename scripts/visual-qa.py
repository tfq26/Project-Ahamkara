#!/usr/bin/env python3
"""Multimodal Stage 3 Visual QA review using meta/muse-ember via OpenRouter."""

from __future__ import annotations

import argparse
import base64
import json
import sys
import urllib.request
from pathlib import Path


def load_openrouter_key() -> str:
    auth_path = Path.home() / ".local/share/opencode/auth.json"
    if auth_path.exists():
        auth = json.loads(auth_path.read_text(encoding="utf-8"))
        k = (auth.get("openrouter") or {}).get("key") or (auth.get("openrouter") or {}).get("apiKey") or ""
        if k:
            return k
    return ""


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("image", help="Path to PNG screenshot")
    ap.add_argument("--context", default="Combat Gym first-person view", help="Expected visual state")
    ap.add_argument("--model", default="meta/muse-ember", help="OpenRouter multimodal model ID")
    args = ap.parse_args()

    key = load_openrouter_key()
    if not key:
        print("WARN: No OpenRouter key found; skipping multimodal review (deterministic pixel check still ran).")
        return 0

    b64 = base64.b64encode(Path(args.image).read_bytes()).decode("ascii")
    prompt = (
        f"You are Stage 3 Visual QA for a Godot 4 greybox FPS ({args.context}). "
        "Note that greybox placeholder geometry (plain grey/colored blocks/capsules) is EXPECTED and NOT a bug. "
        "Check ONLY for real rendering/UI defects: pitch-black or blank screen, broken/missing sky or lighting, "
        "HUD text overlapping/unreadable/off-screen, or severe camera/viewmodel clipping that blocks the entire view. "
        'Respond ONLY with compact JSON: {"pass": true/false, "summary": "1 sentence", "issues": ["..."]}.'
    )
    payload = {
        "model": args.model,
        "max_tokens": 300,
        "messages": [
            {
                "role": "user",
                "content": [
                    {"type": "text", "text": prompt},
                    {"type": "image_url", "image_url": {"url": f"data:image/png;base64,{b64}"}},
                ],
            }
        ],
    }
    req = urllib.request.Request(
        "https://openrouter.ai/api/v1/chat/completions",
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "Authorization": f"Bearer {key}",
            "Content-Type": "application/json",
            "User-Agent": "Ahamkara-VisualQA/1.0",
        },
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        raw = json.loads(resp.read().decode("utf-8"))
    content = (raw["choices"][0]["message"].get("content") or "").strip()
    print("STAGE3_VISUAL_QA:", content)

    start, end = content.find("{"), content.rfind("}")
    if start != -1 and end != -1:
        verdict = json.loads(content[start : end + 1])
        if not verdict.get("pass", True):
            print("ERROR: Visual QA flagged a visual defect:", verdict.get("issues"))
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
