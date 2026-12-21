"""install.sh 스킬 링크·MCP 등록과 codex 리뷰 요청 훅 테스트. 실행: python3 -m unittest discover tests

install.sh 는 저장소 사본에서 돌린다. 원본에서 돌리면 실패할 때 저장소 파일이 옮겨질 수 있다.
"""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
PR_URL = "https://github.com/a/b/pull/7"


def bash(script, env, cwd=None):
    return subprocess.run(["bash", "-c", script], capture_output=True, text=True,
                          env=env, cwd=cwd, timeout=60)


class InstallTestBase(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name)
        self.repo = self.tmp / "repo"
        self.repo.mkdir()
        shutil.copy(REPO / "install.sh", self.repo / "install.sh")
        for folder in ("skills", "rules", "agent-hooks"):
            shutil.copytree(REPO / folder, self.repo / folder)
        self.home = self.tmp / "home"
        (self.home / ".claude").mkdir(parents=True)
        # 실행하는 사람의 설정 위치·도구 경로가 섞이지 않게 뺀다. 필요한 테스트에서만 넣는다.
        # CODEX_HOME 이 남아 있으면 HOME 을 바꿔도 실제 codex 설정을 덮어쓴다.
        outside = {"CLAUDE_CONFIG_DIR", "CODEX_HOME", "HC_BIN", "HERDR_APP_BIN"}
        base = {k: v for k, v in os.environ.items() if k not in outside}
        self.env = {**base, "HOME": str(self.home), "CODEX_HOME": str(self.home / ".codex")}

    def call(self, body, env=None, args=""):
        return bash(f'source "{self.repo}/install.sh" {args}; {body}', env or self.env, cwd=self.tmp)


class LinkSkillsTest(InstallTestBase):
    def test_links_each_skill_and_keeps_own_skills(self):
        own = self.home / ".claude" / "skills" / "my-own"
        own.mkdir(parents=True)
        result = self.call("link_skills")
        self.assertEqual(result.returncode, 0, result.stderr)
        for name in ("review-flow", "context7-mcp"):
            link = self.home / ".claude" / "skills" / name
            self.assertTrue(link.is_symlink())
            self.assertTrue((link / "SKILL.md").is_file())
        self.assertTrue(own.is_dir())

    def test_skills_folder_already_linked_to_repo_keeps_sources(self):
        (self.home / ".claude" / "skills").symlink_to(self.repo / "skills")
        result = self.call("link_skills")
        self.assertEqual(result.returncode, 0, result.stderr)
        for name in ("review-flow", "context7-mcp"):
            source = self.repo / "skills" / name
            self.assertFalse(source.is_symlink(), f"{name} 원본이 링크로 바뀜")
            self.assertTrue((source / "SKILL.md").is_file(), f"{name} 원본이 사라짐")
        self.assertFalse((self.home / ".claude" / "backups").exists())


class AgyOptionTest(InstallTestBase):
    """기본은 Claude + Codex 만. agy 훅과 GEMINI.md 는 --with-agy 일 때만."""

    def setUp(self):
        super().setUp()
        (self.home / ".codex").mkdir()
        (self.home / ".gemini" / "antigravity-cli").mkdir(parents=True)
        self.agy_hooks = self.home / ".gemini" / "config" / "hooks.json"
        self.gemini_rules = self.home / ".gemini" / "GEMINI.md"

    def install(self, args=""):
        result = self.call("install_agent_hooks && export_agent_rules", args=args)
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout

    def test_default_installs_codex_only(self):
        out = self.install()
        self.assertTrue((self.home / ".codex" / "hooks.json").is_file())
        self.assertTrue((self.home / ".codex" / "AGENTS.md").is_file())
        self.assertFalse(self.agy_hooks.exists())
        self.assertFalse(self.gemini_rules.exists())
        self.assertIn("--with-agy", out)

    def test_with_agy_installs_agy_too(self):
        self.install("--with-agy")
        self.assertTrue((self.home / ".codex" / "hooks.json").is_file())
        self.assertIn("herdr-agent-kit", json.loads(self.agy_hooks.read_text()))
        self.assertTrue(self.gemini_rules.is_file())

    def test_reinstall_cleans_legacy_key(self):
        """옛 이름(claude-forge-share) 으로 설치돼 있던 묶음은 재설치 때 중복 없이 교체된다."""
        self.agy_hooks.parent.mkdir(parents=True, exist_ok=True)
        self.agy_hooks.write_text(json.dumps({"claude-forge-share": {"PreToolUse": []}}))
        self.install("--with-agy")
        keys = json.loads(self.agy_hooks.read_text())
        self.assertIn("herdr-agent-kit", keys)
        self.assertNotIn("claude-forge-share", keys)

    def test_with_agy_without_agy_installed_skips(self):
        shutil.rmtree(self.home / ".gemini")
        out = self.install("--with-agy")
        self.assertFalse(self.agy_hooks.exists())
        self.assertIn("antigravity-cli 없음", out)

    def test_rerun_without_flag_keeps_installed_agy_hooks(self):
        self.install("--with-agy")
        before = self.agy_hooks.read_text()
        self.install()
        self.assertEqual(self.agy_hooks.read_text(), before)

    def test_remove_cleans_agy_even_if_agy_folder_is_gone(self):
        self.install("--with-agy")
        shutil.rmtree(self.home / ".gemini" / "antigravity-cli")
        result = self.call("install_agent_hooks", args="--remove-agent-hooks")
        self.assertEqual(result.returncode, 0, result.stderr)
        keys = json.loads(self.agy_hooks.read_text())
        self.assertNotIn("herdr-agent-kit", keys)
        self.assertNotIn("claude-forge-share", keys)

    def test_remove_cleans_agy_without_flag(self):
        self.install("--with-agy")
        # 옛 이름 묶음이 남아 있어도 제거가 함께 치운다.
        data = json.loads(self.agy_hooks.read_text())
        data["claude-forge-share"] = {"PreToolUse": []}
        self.agy_hooks.write_text(json.dumps(data))
        result = self.call("install_agent_hooks", args="--remove-agent-hooks")
        self.assertEqual(result.returncode, 0, result.stderr)
        keys = json.loads(self.agy_hooks.read_text())
        self.assertNotIn("herdr-agent-kit", keys)
        self.assertNotIn("claude-forge-share", keys)


class BaseToolsTest(InstallTestBase):
    """기본 환경은 herdr 안의 Claude Code + Codex. 없는 도구는 경고만 하고 설치는 계속한다.

    /usr/bin/gh 처럼 시스템에 깔린 도구가 섞이지 않도록 점검하는 동안만 PATH 를 임시 폴더로 한정한다.
    """

    def path_with(self, *tools):
        bin_dir = self.tmp / "bin"
        bin_dir.mkdir(exist_ok=True)
        for tool in tools:
            fake = bin_dir / tool
            fake.write_text("#!/bin/sh\nexit 0\n")
            fake.chmod(0o755)
        return {**self.env, "PATH": f"{bin_dir}:/usr/bin:/bin"}

    def check(self, env, args=""):
        return self.call(f'PATH="{self.tmp / "bin"}"; check_base_tools', env=env, args=args)

    def local_bin(self, *tools):
        bin_dir = self.home / ".local" / "bin"
        bin_dir.mkdir(parents=True, exist_ok=True)
        for tool in tools:
            fake = bin_dir / tool
            fake.write_text("#!/bin/sh\nexit 0\n")
            fake.chmod(0o755)
        return bin_dir

    def test_missing_base_tools_are_warned(self):
        result = self.check(env=self.path_with())
        self.assertEqual(result.returncode, 0, result.stderr)
        for tool in ("herdr-core", "herdr-app", "codex", "gh"):
            self.assertIn(tool, result.stderr)
        self.assertNotIn("agy", result.stderr)

    def test_all_base_tools_present_is_quiet(self):
        result = self.check(env=self.path_with("herdr-core", "herdr-app", "codex", "gh"))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stderr, "")

    def test_herdr_in_local_bin_counts_like_the_hooks(self):
        self.local_bin("herdr-core", "herdr-app")
        result = self.check(env=self.path_with("codex", "gh"))
        self.assertEqual(result.stderr, "")

    def test_herdr_env_overrides_count(self):
        fake = self.path_with("codex", "gh")
        bin_dir = self.tmp / "bin"
        for tool in ("hc", "app"):
            (bin_dir / tool).write_text("#!/bin/sh\nexit 0\n")
            (bin_dir / tool).chmod(0o755)
        env = {**fake, "HC_BIN": str(bin_dir / "hc"), "HERDR_APP_BIN": str(bin_dir / "app")}
        self.assertEqual(self.check(env=env).stderr, "")

    def test_codex_only_in_local_bin_is_warned(self):
        self.local_bin("codex")
        result = self.check(env=self.path_with("herdr-core", "herdr-app", "gh"))
        self.assertIn("codex", result.stderr)

    def test_with_agy_checks_agy(self):
        env = self.path_with("herdr-core", "herdr-app", "codex", "gh")
        result = self.check(env=env, args="--with-agy")
        self.assertIn("agy", result.stderr)


class McpServerTest(InstallTestBase):
    def setUp(self):
        super().setUp()
        bin_dir = self.tmp / "bin"
        bin_dir.mkdir()
        self.log = self.tmp / "claude.log"
        fake = bin_dir / "claude"
        fake.write_text(f'#!/bin/bash\necho "$*" >> "{self.log}"\nexit 0\n')
        fake.chmod(0o755)
        self.env = {**self.env, "PATH": f"{bin_dir}:/usr/bin:/bin"}

    def write_config(self, config):
        (self.home / ".claude.json").write_text(json.dumps(config))

    def added(self):
        lines = self.log.read_text().splitlines() if self.log.exists() else []
        return [line for line in lines if line.startswith("mcp add")]

    def test_user_scope_server_is_left_alone(self):
        self.write_config({"mcpServers": {"context7": {"type": "http", "url": "x"}}})
        result = self.call("add_mcp_server context7 --transport http x")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.added(), [])

    def test_project_only_server_still_registers_user_scope(self):
        self.write_config({"projects": {"/p": {"mcpServers": {"context7": {"type": "http", "url": "x"}}}}})
        result = self.call("add_mcp_server context7 --transport http x")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.added(), ["mcp add -s user context7 --transport http x"])

    def test_config_dir_is_used_for_lookup(self):
        work = self.home / "work"
        work.mkdir()
        (work / ".claude.json").write_text(json.dumps({"mcpServers": {"context7": {"type": "http", "url": "x"}}}))
        env = {**self.env, "CLAUDE_CONFIG_DIR": str(work)}
        result = self.call("add_mcp_server context7 --transport http x", env)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.added(), [])

    def test_default_config_ignored_when_config_dir_is_set(self):
        self.write_config({"mcpServers": {"context7": {"type": "http", "url": "x"}}})
        (self.home / "work").mkdir()
        env = {**self.env, "CLAUDE_CONFIG_DIR": str(self.home / "work")}
        result = self.call("add_mcp_server context7 --transport http x", env)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(self.added()), 1)

    def test_missing_config_registers(self):
        result = self.call("add_mcp_server context7 --transport http x")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(self.added()), 1)


class CodexReviewRequestTest(unittest.TestCase):
    """리뷰를 요청할 주소를 찾으면 stdout 에 지시가 나온다. pane 과 herdr 는 가짜로 둔다."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        hooks = Path(tmp.name) / "hooks"
        hooks.mkdir()
        shutil.copy(REPO / "hooks" / "codex-review-request.sh", hooks)
        shutil.copy(REPO / "hooks" / "codex-review-prompt.md", hooks)
        if (REPO / "hooks" / "pr_create_command.py").exists():
            shutil.copy(REPO / "hooks" / "pr_create_command.py", hooks)
        pane = hooks / "codex-review-pane.sh"
        pane.write_text("#!/bin/bash\necho t9\n")
        pane.chmod(0o755)
        self.hook = hooks / "codex-review-request.sh"
        self.env = {**os.environ, "HC_TERMINAL_ID": "t1", "HC_BIN": "/bin/echo",
                    "CODEX_REVIEW_DRY_RUN": "1", "CLAUDE_PROJECT_DIR": tmp.name}

    def requested(self, command, stdout):
        payload = {"tool_input": {"command": command}, "tool_response": {"stdout": stdout}}
        result = subprocess.run([str(self.hook)], input=json.dumps(payload), capture_output=True,
                                text=True, env=self.env, timeout=30)
        self.assertEqual(result.returncode, 0, result.stderr)
        return PR_URL in result.stdout

    def test_url_line_followed_by_other_output(self):
        self.assertTrue(self.requested("gh pr create -t x && echo done", f"{PR_URL}\ndone\n"))

    def test_url_inside_sentence_is_ignored(self):
        self.assertFalse(self.requested("gh pr create", f"see {PR_URL} now\n"))

    def test_help_does_not_request_review_of_other_pr(self):
        command = "gh pr view 7 --json url -q .url && gh pr create --help"
        self.assertFalse(self.requested(command, f"{PR_URL}\nCreate a pull request\n"))

    def test_help_inside_quoted_body_still_requests_review(self):
        self.assertTrue(self.requested('gh pr create -t test -b "Update --help text"', f"{PR_URL}\n"))

    def test_help_followed_by_separator_is_detected(self):
        command = "gh pr view 7 --json url -q .url && gh pr create --help; echo done"
        self.assertFalse(self.requested(command, f"{PR_URL}\nCreate a pull request\ndone\n"))

    def test_env_prefix_and_full_path_request_review(self):
        self.assertTrue(self.requested("GH_TOKEN=x /opt/homebrew/bin/gh pr create -t t", f"{PR_URL}\n"))

    def test_unparsable_command_asks_for_manual_request(self):
        payload = {"tool_input": {"command": 'gh pr create -b "open'}, "tool_response": {"stdout": f"{PR_URL}\n"}}
        result = subprocess.run([str(self.hook)], input=json.dumps(payload), capture_output=True,
                                text=True, env=self.env, timeout=30)
        self.assertIn("해석하지 못해", result.stdout)

    def test_unparsable_command_without_url_is_silent(self):
        payload = {"tool_input": {"command": "cat <<'EOF'\ngh pr create isn't run\nEOF"}, "tool_response": {"stdout": "ok\n"}}
        result = subprocess.run([str(self.hook)], input=json.dumps(payload), capture_output=True,
                                text=True, env=self.env, timeout=30)
        self.assertEqual(result.stdout, "")

    def test_newline_separated_commands_request_review(self):
        self.assertTrue(self.requested("git push -u origin HEAD\ngh pr create --fill", f"{PR_URL}\n"))

    def test_line_continuation_keeps_one_command(self):
        self.assertTrue(self.requested("gh pr create \\\n  --fill", f"{PR_URL}\n"))
        self.assertFalse(self.requested("gh pr create \\\n  --web", f"{PR_URL}\n"))

    def test_newline_inside_quoted_body_is_not_a_separator(self):
        self.assertTrue(self.requested('gh pr create -t t -b "line1\n--help\nline3"', f"{PR_URL}\n"))

    def test_heredoc_body_is_not_a_command(self):
        command = "cat <<'EOF'\ngh pr create --fill\nhttps://github.com/a/b/pull/7\nEOF\necho done"
        self.assertFalse(self.requested(command, f"gh pr create --fill\n{PR_URL}\ndone\n"))

    def test_command_after_heredoc_is_found(self):
        command = "cat <<EOF > body.md\nnotes --web\nEOF\ngh pr create -F body.md"
        self.assertTrue(self.requested(command, f"{PR_URL}\n"))

    def test_comment_options_are_ignored(self):
        self.assertTrue(self.requested("gh pr create --fill # --web 대신 CLI로 생성", f"{PR_URL}\n"))

    def test_command_after_comment_line_is_kept(self):
        self.assertTrue(self.requested("git push # 먼저 올림\ngh pr create --fill", f"{PR_URL}\n"))

    def test_hash_inside_word_is_not_a_comment(self):
        self.assertFalse(self.requested("gh pr create -t issue#1 --web", f"{PR_URL}\n"))

    def test_here_string_is_not_a_heredoc(self):
        command = "read -r base <<< 'main'\ngh pr create --base \"$base\" --fill"
        self.assertTrue(self.requested(command, f"{PR_URL}\n"))

    def test_backslash_quoted_heredoc_body_is_skipped(self):
        command = "cat <<\\EOF\ngh pr create --fill\nhttps://github.com/a/b/pull/7\nEOF\necho done"
        self.assertFalse(self.requested(command, f"gh pr create --fill\n{PR_URL}\ndone\n"))

    def test_unknown_heredoc_syntax_asks_for_manual_request(self):
        payload = {"tool_input": {"command": "cat <<$X\ngh pr create\n"}, "tool_response": {"stdout": f"{PR_URL}\n"}}
        result = subprocess.run([str(self.hook)], input=json.dumps(payload), capture_output=True,
                                text=True, env=self.env, timeout=30)
        self.assertIn("해석하지 못해", result.stdout)

    def test_web_does_not_request_review(self):
        self.assertFalse(self.requested("gh pr create --web", f"{PR_URL}\n"))


if __name__ == "__main__":
    unittest.main()
