#!/usr/bin/env python3
"""Claude Code 용 훅을 codex, agy 에서 실행하는 변환기.

사용법: agent-hook.py <codex|agy> <PreToolUse|PostToolUse> <훅 파일 이름>...

도구가 보낸 입력을 Claude Code 형식으로 바꿔 같은 폴더의 훅을 차례로 실행하고,
결과를 그 도구의 형식으로 바꿔 출력한다. 훅이 실패해도 도구 사용은 막지 않는다.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

HOOK_DIR = Path(__file__).resolve().parent
HOOK_TIMEOUT = 8
BLOCK_EXIT = 2
PATCH_FILE = re.compile(r"^\*\*\* (?:Add|Update) File: (.+)$", re.MULTILINE)
AGY_WRITE_TOOLS = {"write_file": "Write", "edit_file": "Edit"}


def from_codex(data):
    """codex 는 형식이 거의 같고, 파일 수정만 apply_patch 로 온다. 고친 파일마다 하나씩 만든다."""
    if data.get("tool_name") != "apply_patch":
        return [data]
    files = PATCH_FILE.findall((data.get("tool_input") or {}).get("command", ""))
    return [{**data, "tool_name": "Edit", "tool_input": {"file_path": path}} for path in files] or [data]


def from_agy(data):
    call = data.get("toolCall") or {}
    name, args = call.get("name", ""), call.get("args") or {}
    if name == "run_command":
        tool, tool_input = "Bash", {"command": args.get("CommandLine", "")}
    elif name in AGY_WRITE_TOOLS:
        tool, tool_input = AGY_WRITE_TOOLS[name], {"file_path": args.get("Path", "")}
    elif name == "call_mcp_tool":
        tool = f"mcp__{args.get('ServerName', '')}__{args.get('ToolName', '')}"
        tool_input = args.get("Arguments") or {}
    else:
        tool, tool_input = name, args
    return [{
        "session_id": data.get("conversationId", ""),
        "cwd": data.get("cwd", ""),
        "tool_name": tool,
        "tool_input": tool_input,
        "tool_response": data.get("result", ""),
    }]


def run_hook(name, payload):
    """(차단 이유, 바뀐 출력, 모델에 알릴 말) 을 돌려준다. 없는 값은 None."""
    result = subprocess.run([str(HOOK_DIR / name)], input=json.dumps(payload),
                            capture_output=True, text=True, timeout=HOOK_TIMEOUT)
    message = result.stderr.strip() or None
    if result.returncode == BLOCK_EXIT:
        return message or "훅이 차단했습니다.", None, None
    if result.returncode != 0 or not result.stdout.strip():
        return None, None, message if result.returncode == 0 else None
    output = json.loads(result.stdout).get("hookSpecificOutput", {})
    return None, output.get("updatedToolOutput"), output.get("additionalContext") or message


def run_hooks(names, payloads):
    """훅을 차례로 실행한다. 앞 훅이 바꾼 출력은 다음 훅의 입력이 된다."""
    replaced, notes = None, []
    for name in names:
        for payload in payloads:
            current = payload if replaced is None else {**payload, "tool_response": replaced}
            try:
                blocked, output, note = run_hook(name, current)
            except (OSError, ValueError, subprocess.SubprocessError) as error:
                print(f"{name} 실행 실패: {error}", file=sys.stderr)
                continue
            if blocked:
                return blocked, None, []
            replaced = output if output is not None else replaced
            notes = [*notes, note] if note and note not in notes else notes
    return None, replaced, notes


def as_text(value):
    return value if isinstance(value, str) else json.dumps(value, ensure_ascii=False)


def to_codex(event, blocked, replaced, notes):
    if blocked:
        print(blocked, file=sys.stderr)
        return BLOCK_EXIT
    if replaced is not None:
        # codex 에는 출력 교체 필드가 없다. block 의 reason 이 모델이 보는 출력을 대신한다.
        print(json.dumps({"decision": "block", "reason": "\n\n".join([as_text(replaced), *notes])},
                         ensure_ascii=False))
    elif notes:
        print(json.dumps({"hookSpecificOutput": {"hookEventName": event, "additionalContext": "\n".join(notes)}},
                         ensure_ascii=False))
    return 0


def to_agy(event, blocked, replaced, notes, original):
    output = {}
    if blocked:
        output = {"decision": "deny", "reason": blocked}
    elif event == "PostToolUse" and (replaced is not None or notes):
        output = {"overwriteResult": "\n\n".join([as_text(original if replaced is None else replaced), *notes])}
    print(json.dumps(output, ensure_ascii=False))
    return 0


def main(argv):
    if len(argv) < 2 or argv[0] not in ("codex", "agy"):
        print(__doc__, file=sys.stderr)
        return 1
    tool, event, *names = argv
    try:
        data = json.load(sys.stdin)
    except ValueError:
        data = None
    if not isinstance(data, dict):
        if tool == "agy":
            print("{}")
        return 0

    payloads = from_codex(data) if tool == "codex" else from_agy(data)
    blocked, replaced, notes = run_hooks(names, payloads)
    if tool == "codex":
        return to_codex(event, blocked, replaced, notes)
    return to_agy(event, blocked, replaced, notes, data.get("result", ""))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
