# 설치 안내

Claude Code 글로벌 설정 묶음입니다. [sangrokjung/claude-forge](https://github.com/sangrokjung/claude-forge) v2.2.0 에서 실제로 쓰는 부분만 남겼습니다.

| 구성 | 내용 |
|------|------|
| `rules/` | 항상 적용되는 규칙 8개 — 결론 먼저, 비유로 설명, 검증 후 완료 보고, 날짜 계산, 커밋 규칙, 보안, 테스트, 코딩 스타일 |
| `settings.json` | 권한, 훅 연결, 플러그인 활성화, 기본 모델·테마·상태줄 |
| `hooks/` | 출력의 비밀값 가리기, 위험한 Bash 명령 차단, MCP 호출 기록·속도 제한, 코드 수정 후 품질 알림 |
| `cc-chips-custom/` | 상태줄 |
| 플러그인 | superpowers, andrej-karpathy-skills (설치 중에 받음) |

## 준비물

- Claude Code, `git`, `python3`, `jq`
- MCP 서버를 쓰려면 `node`(npx), `uv`(uvx)
- macOS 또는 Linux. Windows 는 WSL 에서 설치합니다.
- 상태줄 아이콘은 Nerd Font 가 있어야 제대로 보입니다.

## 설치

```bash
# 1. 클론 — 설치 후에도 이 폴더를 지우면 안 됩니다 (~/.claude 가 이 폴더를 링크로 가리킵니다)
git clone https://github.com/jongsangkuun/claude-forge-share.git ~/claude-forge-share
cd ~/claude-forge-share

# 2. 설치
./install.sh
```

`install.sh` 가 하는 일:

1. `~/.claude` 의 `rules`, `hooks`, `cc-chips-custom`, `settings.json` 을 이 저장소로 가는 링크로 바꿉니다. 이미 있던 것은 지우지 않고 `~/.claude/backups/claude-forge-share-<날짜>/` 로 옮깁니다.
2. 대화 기록, 프로젝트 메모리, 직접 만든 스킬·명령 등 `~/.claude` 의 나머지는 건드리지 않습니다.
3. 플러그인 2개를 설치할지 묻습니다.
4. MCP 서버 3개(`context7`, `jina-reader`, `fetch`)를 등록할지 묻습니다.

링크만 만들려면 `./install.sh --links-only` 를 씁니다. 다시 실행해도 됩니다.

## 플러그인을 직접 설치할 때

Claude Code 안에서 실행합니다.

```
/plugin marketplace add obra/superpowers-marketplace
/plugin install superpowers@superpowers-marketplace
/plugin marketplace add forrestchang/andrej-karpathy-skills
/plugin install andrej-karpathy-skills@karpathy-skills
```

## 알아 둘 것

- **권한이 넓습니다.** `settings.json` 이 `Bash(*)`, `Write(*)`, `Edit(*)` 를 전부 허용합니다. 막는 것은 `WebFetch`, `sudo`, `chmod 777`, `/dev/*` 리다이렉트, `~/.ssh/` 쓰기뿐입니다. 불편하면 `permissions.allow` 를 줄입니다.
- **`WebFetch` 를 막아 두었습니다.** 규칙(`rules/interaction.md`)이 대신 `jina-reader`·`fetch` 를 쓰라고 합니다. MCP 서버를 등록하지 않으면 웹 페이지를 읽을 수단이 `WebSearch` 뿐입니다. `claude mcp list` 로 확인합니다.
- **모델·테마는 취향입니다.** `model`(`fable`), `theme`, `tui` 는 `/config` 로 바꿉니다. 바꾸면 이 저장소의 `settings.json` 이 수정됩니다.
- **커밋 규칙은 한국어 기준입니다.** `rules/git-workflow-v2.md` 에 있습니다. 저장소의 `CLAUDE.md` 에 다른 규칙이 있으면 그쪽이 우선합니다.
- **갱신:** `git pull` 로 받습니다.

## 되돌리기

```bash
cd ~/.claude && rm rules hooks cc-chips-custom settings.json
# 백업이 있었다면
mv backups/claude-forge-share-<날짜>/* .
```
