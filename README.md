# herdr-agent-kit

어느 컴퓨터에서든 같은 규칙·훅·스킬로 Claude Code 를 쓰기 위한 글로벌 설정 묶음입니다.

**기본 환경은 herdr 안에서 쓰는 Claude Code + Codex 입니다.** Claude Code 가 코드를 쓰고, 옆 pane 의 codex 가 PR 을 리뷰합니다. 규칙과 일부 훅은 Codex 에도 연결합니다. agy(Antigravity CLI)를 쓰는 경우에만 `--with-agy` 로 agy 연결과 스펙·플랜 문서 리뷰를 추가합니다.
[sangrokjung/claude-forge](https://github.com/sangrokjung/claude-forge) v2.2.0 에서 실제로 쓰는 부분만 남겼습니다.

## 빠른 설치

```bash
git clone https://github.com/jongsangkuun/herdr-agent-kit.git ~/herdr-agent-kit
cd ~/herdr-agent-kit
./install.sh              # 기본: Claude Code + Codex
./install.sh --with-agy   # 선택: agy 도 연결
```

| 구분 | 필요한 것 |
|------|-----------|
| 필수 | Claude Code, `git`, `python3`, `jq` |
| 기본 환경 | herdr(`herdr-core`, `herdr-app`), `codex`, `gh` — 없으면 `install.sh` 가 경고하고, codex PR 리뷰가 돌지 않습니다 |
| 선택 | `agy` (`--with-agy` 일 때) |

macOS 와 Linux 에서 동작하고, Windows 는 WSL 에서 설치합니다.

커밋 전 키 검사에는 Git 2.54 이상과 `gitleaks` 가 필요합니다. `gitleaks` 는 Homebrew 가 있으면 `install.sh` 가 설치합니다.

클론만으로는 적용되지 않습니다. `./install.sh` 를 실행해야 `~/.claude` 에 연결됩니다. 설치 후에도 이 폴더를 지우면 안 됩니다.

자세한 설치 과정, 주의할 점, 되돌리는 방법은 [SETUP.ko.md](SETUP.ko.md) 에 있습니다.

## 들어 있는 것

| 경로 | 내용 | 적용 방식 |
|------|------|-----------|
| `rules/` | 모든 프로젝트에 적용되는 규칙 10개 | `~/.claude/rules` 로 링크 |
| `hooks/` | 도구 호출 전후에 실행되는 스크립트 6개, 커밋 전 키 검사 훅 1개, 프로젝트별로 켜는 codex PR 리뷰 훅 2개·agy 문서 리뷰 훅 2개 | `~/.claude/hooks` 로 링크 |
| `agent-hooks/` | 같은 훅을 codex(기본), agy(`--with-agy`) 에 연결하는 설정 | 각 도구의 `hooks.json` 에 병합 |
| `cc-chips-custom/` | 상태줄 | `~/.claude/cc-chips-custom` 으로 링크 |
| `skills/` | 직접 쓰는 스킬 `review-flow`, `context7-mcp` 와 agy 문서 리뷰용 스킬 | 앞의 두 스킬만 `~/.claude/skills/<이름>` 으로 링크 |
| `settings.json` | 권한, 훅 연결, 플러그인 활성화, 기본 모델·테마 | `~/.claude/settings.json` 에 병합 |
| `install.sh` | 위 항목을 연결하고 스킬·플러그인·MCP 서버를 설치, 규칙을 다른 도구로 내보냄, 전역 git 키 검사 훅 등록 | 직접 실행 |

### 규칙

| 파일 | 내용 |
|------|------|
| `golden-principles.md` | 핵심 원칙 12개 — 불변성, 테스트 먼저, 설계 없이 코딩 금지, 요청한 부분만 수정 등 |
| `interaction.md` | 한국어로 답변, 가정을 먼저 밝히기, 결론 먼저, 비유로 설명, `WebFetch` 금지 |
| `verification.md` | 실행 결과 없이 완료를 말하지 않기 |
| `coding-style.md` | 불변성, 작은 파일·함수, 오류 처리, 입력 검증 |
| `git-workflow-v2.md` | 한국어 커밋 메시지 규칙(타입·예시, AI 표기 금지), PR 템플릿과 작성 절차 |
| `security.md` | 커밋 전 보안 점검, 비밀값 관리 |
| `date-calculation.md` | 날짜 계산은 암산하지 않고 `date`·`python3` 로 |
| `testing.md` | 테스트 작성 기준 (테스트 파일을 다룰 때만 적용) |
| `environment.md` | 작업 디렉토리, 기술 스택, IDE |
| `context7.md` | 라이브러리·도구 질문은 Context7 MCP 로 최신 문서를 확인 |

### 훅

| 파일 | 시점 | 하는 일 |
|------|------|---------|
| `output-secret-filter.sh` | 도구 실행 후 | 출력에 섞인 키·토큰을 가림. 비밀번호 같은 느슨한 패턴은 원격 세션에서만 |
| `code-quality-reminder.sh` | 파일 수정 후 | 품질 점검 알림 |
| `remote-command-guard.sh` | Bash 실행 전 | 원격 세션에서 위험한 명령 차단 |
| `rate-limiter.sh` | MCP 도구 호출 전 | 호출 속도 제한 |
| `mcp-usage-tracker.sh` | MCP 도구 호출 전 | 호출 기록을 `~/.claude/mcp-usage.log` 에 남김 |
| `task-completed.sh` | 태스크 완료 시 | 완료 기록 |

### codex, agy 에서 쓰는 훅

`install.sh` 가 같은 훅을 codex(`~/.codex/hooks.json`)에 연결합니다. `--with-agy` 로 실행하면 agy(`~/.gemini/config/hooks.json`)에도 연결합니다. 두 도구는 입력·출력 형식이 달라 `agent-hook.py` 가 변환합니다. 다른 도구가 넣어 둔 훅은 그대로 둡니다.

| 훅 | codex | agy |
|------|------|------|
| `output-secret-filter.sh` | O | O |
| `code-quality-reminder.sh` | O | O |
| `mcp-usage-tracker.sh` | O | O |
| `remote-command-guard.sh`, `rate-limiter.sh` | 원격 세션에서만 | 원격 세션에서만 |
| `task-completed.sh`, PR·문서 리뷰 훅 | X | X |

- **codex 는 승인이 필요합니다.** 설치한 뒤 codex 의 `/hooks` 에서 새 훅을 한 번 승인해야 실행됩니다.
- 연결할 훅은 `agent-hooks/codex.json`, `agent-hooks/agy.json` 에서 바꾸고 `./install.sh` 를 다시 실행합니다. agy 를 쓰면 `--with-agy` 를 붙입니다.
- `--with-agy` 없이 다시 실행해도 이미 연결한 agy 훅은 그대로 둡니다.
- `./install.sh --remove-agent-hooks` 는 codex 와 agy **둘 다**에서 이 저장소 훅을 지웁니다. agy 만 끄려면 이 명령을 실행한 뒤 `./install.sh` 를 `--with-agy` 없이 다시 실행해 codex 훅을 다시 연결합니다 (codex 의 `/hooks` 에서 다시 승인).
- 테스트: `python3 -m unittest discover tests`

### 커밋 전 키 검사 (모든 저장소)

`install.sh` 가 전역 git 설정에 `git-secret-scan.sh` 를 pre-commit 훅으로 등록합니다. Claude Code 밖에서 하는 커밋도 검사합니다.

- 커밋할 내용에서 키·토큰으로 보이는 값을 찾거나 `gitleaks` 가 없으면 커밋을 막습니다.
- 저장소에 이미 있는 pre-commit 훅과 함께 실행됩니다.
- 오탐이면 그 줄에 `gitleaks:allow` 주석을 달거나, 출력된 Fingerprint 를 저장소의 `.gitleaksignore` 에 적습니다.
- 한 저장소에서만 끄려면 그 안에서 `git config hook.claude-forge-secret-scan.enabled false` 를 실행합니다.
- Git 이 2.54 보다 낮으면 적용되지 않고, `install.sh` 가 경고합니다.
- 알려진 키 형식과 무작위성이 높은 문자열을 찾으므로 단순한 비밀번호는 놓칠 수 있습니다.

### codex PR 리뷰 파이프라인 (기본, 전역으로 켬)

Claude Code 가 PR 을 올리면 옆 pane 의 codex(Codex CLI)가 리뷰 댓글을 달고, Claude Code 가 그 리뷰를 읽고 고칩니다. 기본 환경인 herdr 안에서 Claude Code 를 실행할 때 동작합니다. herdr 밖에서는 아무 일도 하지 않습니다.

| 파일 | 시점 | 하는 일 |
|------|------|---------|
| `codex-review-pane.sh` | 세션 시작 | Claude Code pane 오른쪽에 codex pane 을 띄움. 같은 프로젝트에서 띄운 pane 이 살아 있으면 다시 쓰고(프로젝트가 바뀌면 새로 띄움), 터미널 ID 는 `~/.claude/codex-review/<터미널>`, 작업 경로는 `<터미널>.cwd` 에 적어 둠 |
| `codex-review-request.sh` | Bash 실행 후 | `gh pr create` 출력에 주소만 있는 줄이 하나면 codex 에 리뷰를 요청하고 (`--help`·`--web` 는 건너뜀, 서로 다른 주소가 여럿이면 알리기만 함), Claude Code 에 "기다렸다가 리뷰를 읽고 반영" 지시를 넣음 |
| `codex-review-prompt.md` | — | codex 가 따르는 리뷰 절차와 댓글 형식. 프로젝트에 `.claude/codex-review-prompt.md` 가 있으면 그것을 씀 |

흐름은 이렇습니다.

1. Claude Code 시작 → codex pane 준비
2. Claude Code 가 코드를 쓰고 `gh pr create` 로 PR 생성
3. codex 가 PR 을 읽고 리뷰 하나(`COMMENT`)로 줄별 댓글 작성. 코드는 고치지 않음
4. codex 가 `herdr-core send` 로 끝났음을 알림 → Claude Code 가 리뷰를 읽고, 타당한 지적만 고쳐 커밋·push

이 두 훅은 저장소 `settings.json` 에 들어 있어 `./install.sh` 가 전역 `~/.claude/settings.json` 에 합칩니다. 그래서 **설치하면 모든 프로젝트에서 자동으로** 동작합니다 — 따로 프로젝트별 설정을 넣지 않아도 됩니다. 켜지는 조건은 그대로입니다: herdr 안에서 Claude Code 를 돌리고 codex·jq 가 깔려 있을 때만 동작하고, 그 밖에서는 아무 일도 하지 않습니다.

```json
{
  "hooks": {
    "SessionStart": [
      { "hooks": [{ "type": "command", "command": "~/.claude/hooks/codex-review-pane.sh", "timeout": 15 }] }
    ],
    "PostToolUse": [
      { "matcher": "Bash", "hooks": [{ "type": "command", "command": "~/.claude/hooks/codex-review-request.sh", "timeout": 120 }] }
    ]
  }
}
```

예전에 이 파이프라인을 프로젝트별 `.claude/settings.local.json` 에 직접 넣어 두었다면, 이제 전역에 들어오므로 같은 훅이 두 번 돕니다(codex pane 이 두 개 뜨거나 리뷰 요청이 두 번 감). 그 프로젝트의 `.claude/settings.local.json` 에서 위 `codex-review-pane.sh`·`codex-review-request.sh` 항목을 지워 중복을 없앱니다.

- 필요한 것: herdr(`herdr-core`, `herdr-app`), `codex`, `gh`, `jq`
- agy PR 리뷰 훅을 쓰던 프로젝트는 `git pull` 뒤 옛 훅 파일(`agy-review-*`)이 없어져 훅이 실행되지 않습니다. 그 프로젝트의 `.claude/settings.local.json` 에서 `agy-review-pane.sh`·`agy-review-request.sh` 를 `codex-review-*` 로 바꾸고, `.claude/agy-review-prompt.md` 를 두었다면 `.claude/codex-review-prompt.md` 로 이름을 바꾼 뒤 리뷰자 표기를 `[Codex-{모델명}-Review]` 로 고칩니다. 이 저장소를 이전 커밋으로 되돌릴 때는 설정도 옛 이름으로 되돌립니다.
- codex 는 `--approve-for-me` 로 띄웁니다. 샌드박스 밖 실행이 필요한 명령(`gh`, `herdr-core send`)의 승인 요청을 사람 대신 자동 검토가 처리하므로 리뷰 중에 멈추지 않습니다.
- 리뷰는 한 번만 돕니다. 고친 뒤 다시 받으려면 `~/.claude/hooks/codex-review-request.sh <PR 주소|번호>` 를 실행합니다.
- 리뷰 댓글은 `gh` 에 로그인된 계정 이름으로 올라갑니다.
- 자동 검토가 거절해 codex 가 사람의 허락을 물으면 codex pane 에서 직접 승인해야 합니다. Claude Code 는 대신 승인하지 않고 알려 주기만 합니다.
- git worktree 에는 `.claude/settings.local.json` 이 따라가지 않으므로, worktree 에서도 쓰려면 그 폴더에 같은 파일을 둡니다.

### agy 스펙·플랜 문서 리뷰 (선택: agy 사용 시, 프로젝트별로 켬)

Claude Code 가 쓴 스펙·구현 계획 문서를, 구현 명령을 받았을 때 agy(Antigravity CLI)가 한 번에 실제 코드와 대조해 리뷰합니다. 문서는 구현 전까지 계속 바뀌므로 쓸 때마다 리뷰하지 않습니다. PR 이 없으므로 결과는 GitHub 댓글이 아니라 파일로 남습니다. herdr 안에서만 동작합니다.

| 파일 | 시점 | 하는 일 |
|------|------|---------|
| `doc-review-notice.sh` | Write 실행 후 | `docs/superpowers/specs`·`plans` 에 문서가 쓰이면 Claude Code 에 "구현 명령을 받으면 코드를 쓰기 전에 리뷰를 요청하라"는 지시를 넣음. 리뷰 요청은 하지 않음 |
| `doc-review-request.sh` | Claude Code 가 직접 실행 | agy pane 을 새로 띄워 받은 문서(스펙과 플랜)를 함께 리뷰하게 함. `--finish` 는 쓴 한도를 기록하고 pane 을 닫음 |
| `doc-review-prompt.md` | — | agy 가 따르는 리뷰 관점과 결과 파일 형식. 프로젝트에 `.claude/doc-review-prompt.md` 가 있으면 그것을 씀 |
| `skills/security-side-effect-review/SKILL.md` | — | agy 가 함께 읽는 보안·사이드 이펙트 점검 항목. 프로젝트에 `.agents/skills/security-side-effect-review/SKILL.md` 가 있으면 그것을 씀 |

흐름은 이렇습니다.

1. Claude Code 가 스펙·플랜 문서를 씀 → 훅이 지시를 넣음. 이때는 리뷰하지 않고, 플랜 머리에 리뷰 명령 한 줄을 적어 새 세션에서도 잊지 않게 함
2. 사용자가 구현하라고 하면 Claude Code 가 코드를 쓰기 전에 `doc-review-request.sh <스펙> <플랜>` 실행 → agy pane 이 뜸 (codex pane 이 있으면 그 아래, 없으면 오른쪽)
3. agy 가 문서 폴더 옆 `reviews/<마지막 문서 이름>.review.md` 하나에 지적과 보안·사이드 이펙트 확인 표를 쓰고 `herdr-core send` 로 끝났음을 알림. 문서와 코드는 고치지 않음
4. Claude Code 가 지적을 확인해 타당한 것만 문서에 반영하고 `doc-review-request.sh --finish` 실행한 뒤 이어서 구현함. 설계 방향이나 범위가 바뀌는 지적이 있을 때만 먼저 물음

쓸 프로젝트의 `.claude/settings.local.json` 의 `PostToolUse` 에 아래를 넣습니다.

```json
{ "matcher": "Write", "hooks": [{ "type": "command", "command": "~/.claude/hooks/doc-review-notice.sh", "timeout": 10 }] }
```

- 필요한 것: herdr(`herdr-core`, `herdr-app`), `agy`, `jq`
- 확인 표는 지적이 없어도 항목마다 근거를 적습니다. 확인하지 못한 항목은 "확인 못 함" 으로 남습니다. "문제 없음" 도 agy 의 판단이므로 중요한 항목은 직접 확인합니다.
- 프로젝트 전용 점검 항목이 필요하면 스킬을 프로젝트의 `.agents/skills/` 로 복사해 고칩니다. 공개 저장소인 이곳에는 프로젝트 내부 정보를 적지 않습니다.
- 리뷰마다 agy 를 새로 띄웁니다. 대화를 이어 쓰면 컨텍스트가 쌓여 한도를 몇 배로 씁니다.
- 쓴 한도는 리뷰 전후의 `agy usage` 차이로 `~/.claude/doc-review/usage.log` 에 남습니다. 같은 계정으로 다른 agy 작업이 돌았으면 섞입니다.
- 건너뛰려면 `DOC_REVIEW_SKIP=1` 로 Claude Code 를 실행합니다. 대상 경로는 `DOC_REVIEW_PATH_RE` 로 바꿉니다.
- 문서를 Edit 로만 고칠 때는 지시가 다시 들어가지 않습니다. 인증·공개 API 처럼 위험한 설계는 플랜을 쓰기 전에 "리뷰해" 라고 하면 먼저 리뷰합니다. 재리뷰는 `doc-review-request.sh <문서>...` 를 다시 실행합니다 (결과 파일은 `.review-2.md` 로 따로 남음).
- agy 가 허락을 물으면 agy pane 에서 직접 승인해야 합니다.

### 스킬

이 저장소에 있는 스킬은 `install.sh` 가 `~/.claude/skills/<이름>` 으로 하나씩 링크하므로 `git pull` 만으로 반영됩니다. 직접 만든 다른 스킬은 건드리지 않습니다.

| 스킬 | 내용 |
|------|------|
| `review-flow` | `/review-flow` 로만 실행. 변경을 위험도(낮음·일반·높음)로 나눠 Codex 리뷰를 백그라운드로 돌리고, `--next` 를 주면 리뷰 중에 다음 작업을 새 Git Worktree 에서 진행 |
| `context7-mcp` | 라이브러리·프레임워크 질문에 Context7 MCP 로 최신 문서를 확인. [upstash/context7](https://github.com/upstash/context7) (MIT) 에서 가져옴 |
| `security-side-effect-review` | agy 문서 리뷰 훅이 직접 읽음. 링크하지 않음 |

아래 스킬의 본문은 이 저장소에 없고, `install.sh` 가 정해 둔 출처에서 받습니다.

| 스킬 | 출처 | 기준 |
|------|------|------|
| `superpowers:*` 15개 | [obra/superpowers-marketplace](https://github.com/obra/superpowers-marketplace) 플러그인 ([쉬운 설명](docs/superpowers.md)) | 7.1.0 |
| `andrej-karpathy-skills:karpathy-guidelines` | [forrestchang/andrej-karpathy-skills](https://github.com/forrestchang/andrej-karpathy-skills) 플러그인 | 1.0.0 |
| `code-review-skill` | [awesome-skills/code-review-skill](https://github.com/awesome-skills/code-review-skill) | 커밋 `4850184` |

플러그인은 버전을 고정할 수 없어, 설치된 버전이 기준과 다르면 `install.sh` 가 알려 주기만 합니다.

### MCP 서버

`install.sh` 가 사용자 범위(`claude mcp add -s user`)로 등록합니다. 사용자 범위에 같은 이름이 이미 있으면 키·헤더를 지우지 않도록 그대로 둡니다. 프로젝트 범위에만 있는 서버는 사용자 범위로 새로 등록합니다.

| 서버 | 등록 내용 | 비고 |
|------|-----------|------|
| `context7` | HTTP `https://mcp.context7.com/mcp` | `rules/context7.md` 가 씀. 키 없이 등록하므로 호출 한도를 늘리려면 직접 `Authorization` 헤더를 넣어 다시 등록. [쉬운 설명](docs/context7.md) |
| `serena` | `serena start-mcp-server --context claude-code --project-from-cwd` | `serena` 명령이 있을 때만 등록. 없으면 [oraios/serena](https://github.com/oraios/serena) 설치 후 다시 실행. [쉬운 설명](docs/serena.md) |

## Codex, agy

`install.sh` 가 `rules/*.md` 를 한 파일로 묶어 각 도구의 전역 지침 파일로 내보냅니다. 도구 폴더가 있을 때만 만듭니다.

| 도구 | 파일 | 조건 |
|------|------|------|
| Codex | `~/.codex/AGENTS.md` | 기본 |
| agy (Gemini CLI 도 같은 파일을 읽음) | `~/.gemini/GEMINI.md` | `--with-agy` |

codex 에는 훅도 일부 연결하고, `--with-agy` 면 agy 에도 연결합니다(위 표 참고). 권한 설정과 스킬·플러그인은 Claude Code 에만 적용됩니다. 자세한 내용은 [SETUP.ko.md](SETUP.ko.md) 에 있습니다.

## 설치 전에 알아 둘 것

- **권한이 넓습니다.** `settings.json` 이 `Bash(*)`, `Write(*)`, `Edit(*)` 를 전부 허용합니다.
- **기존 설정값이 바뀝니다.** `model`, `theme`, `tui` 등 같은 키는 이 저장소 값으로 덮어씁니다. 기존 파일은 `~/.claude/backups/` 에 남습니다.
- **그 컴퓨터에만 있는 훅과 키는 남습니다.** 터미널이나 에이전트 관리 앱이 `settings.json` 에 써넣은 내용은 지우지 않습니다.
- **`rules/environment.md` 는 개인 환경 기준입니다.** 작업 디렉토리(`~/Code`), 기술 스택, IDE 가 다르면 고쳐서 씁니다.

## 갱신

```bash
cd ~/herdr-agent-kit
git pull
./install.sh
```

`rules/`, `hooks/`, 상태줄, 링크된 스킬은 `git pull` 만으로 Claude Code 에 반영됩니다. `settings.json`, 스킬 커밋, 플러그인 기준, 링크할 스킬·MCP 서버가 바뀌었을 때와 Codex(`--with-agy` 면 agy 도)에 규칙을 반영할 때는 `./install.sh` 를 다시 실행해야 합니다. agy 를 쓰면 다시 실행할 때도 `--with-agy` 를 붙입니다.

## 라이선스

[MIT](LICENSE)
