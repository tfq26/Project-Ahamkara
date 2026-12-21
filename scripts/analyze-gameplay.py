#!/usr/bin/env python3
import argparse, base64, json, os, subprocess, sys, tempfile, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

def get_or_key() -> str:
    env_p = ROOT / ".env"
    if env_p.exists():
        for ln in env_p.read_text().splitlines():
            if ln.startswith("OPENROUTER_API_KEY="):
                return ln.split("=", 1)[1].strip().strip('"').strip("'")
    auth = Path.home() / ".local/share/opencode/auth.json"
    if auth.exists():
        d = json.loads(auth.read_text()).get("openrouter", {})
        return d.get("key") or d.get("apiKey") or ""
    return os.environ.get("OPENROUTER_API_KEY", "").strip()

def vision_review(key: str, prompt: str, snaps: list[Path], models: list[str]) -> dict:
    content = [{"type": "text", "text": prompt + '\nRespond ONLY with JSON: {"pass": true/false, "summary": "...", "issues": ["..."]}'}]
    for sp in snaps:
        b64 = base64.b64encode(sp.read_bytes()).decode("ascii")
        content.append({"type": "text", "text": f"Frame: {sp.name}"})
        content.append({"type": "image_url", "image_url": {"url": f"data:image/png;base64,{b64}"}})
    last_err = ""
    for mid in models:
        payload = json.dumps({
            "model": mid,
            "messages": [{"role": "user", "content": content}],
            "max_tokens": 1000,
            "reasoning": {"enabled": False},
        }).encode()
        req = urllib.request.Request(
            "https://openrouter.ai/api/v1/chat/completions",
            data=payload,
            headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                msg = json.loads(r.read())["choices"][0]["message"]
            raw = msg.get("content") or msg.get("reasoning") or ""
            if isinstance(raw, list):
                raw = "".join(str(x.get("text", "")) for x in raw if isinstance(x, dict))
            import re as _re
            m = _re.search(r"\{.*\}", str(raw), _re.S)
            if not m:
                raise ValueError(f"no JSON in response: {str(raw)[:120]}")
            return {"model": mid, **json.loads(m.group(0))}
        except Exception as e:
            last_err = f"{mid}: {e}"
    return {"pass": False, "summary": f"Vision review failed: {last_err}", "issues": [last_err]}

def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("scenario", help="Path to scenario JSON relative to repo root")
    ap.add_argument("--no-vision", action="store_true")
    ap.add_argument("--out", default="")
    args = ap.parse_args()

    scen_path = (ROOT / args.scenario).resolve()
    spec = json.loads(scen_path.read_text())
    out_dir = Path(args.out).resolve() if args.out else Path(tempfile.mkdtemp(prefix="ahamkara-qa-"))
    out_dir.mkdir(parents=True, exist_ok=True)
    rel_scen = scen_path.relative_to(ROOT)

    inner = (
        "set -euo pipefail\n"
        "cp -r /workspace/godot /tmp/godot-qa\n"
        "mkdir -p /tmp/godot-qa/addons\n"
        "if [ ! -f /tmp/godot-qa/addons/gut/gut_cmdln.gd ] && [ -d /opt/gut/addons/gut ]; then cp -r /opt/gut/addons/gut /tmp/godot-qa/addons/gut; fi\n"
        "godot --headless --path /tmp/godot-qa --import --quit >/dev/null 2>&1\n"
        f"timeout 50s stdbuf -oL xvfb-run -a -s '-screen 0 1280x720x24' godot --audio-driver Dummy --rendering-driver opengl3 --path /tmp/godot-qa -s res://tools/playtest_driver.gd -- --scenario /workspace/{rel_scen} --out /qa_out\n"
    )
    cmd = [
        "docker", "run", "--rm", "--init",
        "--user", f"{os.getuid()}:{os.getgid()}",
        "-e", "HOME=/tmp",
        "-e", "LIBGL_ALWAYS_SOFTWARE=1",
        "-v", f"{ROOT}:/workspace:ro",
        "-v", f"{out_dir}:/qa_out",
        "ahamkara-ci:4.4.1",
        "bash", "-c", inner,
    ]
    print(f"=== Running scenario: {rel_scen} ===", flush=True)
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
    steps, det_ok = [], True
    assert proc.stdout is not None
    for line in proc.stdout:
        s = line.strip()
        if s.startswith("{") and s.endswith("}"):
            try:
                ev = json.loads(s)
                if "step" in ev:
                    steps.append(ev)
                    mark = "PASS" if ev.get("ok") else "FAIL"
                    print(f"  [{mark}] {ev['step']} {ev.get('errors') or ''}", flush=True)
                    if not ev.get("ok"):
                        det_ok = False
                    continue
            except Exception:
                pass
        if "SCRIPT ERROR" in s or "Failed to load script" in s:
            print(f"  [GODOT] {s}", flush=True)
            det_ok = False
    rc = proc.wait()
    if rc != 0 or not det_ok or not steps:
        print(f"=== DETERMINISTIC QA FAILED (rc={rc}, steps={len(steps)}) ===")
        return 1

    snaps = sorted(out_dir.glob("*.png"))
    print(f"=== Captured {len(snaps)} keyframes in {out_dir} ===", flush=True)
    if args.no_vision or not snaps:
        return 0

    key = get_or_key()
    if not key:
        print("WARN: No OPENROUTER_API_KEY found; skipping vision review.")
        return 0

    verdict = vision_review(
        key,
        spec.get("vision_prompt", "Check for rendering or framing bugs."),
        snaps,
        ["nvidia/nemotron-3.5-super-vl", "anthropic/claude-haiku-5.5"],
    )
    print(f"=== VISION REVIEW ({verdict.get('model','?')}) ===", flush=True)
    print(json.dumps(verdict, indent=2), flush=True)
    return 0 if verdict.get("pass") else 1

if __name__ == "__main__":
    raise SystemExit(main())
