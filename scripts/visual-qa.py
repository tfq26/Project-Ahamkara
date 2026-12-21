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
    ap.add_argument("target", help="Path to PNG screenshot or directory of PNGs")
    ap.add_argument("--context", default="Combat Gym first-person view", help="Expected visual state")
    ap.add_argument("--model", default="meta/muse-ember", help="OpenRouter multimodal model ID")
    args = ap.parse_args()

    key = load_openrouter_key()
    if not key:
        print("WARN: No OpenRouter key found; skipping multimodal review (deterministic pixel check still ran).")
        return 0

    target = Path(args.target)
    pngs = sorted(target.glob("*.png")) if target.is_dir() else [target]
    if not pngs:
        raise SystemExit(f"No PNGs found at {target}")

    views_path = Path(__file__).resolve().parents[1] / "godot/tools/qa_views.json"
    views = json.loads(views_path.read_text(encoding="utf-8"))
    expected = "; ".join(f"{p.name}: {views.get(p.name, args.context)}" for p in pngs)
    prompt = (
        f"You are Stage 3 Visual QA for a Godot 4 greybox FPS ({args.context}). "
        f"Expected views in image order: {expected}. "
        "Greybox placeholder geometry (plain colored blocks/capsules/simple gun shapes) is EXPECTED and NOT a bug. "
        "Check ONLY for real rendering/UI defects across the frames: pitch-black/blank screen, broken lighting, "
        "missing expected impacts, HUD text overlapping/unreadable/off-screen, or severe weapon viewmodel clipping that blocks the center crosshair. "
        'Respond ONLY with compact JSON: {"pass": true/false, "summary": "1 sentence", "issues": ["..."]}.'
    )
    content: list[dict] = [{"type": "text", "text": prompt}]
    for p in pngs:
        b64 = base64.b64encode(p.read_bytes()).decode("ascii")
        content.append({"type": "image_url", "image_url": {"url": f"data:image/png;base64,{b64}"}})

    payload = {
        "model": args.model,
        "max_tokens": 4096,
        "messages": [{"role": "user", "content": content}],
    }
    reply = ""
    for attempt in range(2):
        req = urllib.request.Request(
            "https://openrouter.ai/api/v1/chat/completions",
            data=json.dumps(payload).encode("utf-8"),
            headers={
                "Authorization": f"Bearer {key}",
                "Content-Type": "application/json",
                "User-Agent": "Ahamkara-VisualQA/1.0",
            },
        )
        with urllib.request.urlopen(req, timeout=45) as resp:
            raw = json.loads(resp.read().decode("utf-8"))
        reply = (raw["choices"][0]["message"].get("content") or "").strip()
        if "{" in reply and "}" in reply:
            break
        print(f"WARN: Visual QA attempt {attempt + 1} returned non-JSON: {reply!r}")
    print("STAGE3_VISUAL_QA:", reply)

    start, end = reply.find("{"), reply.rfind("}")
    if start == -1 or end == -1:
        print("ERROR: Visual QA returned no JSON verdict.")
        return 1
    verdict = json.loads(reply[start : end + 1])
    if "pass" not in verdict or not isinstance(verdict["pass"], bool):
        print("ERROR: Visual QA JSON missing boolean 'pass' field:", verdict)
        return 1
    if not verdict["pass"]:
        print("ERROR: Visual QA flagged a visual defect:", verdict.get("issues"))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
