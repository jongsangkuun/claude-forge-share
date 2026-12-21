#!/bin/bash
# Claude Code 글로벌 설정 설치.
# ~/.claude 의 rules, hooks, cc-chips-custom 과 skills/ 아래 정해 둔 스킬을 이 저장소로 가는 링크로 바꾸고,
# settings.json 은 이 저장소 내용을 ~/.claude/settings.json 에 합친다.
# 기본 구성은 herdr 안에서 쓰는 Claude Code + Codex 다. agy(Antigravity CLI)는 --with-agy 로 켠다.
# Codex 폴더가 있으면 rules 를 한 파일로 묶어 AGENTS.md 로 내보내고, 같은 훅을 hooks.json 에 합친다.
# --with-agy 면 agy 에도 같은 훅을 합치고 rules 를 ~/.gemini/GEMINI.md 로 내보낸다.
# 전역 git 설정에 키 검사 훅을 등록해 모든 저장소의 커밋을 검사한다.
# 그 밖의 ~/.claude 내용(대화 기록, 프로젝트 메모리, 직접 만든 스킬·명령)은 건드리지 않는다.
#
# 사용법: ./install.sh [--with-agy] [--links-only | --remove-agent-hooks]
#   --with-agy    agy 훅과 GEMINI.md 도 연결한다. 빼고 다시 실행해도 이미 연결한 것은 그대로 둔다.
#   --links-only  링크와 설정만 맞추고 스킬·플러그인·gitleaks 는 받지 않는다.
#   --remove-agent-hooks  codex, agy 의 hooks.json 에서 이 저장소 훅만 지우고 끝낸다 (--with-agy 없이도 agy 포함).
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="$HOME/.claude"
BACKUP_DIR="$CLAUDE_DIR/backups/herdr-agent-kit-$(date +%Y%m%d_%H%M%S)"
LINK_ITEMS=(rules hooks cc-chips-custom)
# ~/.claude/skills 에 하나씩 연결할 이 저장소의 스킬.
# security-side-effect-review 는 agy 문서 리뷰 훅이 직접 읽으므로 연결하지 않는다.
LINK_SKILLS=(review-flow context7-mcp)
LINKS_ONLY=false
REMOVE_AGENT_HOOKS=false
WITH_AGY=false
BUNDLE_MARKER="<!-- herdr-agent-kit 가 rules/ 를 묶어 만든 파일 -->"

# 단독 스킬: 마켓플레이스에 없어 정해 둔 커밋을 그대로 받는다.
SKILL_NAME="code-review-skill"
SKILL_REPO="https://github.com/awesome-skills/code-review-skill.git"
SKILL_COMMIT="4850184dfd7765ea7b3c5c4e9b6cf8e0815ee7cb"

# 플러그인: "이름@마켓플레이스 마켓플레이스저장소 기대버전"
# 설치 명령에 버전 지정이 없어 고정은 못 하고, 다르면 알려 주기만 한다.
PLUGINS=(
    "superpowers@superpowers-marketplace obra/superpowers-marketplace 7.1.0"
    "andrej-karpathy-skills@karpathy-skills forrestchang/andrej-karpathy-skills 1.0.0"
)

# MCP 서버: 사용자 범위(-s user)로 등록한다. 이미 있으면 키·헤더를 지우지 않도록 건드리지 않는다.
CONTEXT7_MCP_URL="https://mcp.context7.com/mcp"
SERENA_MCP_ARGS=(start-mcp-server --context claude-code --project-from-cwd)

# 키 검사: 저장소마다 있는 훅을 가리지 않도록 core.hooksPath 대신 설정 기반 훅을 쓴다.
SECRET_HOOK="hook.claude-forge-secret-scan"
SECRET_HOOK_COMMAND='"$HOME/.claude/hooks/git-secret-scan.sh"'
SECRET_HOOK_MIN_GIT="2.54"

for arg in "$@"; do
    case "$arg" in
        --links-only) LINKS_ONLY=true ;;
        --with-agy) WITH_AGY=true ;;
        --remove-agent-hooks) REMOVE_AGENT_HOOKS=true ;;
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
        echo "  hooks 는 python3, 상태줄과 설정 병합은 jq 를 씁니다." >&2
        exit 1
    fi
}

# 기본 환경(herdr 안의 Claude Code + Codex)에 필요한 도구가 없으면 알리기만 한다.
# 없어도 규칙·훅 연결은 되지만 codex PR 리뷰(--with-agy 면 agy 문서 리뷰도)가 돌지 않는다.
# 훅(codex-review-pane.sh)과 같은 기준으로 찾는다: herdr 는 HC_BIN·HERDR_APP_BIN, PATH, ~/.local/bin 순서,
# codex·gh·agy 는 훅이 PATH 에서 부르므로 PATH 에서만.
check_base_tools() {
    local missing=() tool path
    for tool in herdr-core herdr-app; do
        path="$(command -v "$tool" 2>/dev/null || echo "$HOME/.local/bin/$tool")"
        [ "$tool" = herdr-core ] && path="${HC_BIN:-$path}"
        [ "$tool" = herdr-app ] && path="${HERDR_APP_BIN:-$path}"
        [ -x "$path" ] || missing+=("$tool")
    done
    local path_tools=(codex gh)
    [ "$WITH_AGY" = true ] && path_tools+=(agy)
    for tool in "${path_tools[@]}"; do
        command -v "$tool" >/dev/null || missing+=("$tool")
    done
    if [ ${#missing[@]} -gt 0 ]; then
        echo "  주의: 기본 환경 도구가 없습니다: ${missing[*]}" >&2
        echo "        규칙·훅 연결은 계속하지만, 설치 전에는 리뷰 파이프라인이 돌지 않습니다." >&2
    fi
}

# 이미 있는 항목은 지우지 않고 ~/.claude/backups 로 옮긴다.
backup_path() {
    local dst="$1" name="$2"
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        mkdir -p "$BACKUP_DIR"
        mv "$dst" "$BACKUP_DIR/$name"
        echo "  백업: $name → $BACKUP_DIR/$name"
    fi
}

link_items() {
    mkdir -p "$CLAUDE_DIR"

    for item in "${LINK_ITEMS[@]}"; do
        local src="$REPO_DIR/$item" dst="$CLAUDE_DIR/$item"
        if [ ! -e "$src" ]; then
            echo "저장소에 $item 이 없습니다: $src" >&2
            exit 1
        fi
        if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
            echo "  그대로 둠: $item"
            continue
        fi
        backup_path "$dst" "$item"
        ln -s "$src" "$dst"
        echo "  연결: $item"
    done
}

# 스킬은 폴더째 링크하면 직접 만든 스킬이 섞이므로 스킬마다 링크한다.
link_skills() {
    mkdir -p "$CLAUDE_DIR/skills"
    local name src dst
    for name in "${LINK_SKILLS[@]}"; do
        src="$REPO_DIR/skills/$name" dst="$CLAUDE_DIR/skills/$name"
        if [ ! -f "$src/SKILL.md" ]; then
            echo "저장소에 스킬 $name 이 없습니다: $src" >&2
            exit 1
        fi
        # skills 폴더째 저장소로 링크돼 있으면 dst 가 곧 원본이다. 백업하면 원본이 옮겨진다.
        if [ "$src" -ef "$dst" ]; then
            echo "  그대로 둠: skills/$name"
            continue
        fi
        backup_path "$dst" "skills-$name"
        ln -s "$src" "$dst"
        echo "  연결: skills/$name"
    done
}

# 저장소 설정을 기준으로 하되, 이 컴퓨터에만 있는 키와 훅은 남긴 결과를 출력한다.
# ~/.claude/hooks/ 를 가리키는 훅 묶음은 저장소 것으로 보고 저장소 내용으로 바꾼다.
merged_settings() {
    jq -n --slurpfile live "$1" --slurpfile repo "$REPO_DIR/settings.json" '
        def repo_owned: all(.hooks[]?; (.command // "") | startswith("~/.claude/hooks/"));
        ($live[0] // {}) as $l | $repo[0] as $r
        | (($l.hooks // {}) | map_values(map(select(repo_owned | not)))) as $local
        | ($l * $r)
        | .hooks = (
            reduce ((($r.hooks // {}) | keys) + ($local | keys) | unique | .[]) as $e ({};
                .[$e] = (($r.hooks[$e] // []) + ($local[$e] // [])))
            | with_entries(select(.value | length > 0)))
    '
}

same_json() {
    [ "$(jq -S . "$1")" = "$(jq -S . "$2")" ]
}

# 다른 도구(터미널, 에이전트 관리 앱)가 settings.json 을 다시 쓰면 링크가 끊어지므로
# 링크 대신 합친 결과를 일반 파일로 둔다.
merge_settings() {
    local dst="$CLAUDE_DIR/settings.json" live=/dev/null tmp
    [ -f "$dst" ] && live="$dst"

    tmp="$(mktemp "$CLAUDE_DIR/settings.json.XXXXXX")"
    if ! merged_settings "$live" > "$tmp"; then
        rm -f "$tmp"
        echo "  실패: settings.json 을 합치지 못했습니다 (JSON 형식을 확인하세요)" >&2
        exit 1
    fi
    if [ -f "$dst" ] && [ ! -L "$dst" ] && same_json "$dst" "$tmp"; then
        rm -f "$tmp"
        echo "  그대로 둠: settings.json"
        return 0
    fi
    backup_path "$dst" settings.json
    mv "$tmp" "$dst"
    chmod 644 "$dst"
    echo "  병합: settings.json"
}

# rules/*.md 를 한 파일로 묶어 출력한다. 맨 앞 YAML 머리말은 Claude Code 전용이라 뺀다.
rules_bundle() {
    local f
    echo "$BUNDLE_MARKER"
    echo "<!-- 직접 고치지 마세요. $REPO_DIR/rules 를 고친 뒤 ./install.sh 를 다시 실행합니다. -->"
    for f in "$REPO_DIR"/rules/*.md; do
        echo ""
        awk 'NR == 1 && $0 == "---" { skip = 1; next }
             skip && $0 == "---" { skip = 0; next }
             !skip' "$f"
    done
}

# Codex 와 agy(Gemini CLI 와 같은 파일) 는 rules 폴더가 아니라 전역 지침 파일 하나를 읽는다.
# 도구 폴더가 있을 때만 만들고, 이 스크립트가 만들지 않은 기존 파일은 백업한다.
export_rules() {
    local dir="$1" file="$2" dst="$1/$2" tool tmp
    tool="$(basename "$dir")"
    if [ ! -d "$dir" ]; then
        echo "  건너뜀: $file ($dir 없음)"
        return 0
    fi
    tmp="$(mktemp "$dir/$file.XXXXXX")"
    rules_bundle > "$tmp"
    if [ -f "$dst" ] && [ ! -L "$dst" ] && cmp -s "$dst" "$tmp"; then
        rm -f "$tmp"
        echo "  그대로 둠: $file"
        return 0
    fi
    if [ -L "$dst" ] || [ "$(head -n 1 "$dst" 2>/dev/null)" != "$BUNDLE_MARKER" ]; then
        backup_path "$dst" "${tool#.}-$file"
    fi
    mv "$tmp" "$dst"
    chmod 644 "$dst"
    echo "  내보냄: $dst"
}

# codex hooks.json: 이 저장소 훅(agent-hook.py) 명령만 새 내용으로 바꾸고, 같은 그룹에 있더라도 다른 훅은 남긴다.
# codex 는 훅 승인을 순서로 기억하므로 저장소 훅을 항상 뒤에 붙인다.
CODEX_HOOKS_FILTER='
    def ours: (.command // "") | contains("/.claude/hooks/agent-hook.py");
    def without_ours:
        if any(.hooks[]?; ours) then .hooks |= map(select(ours | not)) | select(.hooks | length > 0) else . end;
    ($live[0] // {}) as $l | (if $remove then {} else $repo[0].hooks end) as $r
    | (($l.hooks // {}) | map_values(map(without_ours))) as $local
    | $l | .hooks = (
        reduce ((($local | keys_unsorted) + ($r | keys_unsorted)) | unique | .[]) as $e ({};
            .[$e] = (($local[$e] // []) + ($r[$e] // [])))
        | with_entries(select(.value | length > 0)))
'
# agy hooks.json: 최상위 이름이 훅 묶음이라 이 저장소 묶음만 바꾼다.
# 이 저장소가 소유한 키 = 현재 템플릿 키 + 옛 이름(claude-forge-share). 설치·제거 모두에서
# 옛 키까지 먼저 지운 뒤, 설치면 현재 키를 다시 넣는다. 이름을 바꿔도 옛 묶음이 고아로 남지 않는다.
AGY_HOOKS_FILTER='
    ($live[0] // {}) as $l
    | (["claude-forge-share"] + ($repo[0] | keys)) as $owned
    | ($l | with_entries(select(.key as $k | $owned | index($k) | not))) as $cleaned
    | if $remove then $cleaned else $cleaned + $repo[0] end
'

merge_agent_hooks() {
    local tool="$1" dst="$2" filter="$3" live=/dev/null tmp
    if [ -f "$dst" ]; then
        live="$dst"
    elif [ "$REMOVE_AGENT_HOOKS" = true ]; then
        return 0
    fi
    mkdir -p "$(dirname "$dst")"
    tmp="$(mktemp "$dst.XXXXXX")"
    if ! jq -n --argjson remove "$REMOVE_AGENT_HOOKS" --slurpfile live "$live" \
        --slurpfile repo "$REPO_DIR/agent-hooks/$tool.json" "$filter" > "$tmp"; then
        rm -f "$tmp"
        echo "  실패: $dst 를 합치지 못했습니다 (JSON 형식을 확인하세요)" >&2
        exit 1
    fi
    if [ -f "$dst" ] && same_json "$dst" "$tmp"; then
        rm -f "$tmp"
        echo "  그대로 둠: $tool 훅"
        return 0
    fi
    backup_path "$dst" "$tool-hooks.json"
    mv "$tmp" "$dst"
    chmod 644 "$dst"
    echo "  병합: $tool 훅 → $dst"
    if [ "$tool" = codex ] && [ "$REMOVE_AGENT_HOOKS" = false ]; then
        echo "  할 일: codex 를 실행해 /hooks 에서 새 훅을 승인하세요. 승인 전에는 실행되지 않습니다."
    fi
}

install_agent_hooks() {
    local codex_dir="${CODEX_HOME:-$HOME/.codex}"
    if [ -d "$codex_dir" ]; then
        merge_agent_hooks codex "$codex_dir/hooks.json" "$CODEX_HOOKS_FILTER"
    else
        echo "  건너뜀: codex 훅 ($codex_dir 없음)"
    fi
    # 지울 때는 예전에 --with-agy 로 넣은 훅도 치우도록 플래그·agy 폴더와 상관없이 설정 파일을 본다.
    # 파일이 없으면 merge_agent_hooks 가 건너뛴다.
    if [ "$REMOVE_AGENT_HOOKS" = true ]; then
        merge_agent_hooks agy "$HOME/.gemini/config/hooks.json" "$AGY_HOOKS_FILTER"
    elif [ "$WITH_AGY" = false ]; then
        echo "  건너뜀: agy 훅 (쓰려면 ./install.sh --with-agy)"
    elif [ -d "$HOME/.gemini/antigravity-cli" ]; then
        merge_agent_hooks agy "$HOME/.gemini/config/hooks.json" "$AGY_HOOKS_FILTER"
    else
        echo "  건너뜀: agy 훅 ($HOME/.gemini/antigravity-cli 없음)"
    fi
}

# Codex 는 기본으로, agy 가 읽는 ~/.gemini/GEMINI.md 는 --with-agy 일 때만 내보낸다.
export_agent_rules() {
    export_rules "${CODEX_HOME:-$HOME/.codex}" AGENTS.md
    if [ "$WITH_AGY" = true ]; then
        export_rules "$HOME/.gemini" GEMINI.md
    else
        echo "  건너뜀: GEMINI.md (쓰려면 ./install.sh --with-agy)"
    fi
}

# 링크가 살아 있고, 저장소 설정이 빠짐없이 반영됐고, 저장소 훅 스크립트가 모두 실행 가능한지 본다.
verify() {
    local errors=0 expected name
    for item in "${LINK_ITEMS[@]}"; do
        if [ ! -e "$CLAUDE_DIR/$item" ]; then
            echo "  실패: $item 링크가 깨졌습니다" >&2
            errors=$((errors + 1))
        fi
    done
    for name in "${LINK_SKILLS[@]}"; do
        if [ ! -f "$CLAUDE_DIR/skills/$name/SKILL.md" ]; then
            echo "  실패: skills/$name 링크가 깨졌습니다" >&2
            errors=$((errors + 1))
        fi
    done

    if ! expected="$(merged_settings "$CLAUDE_DIR/settings.json" | jq -S .)" \
        || [ "$expected" != "$(jq -S . "$CLAUDE_DIR/settings.json")" ]; then
        echo "  실패: settings.json 에 저장소 설정이 반영되지 않았습니다" >&2
        errors=$((errors + 1))
    fi

    local commands
    if ! commands=$(jq -r '[.hooks[][].hooks[].command, .statusLine.command] | unique | .[]' "$REPO_DIR/settings.json"); then
        echo "  실패: 저장소의 settings.json 을 읽지 못했습니다" >&2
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

# 정해 둔 커밋만 받아 ~/.claude/skills 에 둔다. 다시 실행하면 그 커밋으로 맞춘다.
install_skill() {
    local dst="$CLAUDE_DIR/skills/$SKILL_NAME"
    if [ -e "$dst" ] && [ ! -d "$dst/.git" ]; then
        echo "  건너뜀: $dst 가 이미 있고 git 저장소가 아닙니다" >&2
        return 0
    fi
    if [ -d "$dst/.git" ] && [ "$(git -C "$dst" rev-parse HEAD 2>/dev/null)" = "$SKILL_COMMIT" ]; then
        echo "  그대로 둠: $SKILL_NAME (${SKILL_COMMIT:0:7})"
        return 0
    fi
    if [ ! -d "$dst/.git" ]; then
        mkdir -p "$dst"
        git -C "$dst" init -q
        git -C "$dst" remote add origin "$SKILL_REPO"
    fi
    if git -C "$dst" fetch -q --depth 1 origin "$SKILL_COMMIT" \
        && git -C "$dst" -c advice.detachedHead=false checkout -q FETCH_HEAD; then
        echo "  설치: $SKILL_NAME (${SKILL_COMMIT:0:7})"
    else
        echo "  실패: $SKILL_NAME 을 받지 못했습니다" >&2
    fi
}

git_supports_config_hooks() {
    local version major minor min_major min_minor
    version="$(git version | awk '{ print $3 }')"
    IFS=. read -r major minor _ <<< "$version"
    IFS=. read -r min_major min_minor <<< "$SECRET_HOOK_MIN_GIT"
    [ "$major" -gt "$min_major" ] || { [ "$major" -eq "$min_major" ] && [ "${minor%%[!0-9]*}" -ge "$min_minor" ]; }
}

install_gitleaks() {
    if command -v gitleaks >/dev/null; then
        echo "  확인: gitleaks $(gitleaks version)"
        return 0
    fi
    if [ "$LINKS_ONLY" = false ] && command -v brew >/dev/null && brew install gitleaks; then
        echo "  설치: gitleaks"
        return 0
    fi
    echo "  주의: gitleaks 가 없습니다. 설치할 때까지 모든 저장소의 커밋이 막힙니다." >&2
    echo "        설치: brew install gitleaks (그 밖의 방법: https://github.com/gitleaks/gitleaks#installing)" >&2
    return 1
}

# 임시 저장소에서 일반 파일은 커밋되고 가짜 키는 막히는지 본다.
verify_secret_scan() (
    tmp="$(mktemp -d)" || exit 1
    trap 'rm -rf "$tmp"' EXIT
    try_commit() {
        git -C "$tmp" add -A && git -C "$tmp" -c user.name=test -c user.email=test@example.com \
            -c commit.gpgsign=false commit -qm test 2>&1
    }
    git -C "$tmp" init -q || exit 1
    echo "hello" > "$tmp/clean.txt"
    try_commit >/dev/null || exit 1
    python3 -c '
import secrets, string
chars = string.ascii_letters + string.digits
print("token = ghp_" + "".join(secrets.choice(chars) for _ in range(36)))' > "$tmp/leak.txt"
    if out="$(try_commit)"; then
        exit 1
    fi
    [[ "$out" == *"RuleID"* ]]
)

# 모든 저장소의 커밋 전에 키 검사가 돌도록 전역 git 설정에 등록한다.
setup_secret_scan() {
    if ! git_supports_config_hooks; then
        echo "  주의: 키 검사가 적용되지 않았습니다. Git $SECRET_HOOK_MIN_GIT 이상이 필요합니다 (지금: $(git version))" >&2
        return 0
    fi
    git config --global --replace-all "$SECRET_HOOK.event" pre-commit
    git config --global --replace-all "$SECRET_HOOK.command" "$SECRET_HOOK_COMMAND"
    echo "  등록: 전역 git pre-commit 키 검사"

    install_gitleaks || return 0
    if ! verify_secret_scan; then
        echo "  실패: 키 검사가 제대로 동작하지 않습니다 (git hook list pre-commit 으로 확인하세요)" >&2
        return 1
    fi
    echo "  확인: 가짜 키 커밋이 막힙니다"
}

installed_plugin_version() {
    claude plugin list --json 2>/dev/null | jq -r --arg id "$1" '.[] | select(.id == $id) | .version' 2>/dev/null || true
}

install_plugins() {
    local entry id marketplace expected version
    for entry in "${PLUGINS[@]}"; do
        read -r id marketplace expected <<< "$entry"
        version="$(installed_plugin_version "$id")"
        if [ -z "$version" ]; then
            claude plugin marketplace add "$marketplace" || echo "  실패: $marketplace 마켓플레이스 등록" >&2
            claude plugin install "$id" || echo "  실패: $id 설치" >&2
            version="$(installed_plugin_version "$id")"
        fi
        if [ "$version" = "$expected" ]; then
            echo "  확인: $id $version"
        elif [ -n "$version" ]; then
            echo "  주의: $id 버전이 $version 입니다 (이 저장소 기준은 $expected)" >&2
        else
            echo "  주의: $id 설치 여부를 확인하지 못했습니다" >&2
        fi
    done
}

# 사용자 범위에 같은 이름이 없을 때만 등록한다.
# claude mcp get 은 프로젝트 범위 등록도 찾으므로 사용자 범위가 저장되는 설정 파일의 mcpServers 를 본다.
# CLAUDE_CONFIG_DIR 이 있으면 claude 도 그 안의 .claude.json 을 쓴다.
add_mcp_server() {
    local name="$1" config="${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json"
    shift
    if jq -e --arg n "$name" '.mcpServers[$n] != null' "$config" >/dev/null 2>&1; then
        echo "  그대로 둠: MCP $name"
    elif claude mcp add -s user "$name" "$@" >/dev/null; then
        echo "  등록: MCP $name"
    else
        echo "  실패: MCP $name 등록" >&2
    fi
}

install_mcp_servers() {
    add_mcp_server context7 --transport http "$CONTEXT7_MCP_URL"
    if command -v serena >/dev/null; then
        add_mcp_server serena -- serena "${SERENA_MCP_ARGS[@]}"
    else
        echo "  주의: serena 명령이 없어 serena MCP 등록을 건너뜁니다 (설치: https://github.com/oraios/serena)" >&2
    fi
}

install_extras() {
    echo ""
    if ! ask "스킬($SKILL_NAME), 플러그인(superpowers, andrej-karpathy-skills), MCP 서버(context7, serena)를 설치할까요?"; then
        echo "  건너뜀. 나중에 ./install.sh 를 다시 실행하거나 SETUP.ko.md 를 따라 설치할 수 있습니다."
        return 0
    fi
    install_skill
    if ! command -v claude >/dev/null; then
        echo "  claude 명령이 없어 플러그인·MCP 설치를 건너뜁니다. Claude Code 설치 후 다시 실행해 주세요."
        return 0
    fi
    install_plugins
    install_mcp_servers
}

main() {
    check_deps
    if [ "$REMOVE_AGENT_HOOKS" = true ]; then
        install_agent_hooks
        return 0
    fi
    check_base_tools
    echo "설정을 연결합니다: $REPO_DIR → $CLAUDE_DIR"
    link_items
    link_skills
    merge_settings
    export_agent_rules
    install_agent_hooks

    if ! verify; then
        echo "설치를 끝내지 못했습니다." >&2
        exit 1
    fi
    echo "연결 확인 완료."

    if ! setup_secret_scan; then
        echo "설치를 끝내지 못했습니다." >&2
        exit 1
    fi

    if [ "$LINKS_ONLY" = true ]; then
        return 0
    fi
    install_extras
    echo ""
    echo "끝났습니다. 새 터미널에서 claude 를 실행하세요."
}

# 테스트가 함수만 불러 쓸 수 있도록 직접 실행할 때만 main 을 돈다.
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    main "$@"
fi
