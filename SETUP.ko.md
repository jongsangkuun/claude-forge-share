# 설치 안내 (공유본)

이 저장소는 [sangrokjung/claude-forge](https://github.com/sangrokjung/claude-forge) v2.2.0 을 바탕으로 정리한 Claude Code 글로벌 설정입니다.
규칙·스킬·명령·에이전트·훅·`settings.json` 이 한 묶음으로 들어 있습니다.

## 준비물

- Claude Code, `git`, `jq`, `python3`
- macOS 또는 Linux (`install.sh`). Windows 는 `install.ps1`.

## 설치

```bash
# 1. 클론 — 설치 후에도 이 폴더를 지우면 안 됩니다 (~/.claude 가 이 폴더를 링크로 가리킵니다)
git clone --recurse-submodules https://github.com/jongsangkuun/claude-forge-share.git ~/claude-forge
cd ~/claude-forge

# 2. 설치
./install.sh
```

`install.sh` 가 하는 일:

- `~/.claude` 가 이미 있으면 백업할지 묻습니다. `y` 를 누르면 **`~/.claude` 전체**(대화 기록·프로젝트 메모리 포함)를 `~/.claude.backup.<날짜>` 로 옮깁니다. 기존 기록이 필요하면 설치 후 그 폴더에서 `projects/`, `history.jsonl` 을 다시 가져옵니다.
- `n` 을 누르면 `~/.claude` 의 `agents`, `rules`, `commands`, `scripts`, `skills`, `hooks`, `cc-chips`, `cc-chips-custom`, `settings.json` 만 지우고 이 저장소로 가는 링크로 바꿉니다. 직접 만든 스킬·설정이 그 자리에 있었다면 먼저 따로 복사해 둡니다.
- MCP 서버를 설치할지 묻습니다.

## 플러그인

`settings.json` 에 두 플러그인이 켜져 있습니다. 처음 실행할 때 설치되지 않으면 Claude Code 안에서 직접 설치합니다.

```
/plugin marketplace add obra/superpowers-marketplace
/plugin install superpowers@superpowers-marketplace
/plugin marketplace add forrestchang/andrej-karpathy-skills
/plugin install andrej-karpathy-skills@karpathy-skills
```

## MCP 서버

규칙(`rules/interaction.md`)이 `WebFetch` 를 막고 `jina-reader`·`fetch`·`context7` 을 쓰라고 합니다.
이 서버들이 없으면 웹 페이지를 읽을 방법이 `WebSearch` 뿐입니다. `claude mcp list` 로 확인합니다.

정의는 `.mcp.json` 에 있습니다. `github` 서버는 `GITHUB_PERSONAL_ACCESS_TOKEN` 환경변수가 필요합니다 — 토큰은 각자 발급하고 저장소에 넣지 않습니다.

## 원본과 다른 점

| 항목 | 내용 |
|------|------|
| `settings.json` | 플러그인 2개 활성화, 기본 모델 `fable`, 전체 화면 TUI, 테마 `dark-daltonized` 추가. 훅·권한은 원본과 같음 |
| `rules/git-workflow-v2.md` | PR 제목·본문에 Claude/AI 표기를 넣지 않는다는 규칙 추가 |
| `skills/using-superpowers` | 삭제 — superpowers 플러그인이 같은 스킬을 제공 |
| `.gitignore` | Claude 앱이 만드는 `skills/synced/`, `skills/.trash/` 제외 |

## 알아 둘 것

- **권한이 넓습니다.** `settings.json` 이 `Bash(*)`, `Write(*)`, `Edit(*)` 를 전부 허용합니다. 막는 것은 `WebFetch`, `sudo`, `chmod 777`, `/dev/*` 리다이렉트, `~/.ssh/` 쓰기뿐입니다. 불편하면 `permissions.allow` 를 줄입니다.
- **모델·테마는 취향입니다.** `model`, `theme`, `tui` 는 `/config` 로 바꿉니다.
- **`rules/agents-v2.md` 는 원본 작성자 환경 기준입니다.** 에이전트 34개를 말하지만 이 저장소에는 11개(`agents/`)만 있고, `~/qjc-office/...` 참조 경로는 없습니다.
- **갱신:** 이 저장소의 변경은 `git pull` 로 받습니다. `/forge-update` 는 `origin` 을 당기므로 같은 동작입니다. 원본(`upstream`)의 새 버전은 자동으로 들어오지 않습니다.
