#!/bin/bash
# codex 리뷰 pane 준비 - SessionStart Hook
# Claude Code 가 도는 herdr pane 오른쪽에 codex(Codex CLI) pane 을 하나 띄운다.
# 이미 살아 있는 codex pane 이 있으면 다시 만들지 않는다.
#
# Hook trigger: SessionStart
# 사용법: codex-review-pane.sh        (훅: 결과를 additionalContext 로 출력)
#         codex-review-pane.sh --id   (스크립트용: codex 터미널 ID 만 출력, 새로 만들었으면 준비될 때까지 대기)
# herdr 밖이거나 codex·jq 가 없으면 아무것도 하지 않고 0 으로 끝난다.

set -u

MODE="${1:-hook}"
HC="${HC_BIN:-$(command -v herdr-core 2>/dev/null || echo "$HOME/.local/bin/herdr-core")}"
APP="${HERDR_APP_BIN:-$(command -v herdr-app 2>/dev/null || echo "$HOME/.local/bin/herdr-app")}"
STATE_DIR="${CODEX_REVIEW_STATE_DIR:-$HOME/.claude/codex-review}"
SELF="${HC_TERMINAL_ID:-}"

# 훅으로 불리면 stdin 의 JSON 을 비운다 (쓰지 않음)
[ -t 0 ] || cat >/dev/null

[ -n "$SELF" ] || exit 0
[ -x "$HC" ] && [ -x "$APP" ] || exit 0
command -v codex >/dev/null 2>&1 || exit 0
command -v jq >/dev/null 2>&1 || exit 0

STATE_FILE="$STATE_DIR/$SELF"
CWD_FILE="$STATE_DIR/$SELF.cwd"
PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$PWD}"

is_live_codex() {
    "$HC" get "$1" --json 2>/dev/null \
        | jq -e '.state == "live" and ((.argv[0] // "") | test("(^|/)codex$"))' >/dev/null 2>&1
}

report() {
    local terminal="$1"
    if [ "$MODE" = "--id" ]; then
        printf '%s\n' "$terminal"
        return
    fi
    jq -n --arg t "$terminal" '{
        hookSpecificOutput: {
            hookEventName: "SessionStart",
            additionalContext: ("codex 리뷰 pane 이 herdr 터미널 " + $t + " 에 떠 있다. gh pr create 가 성공하면 훅이 그 PR 의 리뷰를 codex 에 자동으로 요청한다.")
        }
    }'
}

if [ -f "$STATE_FILE" ]; then
    existing=$(cat "$STATE_FILE" 2>/dev/null)
    saved_dir=$(cat "$CWD_FILE" 2>/dev/null)
    # 같은 프로젝트에서 띄운 pane 이 아직 살아 있을 때만 다시 쓴다. 같은 herdr 터미널에서
    # 프로젝트를 바꿔 새 세션을 열면, 옛 작업 경로·대화가 남은 codex 로 리뷰가 가지 않도록 새로 띄운다.
    if [ -n "$existing" ] && [ "$saved_dir" = "$PROJECT_DIR" ] && is_live_codex "$existing"; then
        report "$existing"
        exit 0
    fi
fi

pane=$("$APP" ls 2>/dev/null \
    | jq -r --arg t "$SELF" '.spaces[]?.tabs[]?.terminals[]? | select(.terminal == $t) | .pane' 2>/dev/null \
    | head -1)
# 창에 보이지 않는 터미널(백그라운드 실행)이면 pane 을 만들지 않는다
[ -n "$pane" ] || exit 0

# 승인 요청은 자동 검토로 넘기고(--approve-for-me), 작업 폴더는 이 프로젝트로 고정한다
argv=$(jq -cn --arg d "$PROJECT_DIR" '["codex", "--approve-for-me", "--cd", $d]')
created=$("$APP" do pane.split --direction right --pane "$pane" --argv "$argv" 2>/dev/null \
    | jq -r '.terminal // empty' 2>/dev/null)
[ -n "$created" ] || exit 0

mkdir -p "$STATE_DIR" && printf '%s\n' "$created" > "$STATE_FILE"
printf '%s\n' "$PROJECT_DIR" > "$CWD_FILE"
# 입력 포커스를 Claude Code pane 으로 되돌린다
"$APP" do pane.focus --terminal "$SELF" >/dev/null 2>&1 || true

if [ "$MODE" = "--id" ]; then
    # 막 띄운 codex 가 첫 메시지를 받을 수 있을 때까지 기다린다
    "$HC" wait "$created" --timeout 30 >/dev/null 2>&1 || true
fi

report "$created"
exit 0
