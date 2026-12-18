#!/bin/bash
# codex 에 PR 리뷰 요청 - PostToolUse Hook (Bash)
# gh pr create 가 성공해 PR 주소가 출력되면, codex pane 에 그 PR 의 리뷰를 요청하고
# Claude Code 에는 "리뷰를 기다렸다가 읽고 반영하라"는 지시를 additionalContext 로 넣는다.
#
# Hook trigger: PostToolUse (matcher: Bash)
# 사용법: codex-review-request.sh                    (훅: stdin 의 JSON 을 읽음)
#         codex-review-request.sh <PR 주소|PR 번호>  (손으로 다시 요청할 때)
# CODEX_REVIEW_DRY_RUN=1 이면 codex 에 보내지 않고 보낼 문장만 stderr 에 찍는다.

set -u

HOOK_DIR="$(cd "$(dirname "$0")" && pwd)"
HC="${HC_BIN:-$(command -v herdr-core 2>/dev/null || echo "$HOME/.local/bin/herdr-core")}"
SELF="${HC_TERMINAL_ID:-}"
PR_URL_RE='https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/pull/[0-9]+'

command -v jq >/dev/null 2>&1 || exit 0

MANUAL=0
[ $# -ge 1 ] && MANUAL=1

# 손으로 실행했을 때는 실패 이유를 알리고 1 로 끝낸다. 훅일 때는 조용히 0 으로 끝낸다.
skip() {
    [ "$MANUAL" = 1 ] || exit 0
    printf '[codex-review] %s\n' "$1" >&2
    exit 1
}

emit() {
    jq -n --arg c "$1" '{
        hookSpecificOutput: { hookEventName: "PostToolUse", additionalContext: $c }
    }'
}

if [ "$MANUAL" = 1 ]; then
    case "$1" in
        # 브라우저에서 복사한 .../pull/1/files, .../pull/1#... 도 PR 주소 부분만 쓴다
        https://*) url=$(grep -Eo "^$PR_URL_RE" <<<"$1") ;;
        *[!0-9]* | "") url="" ;;
        *) url=$(gh pr view "$1" --json url -q .url 2>/dev/null) ;;
    esac
    grep -Eqx "$PR_URL_RE" <<<"${url:-}" || skip "PR 주소나 번호가 아니거나 PR 을 찾지 못했습니다: $1"
else
    input=$(cat)
    command=$(jq -r '.tool_input.command // ""' <<<"$input" 2>/dev/null)
    grep -Eq '(^|[^[:alnum:]_-])gh[[:space:]]+pr[[:space:]]+create' <<<"$command" || exit 0
    # gh 는 PR 을 만들면 주소만 한 줄로 stdout 에 찍는다. 뒤에 다른 명령의 출력이 붙을 수 있으므로
    # 마지막 줄이 아니라 "주소만 있는 줄"을 찾는다. (문장 속에 섞인 주소는 건너뜀)
    urls=$(jq -r '.tool_response | if type == "object" then (.stdout // "") else tostring end' <<<"$input" 2>/dev/null \
        | sed -e 's/[[:space:]]*$//' | grep -Ex "$PR_URL_RE" | sort -u)
    [ -n "$urls" ] || exit 0
    # 셸 인용·구분자를 해석해 gh pr create 자체의 옵션만 본다. --help·--web 는 PR 을 만들지 않으므로
    # 같은 명령의 다른 출력에 섞인 주소로 요청하지 않도록 건너뛴다. (0: 요청, 1: 건너뜀, 2: 해석 못 함)
    python3 - "$command" <<'PY'
import re, shlex, sys
# 줄 연속(\ + 줄바꿈)은 한 명령이다. 남은 줄바꿈은 따옴표 밖이면 명령을 끝낸다.
SEPARATORS = "();<>|&\n"
try:
    lexer = shlex.shlex(sys.argv[1].replace("\\\n", " "), posix=True, punctuation_chars=SEPARATORS)
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    tokens = list(lexer)
except ValueError:
    sys.exit(2)
segments = [[]]
for token in tokens:
    if token and all(c in SEPARATORS for c in token):
        segments.append([])
    else:
        segments[-1].append(token)
found = False
for seg in segments:
    i = 0
    while i < len(seg) and re.match(r"[A-Za-z_][A-Za-z0-9_]*=", seg[i]):
        i += 1
    if len(seg) >= i + 3 and seg[i].rsplit("/", 1)[-1] == "gh" and seg[i + 1:i + 3] == ["pr", "create"]:
        found = True
        if any(a in ("-h", "--help", "-w", "--web") or a.startswith(("--help=", "--web=")) for a in seg[i + 3:]):
            sys.exit(1)
sys.exit(0 if found else 1)
PY
    case $? in
        0) ;;
        2) emit "gh pr create 명령을 해석하지 못해 codex 리뷰를 요청하지 않았다. 새 PR 이 만들어졌다면 ~/.claude/hooks/codex-review-request.sh <PR 주소> 를 실행한다."
           exit 0 ;;
        *) exit 0 ;;
    esac
    # 서로 다른 PR 주소가 여럿이면 어느 것이 새 PR 인지 알 수 없다. 조용히 넘기지 않고 알린다.
    if [ "$(grep -c . <<<"$urls")" -gt 1 ]; then
        emit "gh pr create 출력에 PR 주소가 여러 개라 codex 리뷰를 요청하지 않았다. 새로 만든 PR 마다 ~/.claude/hooks/codex-review-request.sh <PR 주소> 를 실행한다."
        exit 0
    fi
    url=$urls
fi
[ -n "${url:-}" ] || exit 0

[ -n "$SELF" ] || skip "herdr 터미널 안이 아닙니다 (HC_TERMINAL_ID 없음)."
[ -x "$HC" ] || skip "herdr-core 를 찾지 못했습니다: $HC"

reviewer=$("$HOOK_DIR/codex-review-pane.sh" --id </dev/null 2>/dev/null | tail -1)
if [ -z "$reviewer" ]; then
    emit "codex 리뷰 pane 을 찾거나 만들지 못해 $url 리뷰를 요청하지 못했다. 사용자에게 이 사실을 알린다."
    exit 0
fi

# 프로젝트에 자체 리뷰 지침이 있으면 그것을 쓴다
prompt_file="$HOOK_DIR/codex-review-prompt.md"
project_prompt="${CLAUDE_PROJECT_DIR:-$PWD}/.claude/codex-review-prompt.md"
[ -f "$project_prompt" ] && prompt_file="$project_prompt"

message="PR $url 을 리뷰해 주세요. 먼저 $prompt_file 을 읽고 그 절차와 댓글 작성 규칙을 그대로 따릅니다. 코드는 고치지 않습니다. 리뷰를 올린 뒤 반드시 이 명령을 실행합니다: $HC send $SELF \"PR $url 리뷰 완료\""

if [ "${CODEX_REVIEW_DRY_RUN:-0}" = "1" ]; then
    printf '[codex-review] %s 에 보낼 문장: %s\n' "$reviewer" "$message" >&2
elif ! "$HC" send "$reviewer" "$message" >/dev/null 2>&1; then
    emit "codex($reviewer) 에 $url 리뷰 요청을 보내지 못했다. $HC read $reviewer 로 화면을 확인하고 사용자에게 알린다."
    exit 0
fi

repo_path=$(sed -E 's#https://github\.com/([^/]+/[^/]+)/pull/([0-9]+)#repos/\1/pulls/\2#' <<<"$url")

emit "codex($reviewer) 에 $url 리뷰를 요청했다. 이어서 할 일:
1. $HC wait $reviewer 로 리뷰가 끝나기를 기다린다. 한 번의 도구 호출에 wait 하나만 쓰고, timeout 은 실패가 아니라 중간 확인이므로 새 호출로 다시 기다린다. sleep·반복문으로 기다리지 않는다.
   status 가 blocked 로 돌아오면 codex 가 명령 실행 허락을 기다리는 것이다. $HC read $reviewer 로 무엇을 묻는지 보고, 대신 승인하지 말고 사용자에게 codex pane 에서 승인해 달라고 알린다. 리뷰가 이미 올라갔는지는 2번으로 확인한다.
2. 끝나면 리뷰를 읽는다: gh pr view $url --comments, gh api $repo_path/reviews, gh api $repo_path/comments
3. 지적마다 실제 코드로 타당한지 확인한다. 타당한 것만 고치고, 검증한 뒤 커밋·push 한다.
4. 받아들이지 않은 지적은 이유와 함께 사용자에게 보고한다.
재리뷰는 자동으로 돌지 않는다. 필요하면 ~/.claude/hooks/codex-review-request.sh $url 을 실행한다."
exit 0
