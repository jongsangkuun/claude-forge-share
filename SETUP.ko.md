# 설치 안내

Claude Code 글로벌 설정 묶음입니다. [sangrokjung/claude-forge](https://github.com/sangrokjung/claude-forge) v2.2.0 에서 실제로 쓰는 부분만 남겼습니다.

| 구성 | 내용 |
|------|------|
| `rules/` | 항상 적용되는 규칙 9개 — 결론 먼저, 비유로 설명, 검증 후 완료 보고, 날짜 계산, 커밋 규칙, 보안, 테스트, 코딩 스타일, 작업 환경 |
| `settings.json` | 권한, 훅 연결, 플러그인 활성화, 기본 모델·테마·상태줄 |
| `hooks/` | 출력의 비밀값 가리기, 위험한 Bash 명령 차단, MCP 도구 호출 기록·속도 제한, 코드 수정 후 품질 알림 |
| `cc-chips-custom/` | 상태줄 |
| 플러그인 | superpowers, andrej-karpathy-skills (설치 중에 받음) |
| 단독 스킬 | code-review-skill (설치 중에 받음) |

## 준비물

- Claude Code, `git`, `python3`, `jq`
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

1. `~/.claude` 의 `rules`, `hooks`, `cc-chips-custom` 을 이 저장소로 가는 링크로 바꿉니다. 이미 있던 것은 지우지 않고 `~/.claude/backups/claude-forge-share-<날짜>/` 로 옮깁니다.
2. 이 저장소의 `settings.json` 을 `~/.claude/settings.json` 에 합칩니다. 같은 키는 저장소 값으로 덮어쓰고, 그 컴퓨터에만 있는 키와 훅(터미널·에이전트 관리 앱이 써넣은 것)은 남깁니다. `~/.claude/hooks/` 를 가리키는 훅은 저장소 것으로 보고 저장소 내용으로 바꿉니다.
3. 대화 기록, 프로젝트 메모리, 직접 만든 스킬·명령 등 `~/.claude` 의 나머지는 건드리지 않습니다.
4. 스킬 1개와 플러그인 2개를 설치할지 묻습니다.

링크와 설정만 맞추려면 `./install.sh --links-only` 를 씁니다. 다시 실행해도 됩니다.

## 스킬이 오는 곳

| 종류 | 스킬 | 받는 방법 | 설치 위치 |
|------|------|-----------|-----------|
| 플러그인 | `superpowers:*` 14개 (기준 6.0.3), `andrej-karpathy-skills:*` 1개 (기준 1.0.0) | `install.sh` 가 마켓플레이스에서 설치 | `~/.claude/plugins/cache/` |
| 단독 스킬 | `code-review-skill` (커밋 `4850184`) | `install.sh` 가 정해 둔 커밋을 클론 | `~/.claude/skills/code-review-skill/` |
| 계정 동기화 | `anthropic-skills:*` (docx, pdf, xlsx 등) | 로그인하면 자동 | `~/.claude/skills/synced/` |
| 내장 | `code-review`, `simplify`, `init` 등 | Claude Code 에 포함 | 파일 없음 |

- 플러그인 설치 명령에는 버전 지정이 없습니다. 설치된 버전이 기준과 다르면 `install.sh` 가 알려 주기만 합니다. 기준을 올리려면 `install.sh` 의 `PLUGINS` 를 고칩니다.
- `code-review-skill` 을 올리려면 `install.sh` 의 `SKILL_COMMIT` 을 바꾸고 다시 실행합니다.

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
- **커밋 규칙은 한국어 기준입니다.** `rules/git-workflow-v2.md` 에 있습니다. 저장소의 `CLAUDE.md` 에 다른 규칙이 있으면 그쪽이 우선합니다.
- **갱신:** `git pull` 로 받습니다. `rules`, `hooks`, 상태줄은 바로 반영되고, `settings.json`·스킬·플러그인 기준이 바뀌었으면 `./install.sh` 를 다시 실행합니다.

## 되돌리기

```bash
cd ~/.claude && rm rules hooks cc-chips-custom
rm -rf skills/code-review-skill
# 백업이 있었다면 (settings.json 은 백업본으로 덮어씁니다)
mv -f backups/claude-forge-share-<날짜>/* .
```

`settings.json` 백업이 없으면 설치 전과 내용이 같았다는 뜻이니 그대로 둡니다.
