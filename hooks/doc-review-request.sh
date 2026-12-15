#!/bin/bash
# agy 에 스펙·플랜 문서 리뷰 요청 (Claude Code 가 직접 실행)
# 요청할 때마다 agy pane 을 새로 띄워 받은 문서(스펙과 플랜)를 한 번에 리뷰하게 한다. 대화를 이어 쓰면
# 컨텍스트가 쌓여 한도를 몇 배로 쓰기 때문이다. agy 는 결과를 파일로 쓰고 끝났음을 알린다.
#
# 사용법: doc-review-request.sh <문서 경로>...   리뷰 요청. 이어서 할 일을 stdout 에 찍는다
#         doc-review-request.sh --finish         리뷰를 읽은 뒤: 쓴 한도를 기록하고 agy pane 을 닫는다
# DOC_REVIEW_DRY_RUN=1 이면 pane 을 띄우지 않고 보낼 문장만 찍는다.

set -u

HOOK_DIR="$(cd "$(dirname "$0")" && pwd)"
HC="${HC_BIN:-$(command -v herdr-core 2>/dev/null || echo "$HOME/.local/bin/herdr-core")}"
APP="${HERDR_APP_BIN:-$(command -v herdr-app 2>/dev/null || echo "$HOME/.local/bin/herdr-app")}"
STATE_DIR="${DOC_REVIEW_STATE_DIR:-$HOME/.claude/doc-review}"
SELF="${HC_TERMINAL_ID:-}"

die() {
    printf '[doc-review] %s\n' "$1" >&2
    exit 1
}

command -v jq >/dev/null 2>&1 || die "jq 가 없습니다."
[ -n "$SELF" ] || die "herdr 터미널 안이 아닙니다 (HC_TERMINAL_ID 없음)."
[ -x "$HC" ] && [ -x "$APP" ] || die "herdr-core·herdr-app 을 찾지 못했습니다."
command -v agy >/dev/null 2>&1 || die "agy 가 없습니다."

STATE_FILE="$STATE_DIR/$SELF.json"

# Gemini 주간·5시간 한도의 남은 비율을 "주간 5시간" 으로 찍는다. 못 읽으면 빈 줄.
quota() {
    agy usage --json 2>/dev/null | jq -r '
        [.command.data.groups[]?.buckets[]? | select(.id == "gemini-weekly" or .id == "gemini-5h")]
        | (map(select(.id == "gemini-weekly"))[0].remaining_fraction // empty) as $w
        | (map(select(.id == "gemini-5h"))[0].remaining_fraction // empty) as $h
        | "\($w) \($h)"' 2>/dev/null
}

pane_of() {
    "$APP" ls 2>/dev/null \
        | jq -r --arg t "$1" '.spaces[]?.tabs[]?.terminals[]? | select(.terminal == $t) | .pane' 2>/dev/null \
        | head -1
}

status_of() {
    "$APP" ls 2>/dev/null \
        | jq -r --arg t "$1" '.spaces[]?.tabs[]?.terminals[]? | select(.terminal == $t) | .status // ""' 2>/dev/null \
        | head -1
}

close_reviewer() {
    local terminal="$1" pane
    [ -n "$terminal" ] || return 0
    pane=$(pane_of "$terminal")
    "$HC" kill "$terminal" >/dev/null 2>&1 || true
    [ -n "$pane" ] && "$APP" do pane.close --pane "$pane" >/dev/null 2>&1
    return 0
}

finish() {
    [ -f "$STATE_FILE" ] || die "끝낼 문서 리뷰가 없습니다."
    local terminal doc before_w before_h after after_w after_h
    terminal=$(jq -r '.terminal // ""' "$STATE_FILE")
    doc=$(jq -r '.doc // ""' "$STATE_FILE")
    before_w=$(jq -r '.weekly // ""' "$STATE_FILE")
    before_h=$(jq -r '.five_hour // ""' "$STATE_FILE")
    after=$(quota)
    after_w=${after%% *}
    after_h=${after##* }
    if [ -n "$before_w" ] && [ -n "$after_w" ]; then
        # 한도가 그사이 초기화됐으면 음수가 나온다. 그대로 적어 둔다.
        used=$(jq -n --argjson bw "$before_w" --argjson aw "$after_w" --argjson bh "${before_h:-0}" --argjson ah "${after_h:-0}" \
            '"주간 \((($bw - $aw) * 1000 | round) / 10)%p, 5시간 \((($bh - $ah) * 1000 | round) / 10)%p"')
        used=${used//\"/}
        printf '%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M')" "$doc" "$used" >> "$STATE_DIR/usage.log"
        printf '[doc-review] 이번 리뷰가 쓴 Gemini 한도: %s (다른 agy 작업이 같이 돌았으면 섞여 있음). 기록: %s\n' "$used" "$STATE_DIR/usage.log"
    else
        printf '[doc-review] 한도를 읽지 못해 사용량을 기록하지 않았습니다.\n'
    fi
    close_reviewer "$terminal"
    rm -f "$STATE_FILE"
    exit 0
}

[ $# -ge 1 ] || die "사용법: doc-review-request.sh <문서 경로>... | --finish"
[ "$1" = "--finish" ] && finish

docs=""
for arg in "$@"; do
    [ -f "$arg" ] || die "문서를 찾지 못했습니다: $arg"
    doc="$(cd "$(dirname "$arg")" && pwd)/$(basename "$arg")"
    docs="${docs:+$docs, }$doc"
done

# 결과 파일은 여러 문서라도 하나다. 마지막 문서(보통 플랜)의 이름을 쓴다:
# 문서 폴더 옆의 reviews/<문서 이름>.review.md, 이미 있으면 -2, -3 ...
reviews_dir="$(dirname "$(dirname "$doc")")/reviews"
base="$(basename "$doc" .md)"
out="$reviews_dir/$base.review.md"
n=2
while [ -e "$out" ]; do
    out="$reviews_dir/$base.review-$n.md"
    n=$((n + 1))
done

# 프로젝트에 자체 리뷰 지침이 있으면 그것을 쓴다
prompt_file="$HOOK_DIR/doc-review-prompt.md"
project_prompt="${CLAUDE_PROJECT_DIR:-$PWD}/.claude/doc-review-prompt.md"
[ -f "$project_prompt" ] && prompt_file="$project_prompt"

# 보안·사이드 이펙트 리뷰 스킬: 프로젝트 것이 있으면 그것을, 없으면 이 저장소 것을 쓴다.
# hooks 는 ~/.claude 에서 링크로 이어지므로 실제 위치를 기준으로 찾는다.
skill_name="security-side-effect-review"
skill_file="$(cd -P "$HOOK_DIR/.." && pwd)/skills/$skill_name/SKILL.md"
project_skill="${CLAUDE_PROJECT_DIR:-$PWD}/.agents/skills/$skill_name/SKILL.md"
[ -f "$project_skill" ] && skill_file="$project_skill"
[ -f "$skill_file" ] || die "리뷰 스킬을 찾지 못했습니다: $skill_file"

message="다음 문서를 리뷰해 주세요: $docs. 여러 개면 함께 읽고 서로 어긋나는 곳도 봅니다. 먼저 $prompt_file 을 읽고 그 절차와 형식을 그대로 따릅니다. 이어서 $skill_file 도 읽고, 그 스킬의 보안 확인·사이드 이펙트 확인 표를 결과 파일에 빠짐없이 채웁니다. 문서와 코드는 고치지 않습니다. 리뷰 결과는 $out 파일로 씁니다. 다 쓴 뒤 반드시 이 명령을 실행합니다: $HC send $SELF \"문서 리뷰 완료: $out\""

if [ "${DOC_REVIEW_DRY_RUN:-0}" = "1" ]; then
    printf '[doc-review] agy 에 보낼 문장: %s\n' "$message"
    exit 0
fi

# 지난 리뷰의 agy pane 이 남아 있으면 닫는다 (--finish 를 건너뛴 경우). 아직 리뷰 중이면 끊지 않는다.
if [ -f "$STATE_FILE" ]; then
    previous=$(jq -r '.terminal // ""' "$STATE_FILE" 2>/dev/null)
    if [ -n "$previous" ] && [ "$(status_of "$previous")" = "working" ]; then
        die "agy($previous) 가 $(jq -r '.doc // ""' "$STATE_FILE") 를 아직 리뷰하고 있습니다. 끝난 뒤 --finish 를 실행하고 다시 요청하세요."
    fi
    close_reviewer "$previous"
    rm -f "$STATE_FILE"
fi

# 상태를 적을 수 없으면 --finish 가 pane 을 찾지 못하므로 띄우기 전에 확인한다
mkdir -p "$STATE_DIR" 2>/dev/null && [ -w "$STATE_DIR" ] || die "상태 폴더를 쓸 수 없습니다: $STATE_DIR"

# codex 리뷰 pane 이 떠 있으면 그 아래에, 없으면 Claude Code pane 오른쪽에 띄운다
direction=right
pane=$(pane_of "$SELF")
codex_terminal=$(cat "${CODEX_REVIEW_STATE_DIR:-$HOME/.claude/codex-review}/$SELF" 2>/dev/null)
if [ -n "$codex_terminal" ]; then
    codex_pane=$(pane_of "$codex_terminal")
    if [ -n "$codex_pane" ]; then
        pane="$codex_pane"
        direction=down
    fi
fi
[ -n "$pane" ] || die "창에 보이지 않는 터미널이라 agy pane 을 띄우지 못했습니다."

before=$(quota)
reviewer=$("$APP" do pane.split --direction "$direction" --pane "$pane" --argv '["agy"]' 2>/dev/null \
    | jq -r '.terminal // empty' 2>/dev/null)
[ -n "$reviewer" ] || die "agy pane 을 만들지 못했습니다."

if ! { mkdir -p "$reviews_dir" && jq -n --arg t "$reviewer" --arg d "$docs" --arg w "${before%% *}" --arg h "${before##* }" \
    '{terminal: $t, doc: $d, weekly: $w, five_hour: $h}' > "$STATE_FILE"; } 2>/dev/null; then
    close_reviewer "$reviewer"
    die "상태 파일이나 결과 폴더를 만들지 못해 리뷰를 요청하지 않았습니다: $STATE_FILE, $reviews_dir"
fi

# 입력 포커스를 Claude Code pane 으로 되돌리고, agy 가 첫 메시지를 받을 수 있을 때까지 기다린다
"$APP" do pane.focus --terminal "$SELF" >/dev/null 2>&1 || true
"$HC" wait "$reviewer" --timeout 30 >/dev/null 2>&1 || true

"$HC" send "$reviewer" "$message" >/dev/null 2>&1 \
    || die "agy($reviewer) 에 리뷰 요청을 보내지 못했습니다. $HC read $reviewer 로 화면을 확인하세요."

cat <<EOF
agy($reviewer) 에 리뷰를 요청했다: $docs. 결과는 파일 하나로 온다. 이어서 할 일:
1. $HC wait $reviewer 로 리뷰가 끝나기를 기다린다. 한 번의 도구 호출에 wait 하나만 쓰고, timeout 은 실패가 아니라 중간 확인이므로 새 호출로 다시 기다린다. sleep·반복문으로 기다리지 않는다.
   status 가 blocked 로 돌아오면 agy 가 허락을 기다리는 것이다. $HC read $reviewer 로 무엇을 묻는지 보고, 대신 승인하지 말고 사용자에게 agy pane 에서 승인해 달라고 알린다.
2. 끝나면 $out 을 읽는다.
3. 지적마다 문서와 실제 코드로 타당한지 확인한다. 타당한 것만 문서에 반영한다.
4. $HOOK_DIR/doc-review-request.sh --finish 를 실행해 쓴 한도를 기록하고 agy pane 을 닫는다.
5. 플랜 머리의 "구현 전에 agy 리뷰" 줄을 "agy 리뷰 반영: $out" 으로 바꾼다.
6. 구현 명령을 받아 돌린 리뷰면 이어서 구현한다. 설계 방향이나 범위가 바뀌는 지적이 있을 때만 구현 전에 사용자에게 묻는다.
7. 반영한 지적과 받아들이지 않은 지적(이유 포함)을 사용자에게 보고한다.
재리뷰는 자동으로 돌지 않는다. 필요하면 같은 명령을 다시 실행한다.
EOF
exit 0
