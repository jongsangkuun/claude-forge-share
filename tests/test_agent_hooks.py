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

    def test_long_single_line_does_not_time_out(self):
        result, _ = agent("codex", "PostToolUse", ["output-secret-filter.sh"],
                          {"tool_name": "Bash", "tool_input": {}, "tool_response": "a" * 300_000 + f"\n{GITHUB_KEY}"})
        self.assertIn("***MASKED***", result.stdout)
        self.assertNotIn(GITHUB_KEY, result.stdout)

    def test_masks_url_encoded_key(self):
        encoded = "q%3D" + GITHUB_KEY.replace("_", "%5F")
        self.assertNotIn(encoded, claude_filter({"stdout": encoded})["updatedToolOutput"]["stdout"])

    def test_masks_every_part_of_dotted_key(self):
        parts = ["eyJhbGciOiJIUzI1NiJ9", "eyJyb2xlIjoic2VydmljZSJ9", "c2lnbmF0dXJlLXBhcnQ"]
        for quote in ("", '"'):
            line = f"SUPABASE_SERVICE_ROLE_KEY={quote}{'.'.join(parts)}{quote} next"
            output = claude_filter({"stdout": line})["updatedToolOutput"]["stdout"]
            self.assertFalse([part for part in parts if part in output], output)
            self.assertTrue(output.endswith(" next"))

    def test_code_reading_env_is_untouched(self):
        for line in ("OPENAI_API_KEY=process.env.OPENAI_API_KEY", "GITHUB_TOKEN=${GITHUB_TOKEN_FROM_VAULT}"):
            self.assertIsNone(claude_filter({"stdout": line}), line)

    def test_masks_object_keys_without_losing_items(self):
        other = GITHUB_KEY[:8] + "Z" * 32 + GITHUB_KEY[-4:]
        output = claude_filter({"rows": {GITHUB_KEY: 1, other: 2}})["updatedToolOutput"]
        self.assertNotIn(GITHUB_KEY, json.dumps(output))
        self.assertNotIn(other, json.dumps(output))
        self.assertEqual(sorted(output["rows"].values()), [1, 2])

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


class InstallTest(unittest.TestCase):
    """다른 도구의 훅은 설치, 재설치, 제거 어느 때도 사라지면 안 된다."""

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        home = Path(temp.name) / "my home"
        self.codex = home / "codex dir" / "hooks.json"
        self.agy = home / ".gemini" / "config" / "hooks.json"
        for folder in (self.codex.parent, self.agy.parent, home / ".gemini" / "antigravity-cli"):
            folder.mkdir(parents=True)
        self.env = {**os.environ, "HOME": str(home), "CODEX_HOME": str(self.codex.parent),
                    "XDG_CONFIG_HOME": str(home / ".config")}

    def install(self, option):
        subprocess.run([str(HOOKS.parent / "install.sh"), option], env=self.env,
                       check=True, capture_output=True, timeout=60)

    def commands(self):
        events = json.loads(self.codex.read_text())["hooks"]
        return [hook["command"] for groups in events.values() for group in groups for hook in group["hooks"]]

    def test_other_hooks_survive(self):
        other = {"type": "command", "command": "python3 /opt/other/agent-hook.py"}
        audit = {"type": "command", "command": "audit-local"}
        self.codex.write_text(json.dumps({"hooks": {"PreToolUse": [{"hooks": [other]}]}}))
        self.agy.write_text(json.dumps({"other": {"Stop": [other]}}))
        self.install("--links-only")
        self.assertEqual(len(self.commands()), 4)

        # 사용자가 저장소 훅과 같은 그룹에 자기 훅을 더한 경우
        data = json.loads(self.codex.read_text())
        data["hooks"]["PreToolUse"][1]["hooks"].append(audit)
        self.codex.write_text(json.dumps(data))
        self.install("--links-only")
        self.assertEqual(len(self.commands()), 5)
        self.assertIn("audit-local", self.commands())

        self.install("--remove-agent-hooks")
        self.assertEqual(sorted(self.commands()), ["audit-local", other["command"]])
        self.assertEqual(json.loads(self.agy.read_text()), {"other": {"Stop": [other]}})


class BadInputTest(unittest.TestCase):
    def test_bad_input_does_not_break_the_tool(self):
        for tool, expected in (("codex", ""), ("agy", "{}")):
            result = subprocess.run(["python3", str(HOOKS / "agent-hook.py"), tool, "PreToolUse"],
                                    input="not json", capture_output=True, text=True)
            self.assertEqual((result.returncode, result.stdout.strip()), (0, expected))


if __name__ == "__main__":
    unittest.main()
