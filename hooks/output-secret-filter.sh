#!/bin/bash
# Output Secret Filter - PostToolUse Hook
# 도구 실행 결과에 섞인 키·토큰을 가린 뒤 모델에 넘긴다. 로직은 output_secret_filter.py 에 있다.
#
# Hook trigger: PostToolUse (모든 도구)
# Exit codes: 0 = 항상 허용 (출력만 수정)
exec python3 "$(dirname "$0")/output_secret_filter.py"
