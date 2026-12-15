#!/bin/bash
# Git Secret Scan - git pre-commit 훅 (Claude Code 훅이 아님)
# 커밋할 내용(staged)에 키·토큰이 있으면 커밋을 막는다.
#
# install.sh 가 전역 git 설정(hook.claude-forge-secret-scan)에 등록해 모든 저장소에서 실행된다.
# 저장소의 기존 pre-commit 훅은 그대로 함께 실행된다. Git 2.54 이상이 필요하다.
# Exit codes: 0 = 통과, 1 = 차단 (키 발견, gitleaks 없음, 검사 오류)

# IDE 에서 커밋하면 PATH 에 Homebrew 경로가 없을 수 있다.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:/home/linuxbrew/.linuxbrew/bin:$HOME/go/bin"

LEAK_EXIT=3

if ! command -v gitleaks >/dev/null; then
    echo "커밋 차단: gitleaks 가 없어 키 검사를 할 수 없습니다." >&2
    echo "  설치: brew install gitleaks (그 밖의 방법: https://github.com/gitleaks/gitleaks#installing)" >&2
    exit 1
fi

gitleaks git --pre-commit --staged --redact --verbose --no-banner \
    --log-level error --exit-code "$LEAK_EXIT" >&2
status=$?

case "$status" in
    0) exit 0 ;;
    "$LEAK_EXIT")
        echo "커밋 차단: 커밋할 내용에서 키·토큰으로 보이는 값을 찾았습니다." >&2
        echo "  진짜 키라면: 값을 환경변수로 옮기고 다시 git add 합니다." >&2
        echo "  오탐이라면: 그 줄에 gitleaks:allow 주석을 달거나 위의 Fingerprint 를 .gitleaksignore 에 적습니다." >&2
        ;;
    *) echo "커밋 차단: gitleaks 실행에 실패했습니다 (종료 코드 $status)." >&2 ;;
esac
exit 1
