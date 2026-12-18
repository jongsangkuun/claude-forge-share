# 설치 안내

Claude Code 글로벌 설정 묶음입니다. [sangrokjung/claude-forge](https://github.com/sangrokjung/claude-forge) v2.2.0 에서 실제로 쓰는 부분만 남겼습니다.

| 구성 | 내용 |
|------|------|
| `rules/` | 항상 적용되는 규칙 10개 — 결론 먼저, 비유로 설명, 검증 후 완료 보고, 날짜 계산, 커밋 규칙, 보안, 테스트, 코딩 스타일, 작업 환경, Context7 문서 확인 |
| `settings.json` | 권한, 훅 연결, 플러그인 활성화, 기본 모델·테마·상태줄 |
| `hooks/` | 출력의 비밀값 가리기, 위험한 Bash 명령 차단, MCP 도구 호출 기록·속도 제한, 코드 수정 후 품질 알림, codex PR 리뷰·agy 문서 리뷰 파이프라인(프로젝트별로 켬, README 참고), 모든 저장소의 커밋 전 키 검사 |
| `cc-chips-custom/` | 상태줄 |
| 플러그인 | superpowers, andrej-karpathy-skills (설치 중에 받음) |
| 단독 스킬 | code-review-skill (설치 중에 받음) |
| `skills/` | review-flow, context7-mcp (`~/.claude/skills` 로 링크) |
| MCP 서버 | context7, serena (설치 중에 등록) |
| 다른 도구 | Codex 용 전역 지침 파일(`rules/` 를 묶어 내보냄)과 훅(`agent-hooks/`). `--with-agy` 면 agy 에도 같은 지침 파일(`GEMINI.md`)과 훅 |

## 준비물

- 필수: Claude Code, `git`, `python3`, `jq`
- 기본 환경: herdr(`herdr-core`, `herdr-app`), `codex`, `gh`. 이 설정은 herdr 안에서 Claude Code + Codex 로 쓰는 것을 기본으로 합니다. 없으면 `install.sh` 가 경고하고, codex PR 리뷰가 돌지 않습니다
- 선택: `agy` — 쓰려면 `./install.sh --with-agy`
- 커밋 전 키 검사용: Git 2.54 이상, `gitleaks` (Homebrew 가 있으면 설치 중에 받음)
- macOS 또는 Linux. Windows 는 WSL 에서 설치합니다.
- 상태줄 아이콘은 Nerd Font 가 있어야 제대로 보입니다.

## 설치

```bash
# 1. 클론 — 설치 후에도 이 폴더를 지우면 안 됩니다 (~/.claude 가 이 폴더를 링크로 가리킵니다)
git clone https://github.com/jongsangkuun/claude-forge-share.git ~/claude-forge-share
cd ~/claude-forge-share

# 2. 설치
./install.sh              # 기본: Claude Code + Codex
./install.sh --with-agy   # agy 도 쓸 때
```

`install.sh` 가 하는 일:

1. `~/.claude` 의 `rules`, `hooks`, `cc-chips-custom` 과 `skills/review-flow`, `skills/context7-mcp` 를 이 저장소로 가는 링크로 바꿉니다. 이미 있던 것은 지우지 않고 `~/.claude/backups/claude-forge-share-<날짜>/` 로 옮깁니다.
2. 이 저장소의 `settings.json` 을 `~/.claude/settings.json` 에 합칩니다. 같은 키는 저장소 값으로 덮어쓰고, 그 컴퓨터에만 있는 키와 훅(터미널·에이전트 관리 앱이 써넣은 것)은 남깁니다. `~/.claude/hooks/` 를 가리키는 훅은 저장소 것으로 보고 저장소 내용으로 바꿉니다.
3. `~/.codex` 폴더가 있으면 `rules/` 를 묶어 `AGENTS.md` 로 내보내고, 훅도 codex 의 `hooks.json` 에 합칩니다. `--with-agy` 로 실행하면 agy 에도 같은 일(`~/.gemini/GEMINI.md`, agy `hooks.json`)을 합니다. codex 는 `/hooks` 에서 새 훅을 승인해야 실행됩니다.
4. 전역 git 설정에 커밋 전 키 검사 훅을 등록하고, `gitleaks` 가 없으면 Homebrew 로 설치한 뒤, 가짜 키 커밋이 막히는지 확인합니다. Git 이 2.54 보다 낮으면 경고하고 건너뜁니다.
5. 대화 기록, 프로젝트 메모리, 직접 만든 스킬·명령 등 `~/.claude` 의 나머지는 건드리지 않습니다.
6. 스킬 1개, 플러그인 2개, MCP 서버 2개(context7, serena)를 설치할지 묻습니다. MCP 서버는 사용자 범위에 같은 이름이 이미 있으면 그대로 두고, serena 는 `serena` 명령이 있을 때만 등록합니다.

링크와 설정만 맞추려면 `./install.sh --links-only` 를 씁니다. 이때 키 검사 훅은 등록하지만 `gitleaks` 는 설치하지 않습니다. 다시 실행해도 됩니다.

## 스킬이 오는 곳

| 종류 | 스킬 | 받는 방법 | 설치 위치 |
|------|------|-----------|-----------|
| 플러그인 | `superpowers:*` 15개 (기준 7.1.0), `andrej-karpathy-skills:*` 1개 (기준 1.0.0) | `install.sh` 가 마켓플레이스에서 설치 | `~/.claude/plugins/cache/` |
| 단독 스킬 | `code-review-skill` (커밋 `4850184`) | `install.sh` 가 정해 둔 커밋을 클론 | `~/.claude/skills/code-review-skill/` |
| 이 저장소 | `review-flow`, `context7-mcp` | `install.sh` 가 링크 | `~/.claude/skills/<이름>` → 이 저장소 `skills/<이름>` |
| 계정 동기화 | `anthropic-skills:*` (docx, pdf, xlsx 등) | 로그인하면 자동 | `~/.claude/skills/synced/` |
| 내장 | `code-review`, `simplify`, `init` 등 | Claude Code 에 포함 | 파일 없음 |

- 플러그인 설치 명령에는 버전 지정이 없습니다. 설치된 버전이 기준과 다르면 `install.sh` 가 알려 주기만 합니다. 기준을 올리려면 `install.sh` 의 `PLUGINS` 를 고칩니다.
- `code-review-skill` 을 올리려면 `install.sh` 의 `SKILL_COMMIT` 을 바꾸고 다시 실행합니다.

## Codex, agy 에서 쓸 때

두 도구는 `rules/` 폴더가 아니라 전역 지침 파일 하나를 읽습니다. `install.sh` 가 `rules/*.md` 를 한 파일로 묶어 내보냅니다.

| 도구 | 만들어지는 파일 | 조건 |
|------|-----------------|------|
| Codex | `~/.codex/AGENTS.md` (`CODEX_HOME` 이 있으면 그 폴더) | 폴더가 있을 때 (기본) |
| agy | `~/.gemini/GEMINI.md` | `--with-agy` 이고 `~/.gemini` 폴더가 있을 때 |

- 묶은 파일은 복사본입니다. `rules/` 를 고치거나 `git pull` 한 뒤에는 `./install.sh` 를 다시 실행해야 반영됩니다.
- 이미 있던 지침 파일은 `~/.claude/backups/claude-forge-share-<날짜>/` 로 옮깁니다. 이 스크립트가 만든 파일은 백업 없이 새로 씁니다.
- 도구를 나중에 설치했다면 한 번 실행해 폴더가 생긴 뒤 `./install.sh` 를 다시 실행합니다.
- codex(`--with-agy` 면 agy 도)에는 훅도 일부 연결합니다. 어떤 훅인지는 README 에 있습니다. `settings.json` 의 권한, 스킬·플러그인은 Claude Code 에만 적용됩니다.
- 규칙에는 Claude Code 전용 표현(`WebFetch` 금지, `superpowers:*` 스킬 이름)이 그대로 들어 있습니다. `testing.md` 는 Claude Code 에서는 테스트 파일을 다룰 때만 적용되지만, 묶은 파일에서는 항상 적용됩니다.
- Gemini CLI 도 `~/.gemini/GEMINI.md` 를 읽습니다. `--with-agy` 로 내보낸 파일이 Gemini CLI 에도 적용되고, 직접 쓰던 파일은 백업 후 바뀝니다.
- `--with-agy` 없이 다시 실행해도 이미 내보낸 `GEMINI.md` 와 agy 훅은 그대로 둡니다. 내용을 갱신하려면 `--with-agy` 를 붙여 실행합니다.

## 플러그인을 직접 설치할 때

Claude Code 안에서 실행합니다.

```
/plugin marketplace add obra/superpowers-marketplace
/plugin install superpowers@superpowers-marketplace
/plugin marketplace add forrestchang/andrej-karpathy-skills
/plugin install andrej-karpathy-skills@karpathy-skills
```

`code-review-skill` 은 플러그인이 아니라서 `./install.sh` 를 다시 실행해 받습니다.

## 알아 둘 것

- **권한이 넓습니다.** `settings.json` 이 `Bash(*)`, `Write(*)`, `Edit(*)` 를 전부 허용합니다. 막는 것은 `WebFetch`, `sudo`, `chmod 777`, `/dev/*` 리다이렉트, `~/.ssh/` 쓰기뿐입니다. 불편하면 `permissions.allow` 를 줄입니다.
- **`WebFetch` 를 막아 두었습니다.** 웹은 `WebSearch` 로만 봅니다. 페이지 본문을 직접 읽게 하려면 `settings.json` 의 `permissions.deny` 에서 `WebFetch` 를 빼고 `rules/interaction.md` 의 Web Fetching 절을 지웁니다.
- **모델·테마는 취향입니다.** `model`(`fable`), `theme`, `tui` 를 `/config` 로 바꾸면 그 컴퓨터의 `~/.claude/settings.json` 만 바뀌고, 다음 `./install.sh` 때 저장소 값으로 돌아갑니다. 모든 컴퓨터에 적용하려면 이 저장소의 `settings.json` 을 고치고 `./install.sh` 를 다시 실행합니다.
- **키 검사는 모든 저장소에 적용됩니다.** `gitleaks` 를 지우거나 이 저장소 폴더를 옮기면 모든 커밋이 막힙니다. 오탐 처리와 저장소별로 끄는 방법은 README 에 있습니다.
- **커밋 규칙은 한국어 기준입니다.** `rules/git-workflow-v2.md` 에 있습니다. 저장소의 `CLAUDE.md` 에 다른 규칙이 있으면 그쪽이 우선합니다.
- **갱신:** `git pull` 로 받습니다. `rules`, `hooks`, 상태줄, 링크된 스킬은 Claude Code 에 바로 반영됩니다. `settings.json`·스킬·플러그인 기준이 바뀌었거나 Codex(`--with-agy` 면 agy 도)에 규칙을 반영하려면 `./install.sh` 를 다시 실행합니다. agy 를 쓰면 `--with-agy` 를 붙입니다.

## 되돌리기

```bash
./install.sh --remove-agent-hooks   # 이 저장소 폴더에서 실행. codex, agy 에 넣은 훅만 제거
git config --global --remove-section hook.claude-forge-secret-scan   # 먼저 실행 (안 하면 커밋이 막힘)
cd ~/.claude && rm rules hooks cc-chips-custom
rm -rf skills/code-review-skill
rm skills/review-flow skills/context7-mcp   # 링크만 지움
# 설치할 때 "등록: MCP <이름>" 으로 나온 서버만 지웁니다. "그대로 둠" 으로 나온 서버는 설치 전부터 있던 것이라 지우지 않습니다.
claude mcp remove -s user <이름>
# 스킬 백업이 있었다면 먼저 제자리로 (아래 일괄 이동은 skills 밖에 풀어 놓습니다)
mv backups/claude-forge-share-<날짜>/skills-review-flow skills/review-flow
mv backups/claude-forge-share-<날짜>/skills-context7-mcp skills/context7-mcp
# 내보낸 지침 파일: 이 저장소가 만든 파일(첫 줄이 표식)만 지웁니다. 직접 쓰던 파일은 남습니다
for f in "${CODEX_HOME:-$HOME/.codex}/AGENTS.md" ~/.gemini/GEMINI.md; do
  head -n 1 "$f" 2>/dev/null | grep -qx '<!-- claude-forge-share 가 rules/ 를 묶어 만든 파일 -->' && rm "$f"
done
# 설치 때 백업한 지침 파일이 있으면 제자리로 (아래 일괄 이동은 ~/.claude 에 풀어 놓습니다)
# 백업 이름은 install.sh 와 같이 "폴더 이름(앞의 점 뺌)-파일 이름" 입니다. 링크였던 파일도 링크째 되돌립니다.
# 설치 뒤 새로 쓴 파일이 있으면 덮어쓰지 않고, 백업을 그 옆 <파일>.claude-forge-share.bak(이미 있으면 .bak.1, .bak.2 …)으로 옮겨 둡니다
B=backups/claude-forge-share-<날짜>
codex_dir="${CODEX_HOME:-$HOME/.codex}"; codex_name="$(basename "$codex_dir")"
for pair in "$B/${codex_name#.}-AGENTS.md|$codex_dir/AGENTS.md" "$B/gemini-GEMINI.md|$HOME/.gemini/GEMINI.md"; do
  src="${pair%%|*}" dst="${pair#*|}"
  [ -f "$src" ] || [ -L "$src" ] || continue
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    bak="$dst.claude-forge-share.bak"; n=1
    while [ -e "$bak" ] || [ -L "$bak" ]; do bak="$dst.claude-forge-share.bak.$n"; n=$((n + 1)); done
    mv "$src" "$bak" && echo "건너뜀: $dst 가 있습니다. 설치 전 파일 $bak 과 직접 비교하세요"
  else
    mv "$src" "$dst"
  fi
done
# 남은 백업이 있으면 ~/.claude 로 (settings.json 은 백업본으로 덮어씁니다)
for f in "$B"/* "$B"/.[!.]*; do
  [ -e "$f" ] || [ -L "$f" ] || continue
  mv -f "$f" .
done
```

`settings.json` 백업이 없으면 설치 전과 내용이 같았다는 뜻이니 그대로 둡니다.
