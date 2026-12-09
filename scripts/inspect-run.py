#!/usr/bin/env python3
"""Inspect an OpenCode session export for turns, cost, friction, and model thinking."""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path


def resolve_latest_session(target_dir: str) -> tuple[str, dict]:
    """Return (session_id, metadata) for the newest OpenCode session matching target_dir."""
    cmd = ["opencode", "session", "list", "--format", "json", "-n", "20"]
    raw = subprocess.check_output(cmd, cwd=target_dir, text=True)
    sessions = json.loads(raw)
    if not sessions:
        raise SystemExit(f"No OpenCode sessions found from {target_dir}")
    abs_dir = os.path.realpath(target_dir)
    for sess in sessions:
        if os.path.realpath(sess.get("directory", "")) == abs_dir:
            return sess["id"], sess
    return sessions[0]["id"], sessions[0]


def export_session(session_id: str, cwd: str) -> dict:
    """Run `opencode export <session_id>` and parse its JSON payload."""
    import tempfile
    with tempfile.NamedTemporaryFile(mode="w+", encoding="utf-8", suffix=".json") as tmp:
        subprocess.run(
            ["opencode", "export", session_id],
            cwd=cwd,
            stdout=tmp,
            stderr=subprocess.PIPE,
            check=True,
            text=True,
        )
        tmp.seek(0)
        raw = tmp.read()
    idx = raw.find("{")
    if idx == -1:
        raise RuntimeError(f"opencode export returned no JSON for {session_id}")
    return json.loads(raw[idx:])


def format_report(data: dict, full_thinking: bool) -> str:
    """Build a structured Markdown report of turns, friction flags, and thinking."""
    s_info = data.get("info", {})
    msgs = data.get("messages", [])

    sid = s_info.get("id", "unknown")
    title = s_info.get("title", "untitled")

    total_cost = 0.0
    in_tok = 0
    out_tok = 0
    cache_read = 0
    reason_tok = 0
    assistant_turns = 0
    models: set[str] = set()
    qa_passed_turn: int | None = None
    last_text = ""

    rows: list[dict] = []
    flags: list[str] = []

    for idx, msg in enumerate(msgs):
        info = msg.get("info", {})
        role = info.get("role", "unknown")
        if role != "assistant":
            continue
        assistant_turns += 1
        model_id = info.get("modelID") or "unknown"
        if isinstance(model_id, dict):
            model_id = model_id.get("modelID", "unknown")
        models.add(str(model_id))

        cost = float(info.get("cost") or 0.0)
        toks = info.get("tokens") or {}
        t_in = int(toks.get("input") or 0)
        t_out = int(toks.get("output") or 0)
        t_reason = int(toks.get("reasoning") or 0)
        t_cache = int((toks.get("cache") or {}).get("read") or 0)

        total_cost += cost
        in_tok += t_in
        out_tok += t_out
        reason_tok += t_reason
        cache_read += t_cache

        tools_summary: list[str] = []
        reasoning_blocks: list[str] = []
        notes: list[str] = []
        raw_docker_probe = False
        ran_qa = False

        for part in msg.get("parts", []):
            ptype = part.get("type")
            if ptype == "reasoning":
                txt = (part.get("text") or "").strip()
                if txt:
                    reasoning_blocks.append(txt)
            elif ptype == "tool":
                tname = part.get("tool", "tool")
                state = part.get("state") or {}
                inp = state.get("input") or {}
                out_str = str(state.get("output") or "")
                target = str(
                    inp.get("command")
                    or inp.get("filePath")
                    or inp.get("path")
                    or ""
                ).replace("\n", " ")
                short_target = target[:70] + ("..." if len(target) > 70 else "")
                tools_summary.append(f"`{tname}`: `{short_target}`")

                if tname == "bash":
                    if "docker run" in target and "./scripts/" not in target:
                        raw_docker_probe = True
                    if "./scripts/qa.sh" in target:
                        ran_qa = True
                        if "All tests passed!" in out_str or "0 failures" in out_str.lower():
                            if qa_passed_turn is None:
                                qa_passed_turn = idx
                            notes.append("qa.sh passed")
                        else:
                            notes.append("qa.sh ran")
            elif ptype == "text":
                txt = (part.get("text") or "").strip()
                if txt:
                    last_text = txt
                    notes.append(txt[:80].replace("\n", " "))

        turn_flagged = False
        if t_reason > 2000:
            flags.append(f"Turn [{idx:02d}]: high reasoning spike ({t_reason:,} tokens, ${cost:.4f})")
            turn_flagged = True
        if raw_docker_probe:
            flags.append(f"Turn [{idx:02d}]: raw `docker run` probe outside `./scripts/`")
            turn_flagged = True
        if qa_passed_turn is not None and idx > qa_passed_turn and not ran_qa:
            flags.append(f"Turn [{idx:02d}]: post-green work after `./scripts/qa.sh` passed at Turn [{qa_passed_turn:02d}]")
            turn_flagged = True

        rows.append(
            {
                "idx": idx,
                "cost": cost,
                "reason_tok": t_reason,
                "tools": tools_summary,
                "notes": notes,
                "reasoning_blocks": reasoning_blocks,
                "flagged": turn_flagged,
            }
        )

    hit_step_limit = (
        "maximum step limit" in last_text.lower() or assistant_turns >= 30
    )

    lines: list[str] = [
        f"# OpenCode Run & Thinking Report — `{sid}`",
        "",
        "## Overview",
        "",
        "| Field | Value |",
        "|---|---|",
        f"| **Session** | `{sid}` |",
        f"| **Title** | {title} |",
        f"| **Model(s)** | {', '.join(sorted(models)) or 'unknown'} |",
        f"| **Assistant Turns** | {assistant_turns}{' (HIT STEP LIMIT)' if hit_step_limit else ''} |",
        f"| **Total Cost** | ${total_cost:.4f} |",
        f"| **Tokens** | input `{in_tok:,}` / cache-read `{cache_read:,}` / output `{out_tok:,}` / reasoning `{reason_tok:,}` |",
        "",
        "## Efficiency & Friction Flags",
        "",
    ]

    if hit_step_limit:
        lines.append("- **Step Limit Reached:** Session reached the step limit (`>= 30` turns or explicit stop notice).")
    if flags:
        for fl in flags:
            lines.append(f"- {fl}")
    else:
        lines.append("- No friction flags detected.")

    lines.extend(
        [
            "",
            "## Turn-by-Turn Breakdown",
            "",
            "| Turn | Cost | Reasoning | Tools | Notes |",
            "|---|---|---|---|---|",
        ]
    )

    for r in rows:
        tools_cell = "<br>".join(r["tools"]) if r["tools"] else "—"
        notes_cell = "; ".join(r["notes"]).replace("|", "\\|") if r["notes"] else "—"
        lines.append(
            f"| `[{r['idx']:02d}]` | ${r['cost']:.4f} | {r['reason_tok']:,} | {tools_cell} | {notes_cell} |"
        )

    lines.extend(["", "## Model Thinking Excerpts", ""])
    shown_any = False
    for r in rows:
        if not r["reasoning_blocks"]:
            continue
        if not full_thinking and not r["flagged"]:
            continue
        shown_any = True
        lines.append(f"### Turn `[{r['idx']:02d}]` ({r['reason_tok']:,} reasoning tokens)")
        lines.append("")
        for block in r["reasoning_blocks"]:
            excerpt = block if full_thinking else (block[:1200] + ("\n...[truncated; pass --full-thinking for complete trace]" if len(block) > 1200 else ""))
            lines.append("```text")
            lines.append(excerpt)
            lines.append("```")
            lines.append("")

    if not shown_any:
        lines.append("_No high-reasoning turns flagged. Re-run with `--full-thinking` to dump all reasoning blocks._")
        lines.append("")

    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="Inspect OpenCode session turns and model thinking.")
    parser.add_argument("--session", default="", help="OpenCode session ID (defaults to newest in --dir)")
    parser.add_argument("--dir", default=os.getcwd(), help="Project/worktree directory used to resolve latest session")
    parser.add_argument("--out", default="", help="Optional Markdown file path to write report")
    parser.add_argument("--full-thinking", action="store_true", help="Include full reasoning text for every turn")
    args = parser.parse_args()

    target_dir = os.path.realpath(args.dir)
    if args.session:
        sid = args.session
    else:
        sid, _ = resolve_latest_session(target_dir)

    data = export_session(sid, target_dir)
    report = format_report(data, args.full_thinking)

    if args.out:
        out_path = Path(args.out)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(report, encoding="utf-8")
        print(f"Wrote run report: {out_path}")
    else:
        print(report)
    return 0


if __name__ == "__main__":
    sys.exit(main())
