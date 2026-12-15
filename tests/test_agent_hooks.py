"""훅 테스트. 실행: python3 -m unittest discover tests

가짜 키는 실행할 때 조립한다. 파일에 그대로 적으면 커밋 전 키 검사에 걸린다.
"""
import base64
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

HOOKS = Path(__file__).resolve().parent.parent / "hooks"
GITHUB_KEY = "ghp_" + "aB3dE6gH9j" * 4
PRIVATE_KEY = "-----BEGIN RSA " + "PRIVATE KEY-----\n" + ("MIIEpAIBAAKCAQEA" * 4 + "\n") * 3


def run(command, payload, session=""):
    with tempfile.TemporaryDirectory() as home:
        (Path(home) / ".claude").mkdir()
        env = {**os.environ, "HOME": home, "OPENCLAW_SESSION_ID": session}
        result = subprocess.run(
            [str(part) for part in command], input=json.dumps(payload),
            capture_output=True, text=True, env=env, timeout=30,
        )
        log = Path(home) / ".claude" / "mcp-usage.log"
        return result, log.read_text() if log.exists() else ""


def claude_filter(response, session=""):
    result, _ = run([HOOKS / "output-secret-filter.sh"],
                    {"tool_name": "Bash", "tool_response": response}, session)
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)["hookSpecificOutput"] if result.stdout.strip() else None


def agent(tool, event, hooks, payload, session=""):
    return run(["python3", HOOKS / "agent-hook.py", tool, event, *hooks], payload, session)


def agy_call(name, args, **extra):
    return {"conversationId": "c1", "toolCall": {"name": name, "args": args}, **extra}


class SecretFilterTest(unittest.TestCase):
    def test_masks_and_keeps_output_shape(self):
        response = {"stdout": f"key {GITHUB_KEY} end", "stderr": "", "interrupted": False, "isImage": False}
        output = claude_filter(response)["updatedToolOutput"]
        self.assertEqual(set(output), set(response))
        self.assertIs(output["interrupted"], False)
        self.assertNotIn(GITHUB_KEY, output["stdout"])
        self.assertIn("***MASKED***", output["stdout"])
        self.assertTrue(output["stdout"].endswith(" end"))

    def test_clean_output_is_untouched(self):
        self.assertIsNone(claude_filter({"stdout": "hello"}))

    def test_masks_private_key_body(self):
        output = claude_filter({"stdout": PRIVATE_KEY})["updatedToolOutput"]["stdout"]
        self.assertNotIn("MIIEpAIBAAKCAQEA", output)

    def test_masks_base64_encoded_key(self):
        encoded = base64.b64encode(f"x {GITHUB_KEY}".encode()).decode()
        self.assertNotIn(encoded, json.dumps(claude_filter({"stdout": encoded})["updatedToolOutput"]))

    def test_large_output(self):
        response = {"stdout": "lorem ipsum\n" * 200_000 + GITHUB_KEY}
        self.assertNotIn(GITHUB_KEY, claude_filter(response)["updatedToolOutput"]["stdout"])

    def test_loose_patterns_only_in_remote_session(self):
        response = {"stdout": "login(password=request.form['password'])"}
        self.assertIsNone(claude_filter(response))
        self.assertIsNotNone(claude_filter(response, session="remote"))


class CodexTest(unittest.TestCase):
    def test_masked_output_replaces_result(self):
        result, _ = agent("codex", "PostToolUse", ["output-secret-filter.sh"],
                          {"tool_name": "Bash", "tool_input": {}, "tool_response": f"k {GITHUB_KEY}\n"})
        output = json.loads(result.stdout)
        self.assertEqual(output["decision"], "block")
        self.assertIn("***MASKED***", output["reason"])
        self.assertNotIn(GITHUB_KEY, result.stdout)

    def test_patch_triggers_quality_reminder(self):
        patch = "*** Begin Patch\n*** Update File: README.md\n+x\n*** Add File: a.py\n+x = 1\n*** End Patch"
        payload = {"tool_name": "apply_patch", "tool_input": {"command": patch}, "tool_response": "ok"}
        result, _ = agent("codex", "PostToolUse", ["code-quality-reminder.sh"], payload)
        self.assertIn("code-quality", json.loads(result.stdout)["hookSpecificOutput"]["additionalContext"])

    def test_guard_blocks_only_in_remote_session(self):
        payload = {"tool_name": "Bash", "tool_input": {"command": "printenv | cat"}}
        result, _ = agent("codex", "PreToolUse", ["remote-command-guard.sh"], payload, session="remote")
        self.assertEqual(result.returncode, 2)
        self.assertIn("BLOCKED", result.stderr)
        result, _ = agent("codex", "PreToolUse", ["remote-command-guard.sh"], payload)
        self.assertEqual((result.returncode, result.stdout), (0, ""))


class AgyTest(unittest.TestCase):
    def test_masked_output_replaces_result(self):
        result, _ = agent("agy", "PostToolUse", ["output-secret-filter.sh"],
                          agy_call("run_command", {"CommandLine": "x"}, result=f"k {GITHUB_KEY}"))
        self.assertIn("***MASKED***", json.loads(result.stdout)["overwriteResult"])
        self.assertNotIn(GITHUB_KEY, result.stdout)

    def test_reminder_is_appended_to_result(self):
        result, _ = agent("agy", "PostToolUse", ["output-secret-filter.sh", "code-quality-reminder.sh"],
                          agy_call("write_file", {"Path": "/x/a.py"}, result="Created file."))
        output = json.loads(result.stdout)["overwriteResult"]
        self.assertTrue(output.startswith("Created file."))
        self.assertIn("code-quality", output)

    def test_reading_a_file_has_no_reminder(self):
        result, _ = agent("agy", "PostToolUse", ["code-quality-reminder.sh"],
                          agy_call("read_file", {"Path": "/x/a.py"}, result="x = 1"))
        self.assertEqual(json.loads(result.stdout), {})

    def test_mcp_call_is_logged(self):
        result, log = agent("agy", "PreToolUse", ["mcp-usage-tracker.sh"],
                            agy_call("call_mcp_tool", {"ServerName": "toy", "ToolName": "ping", "Arguments": {}}))
        self.assertEqual(json.loads(result.stdout), {})
        self.assertIn("| toy | mcp__toy__ping | c1", log)

    def test_guard_denies_in_remote_session(self):
        result, _ = agent("agy", "PreToolUse", ["remote-command-guard.sh"],
                          agy_call("run_command", {"CommandLine": "printenv | cat"}), session="remote")
        self.assertEqual(result.returncode, 0)
        self.assertEqual(json.loads(result.stdout)["decision"], "deny")


class BadInputTest(unittest.TestCase):
    def test_bad_input_does_not_break_the_tool(self):
        for tool, expected in (("codex", ""), ("agy", "{}")):
            result = subprocess.run(["python3", str(HOOKS / "agent-hook.py"), tool, "PreToolUse"],
                                    input="not json", capture_output=True, text=True)
            self.assertEqual((result.returncode, result.stdout.strip()), (0, expected))


if __name__ == "__main__":
    unittest.main()
