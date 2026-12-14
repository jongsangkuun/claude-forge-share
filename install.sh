#!/bin/bash
# Claude Code 글로벌 설정 설치.
# ~/.claude 의 rules, hooks, cc-chips-custom, settings.json 을 이 저장소로 가는 링크로 바꾼다.
# 그 밖의 ~/.claude 내용(대화 기록, 프로젝트 메모리, 직접 만든 스킬·명령)은 건드리지 않는다.
#
# 사용법: ./install.sh [--links-only]
#   --links-only  링크만 만들고 플러그인·MCP 설치는 묻지 않는다.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
CLAUDE_DIR="$HOME/.claude"
ITEMS=(rules hooks cc-chips-custom settings.json)
LINKS_ONLY=false

for arg in "$@"; do
    case "$arg" in
        --links-only) LINKS_ONLY=true ;;
        *) echo "알 수 없는 옵션: $arg" >&2; exit 2 ;;
    esac
done

check_deps() {
    local missing=()
    for cmd in git python3 jq; do
        command -v "$cmd" >/dev/null || missing+=("$cmd")
    done
    if [ ${#missing[@]} -gt 0 ]; then
        echo "먼저 설치해야 합니다: ${missing[*]}" >&2
        echo "  hooks 는 python3, 상태줄은 jq 를 씁니다." >&2
        exit 1
    fi
}

# 이미 있는 항목은 지우지 않고 ~/.claude/backups 로 옮긴 뒤 링크를 건다.
link_items() {
    local backup_dir
    backup_dir="$CLAUDE_DIR/backups/claude-forge-share-$(date +%Y%m%d_%H%M%S)"
    mkdir -p "$CLAUDE_DIR"

    for item in "${ITEMS[@]}"; do
        local src="$REPO_DIR/$item" dst="$CLAUDE_DIR/$item"
        if [ ! -e "$src" ]; then
            echo "저장소에 $item 이 없습니다: $src" >&2
            exit 1
        fi
        if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
            echo "  그대로 둠: $item"
            continue
        fi
        if [ -e "$dst" ] || [ -L "$dst" ]; then
            mkdir -p "$backup_dir"
            mv "$dst" "$backup_dir/$item"
            echo "  백업: $item → $backup_dir/$item"
        fi
        ln -s "$src" "$dst"
        echo "  연결: $item"
    done
}

# 링크가 살아 있고, settings.json 이 가리키는 훅 스크립트가 모두 실행 가능한지 본다.
verify() {
    local errors=0
    for item in "${ITEMS[@]}"; do
        if [ ! -e "$CLAUDE_DIR/$item" ]; then
            echo "  실패: $item 링크가 깨졌습니다" >&2
            errors=$((errors + 1))
        fi
    done

    local commands
    if ! commands=$(jq -r '[.hooks[][].hooks[].command, .statusLine.command] | unique | .[]' "$CLAUDE_DIR/settings.json"); then
        echo "  실패: settings.json 을 읽지 못했습니다" >&2
        return 1
    fi
    while IFS= read -r cmd; do
        local path="${cmd/#\~/$HOME}"
        if [ ! -x "$path" ]; then
            echo "  실패: 실행할 수 없는 스크립트 $cmd" >&2
            errors=$((errors + 1))
        fi
    done <<< "$commands"

    [ "$errors" -eq 0 ]
}

ask() {
    local reply
    read -r -p "$1 (y/n) " reply || reply=n
    [[ "$reply" =~ ^[Yy]$ ]]
}

install_plugins() {
    echo ""
    if ! ask "플러그인(superpowers, andrej-karpathy-skills)을 설치할까요?"; then
        echo "  건너뜀. 나중에 SETUP.ko.md 의 /plugin 명령으로 설치할 수 있습니다."
        return 0
    fi
    claude plugin marketplace add obra/superpowers-marketplace || echo "  실패: superpowers 마켓플레이스 등록" >&2
    claude plugin install superpowers@superpowers-marketplace || echo "  실패: superpowers 설치" >&2
    claude plugin marketplace add forrestchang/andrej-karpathy-skills || echo "  실패: karpathy 마켓플레이스 등록" >&2
    claude plugin install andrej-karpathy-skills@karpathy-skills || echo "  실패: andrej-karpathy-skills 설치" >&2
}

# rules/interaction.md 가 WebFetch 대신 쓰라고 하는 서버들.
install_mcp() {
    echo ""
    if ! ask "MCP 서버(context7, jina-reader, fetch)를 등록할까요?"; then
        echo "  건너뜀. 등록하지 않으면 웹 페이지를 읽을 수단이 WebSearch 뿐입니다."
        return 0
    fi
    if command -v npx >/dev/null; then
        claude mcp add -s user context7 -- npx -y @upstash/context7-mcp@latest || echo "  실패: context7 (이미 있으면 무시)" >&2
        claude mcp add -s user jina-reader -- npx -y jina-mcp-tools || echo "  실패: jina-reader (이미 있으면 무시)" >&2
    else
        echo "  npx 가 없어 context7, jina-reader 를 건너뜁니다 (node 설치 필요)." >&2
    fi
    if command -v uvx >/dev/null; then
        claude mcp add -s user fetch -- uvx mcp-server-fetch || echo "  실패: fetch (이미 있으면 무시)" >&2
    else
        echo "  uvx 가 없어 fetch 를 건너뜁니다 (uv 설치 필요)." >&2
    fi
}

main() {
    check_deps
    echo "설정을 연결합니다: $REPO_DIR → $CLAUDE_DIR"
    link_items

    if ! verify; then
        echo "설치를 끝내지 못했습니다." >&2
        exit 1
    fi
    echo "연결 확인 완료."

    if [ "$LINKS_ONLY" = true ]; then
        return 0
    fi
    if ! command -v claude >/dev/null; then
        echo ""
        echo "claude 명령이 없어 플러그인·MCP 설치를 건너뜁니다. Claude Code 설치 후 SETUP.ko.md 를 따라 주세요."
        return 0
    fi
    install_plugins
    install_mcp
    echo ""
    echo "끝났습니다. 새 터미널에서 claude 를 실행하세요."
}

main
