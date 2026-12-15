#!/bin/bash
# 스펙·플랜 문서 리뷰 안내 - PostToolUse Hook (Write)
# 스펙·플랜 경로에 문서가 쓰이면, Claude Code 에 "지금은 리뷰하지 말고, 구현 명령을 받으면
# 코드를 쓰기 전에 스펙과 플랜을 한 번에 리뷰하라"는 지시를 additionalContext 로 넣는다.
# 문서는 구현 전까지 계속 바뀌므로 쓸 때마다 리뷰하지 않는다. 리뷰 요청 자체는 하지 않는다.
#
# Hook trigger: PostToolUse (matcher: Write)
# DOC_REVIEW_SKIP=1 이면 아무것도 하지 않는다.
# DOC_REVIEW_PATH_RE 로 대상 경로 정규식을 바꿀 수 있다.

set -u

[ "${DOC_REVIEW_SKIP:-0}" = "1" ] && exit 0
command -v jq >/dev/null 2>&1 || exit 0
# 리뷰를 요청할 수 없는 환경이면 안내하지 않는다
[ -n "${HC_TERMINAL_ID:-}" ] || exit 0
command -v agy >/dev/null 2>&1 || exit 0

HOOK_DIR="$(cd "$(dirname "$0")" && pwd)"
PATH_RE="${DOC_REVIEW_PATH_RE:-/docs/superpowers/(specs|plans)/[^/]+\.md$}"

file=$(jq -r '.tool_input.file_path // ""' 2>/dev/null)
[ -n "$file" ] || exit 0
grep -Eq "$PATH_RE" <<<"$file" || exit 0

jq -n --arg f "$file" --arg s "$HOOK_DIR/doc-review-request.sh" '{
    hookSpecificOutput: {
        hookEventName: "PostToolUse",
        additionalContext: ("스펙·플랜 문서 " + $f + " 가 쓰였다. 지금은 agy 리뷰를 요청하지 않는다. 자체 점검만 하고 사용자에게 보여 준다. 사용자가 구현하라고 하면, 코드를 쓰기 전에 " + ($s | @sh) + " <스펙> <플랜> 을 한 번 실행해 관련 문서를 함께 리뷰받는다(문서가 하나면 하나만). 사용자가 그 전에 리뷰를 요청하면 그때 실행한다. 플랜이면 새 세션에서도 잊지 않도록 문서 머리에 \"구현 전에 agy 리뷰: <이 명령>\" 한 줄을 적고, 리뷰를 반영한 뒤 \"agy 리뷰 반영: <결과 파일>\" 로 바꾼다. 이미 리뷰를 반영했다고 적힌 문서는 사용자가 다시 요청할 때만 리뷰한다.")
    }
}'
exit 0
