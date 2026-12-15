#!/bin/bash
# 스펙·플랜 문서 리뷰 안내 - PostToolUse Hook (Write)
# 스펙·플랜 경로에 문서가 쓰이면, Claude Code 에 "문서가 완성되면 승인 요청 전에
# agy 리뷰를 요청하라"는 지시를 additionalContext 로 넣는다. 리뷰 요청 자체는 하지 않는다.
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
        additionalContext: ("스펙·플랜 문서 " + $f + " 가 쓰였다. 문서를 다 쓴 뒤(자체 점검까지 끝낸 뒤), 사용자에게 승인을 요청하기 전에 " + ($s | @sh) + " " + ($f | @sh) + " 를 한 번 실행해 agy 리뷰를 받는다. 문서를 아직 쓰는 중이면 끝난 뒤에 실행한다. 이미 이 문서의 리뷰를 요청했으면 다시 요청하지 않는다.")
    }
}'
exit 0
