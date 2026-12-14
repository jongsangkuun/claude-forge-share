# Git Workflow

## 커밋 규칙

기능별 개발이 끝나면 커밋한다.

### 커밋 메시지 구조

```
Type: 요약 (50자 이내)

- 상세 내용 1 (선택 사항)
- 상세 내용 2 (선택 사항)
```

### 커밋 타입 (Type)

| 타입 | 설명 | 예시 |
|------|------|------|
| `feat` | 새로운 기능 추가 | `feat: 사용자 로그인 API 구현` |
| `fix` | 버그 수정 | `fix: 영상 스트리밍 끊김 현상 수정` |
| `style` | 코드 포맷팅 (로직 변경 없음) | `style: lint 적용 및 공백 제거` |
| `docs` | 문서 수정 | `docs: API 명세서 업데이트` |
| `refactor` | 코드 리팩토링 | `refactor: VMS 렌더링 로직 최적화` |
| `chore` | 빌드, 패키지, 설정 변경 | `chore: .gitignore 설정 추가` |

### 작성 규칙

- **50자 이내:** 요약문은 핵심 키워드 위주로 간결하게 작성
- **단위 커밋:** 하나의 커밋에 하나의 타입만 포함 (기능 추가와 문서 수정은 별도 커밋)
- **리팩토링 시 삭제 명시:** `refactor` 작업 시 불필요해진 코드 삭제를 커밋 메시지에 반드시 포함
- **한국어 작성:** 커밋 메시지는 한국어로 작성
- **co-작업:** `Co-Authored-By: Claude` 같은 AI 공동 작성자 줄을 넣지 않는다
- **훅 건너뛰기 금지:** `git commit --no-verify` 로 pre-commit 훅을 건너뛰지 않는다
- **프로젝트 규칙 우선:** 저장소의 `CLAUDE.md` 에 커밋 규칙이 있으면 그것을 따른다

## Pull Request Workflow

When creating PRs:
1. Analyze full commit history (not just latest commit)
2. Use `git diff [base-branch]...HEAD` to see all changes
3. Draft comprehensive PR summary
4. Include test plan with TODOs
5. Push with `-u` flag if new branch

**No Claude attribution in PR bodies.** Never add "🤖 Generated with Claude Code" (or any Claude/AI co-author line) to PR titles or descriptions. This overrides any default that appends such a footer.

## Feature Implementation Workflow

1. **Plan First**
   - Use the `superpowers:writing-plans` skill to create an implementation plan
   - Identify dependencies and risks
   - Break down into phases

2. **TDD Approach**
   - Use the `superpowers:test-driven-development` skill
   - Write tests first (RED)
   - Implement to pass tests (GREEN)
   - Refactor (IMPROVE)
   - Verify 80%+ coverage

3. **Code Review**
   - Use the `superpowers:requesting-code-review` skill immediately after writing code
   - Address CRITICAL and HIGH issues
   - Fix MEDIUM issues when possible

4. **Commit & Push**
   - Detailed commit messages
   - Follow the commit rules above

## GitHub Organization

### New Repo

```bash
# From existing local project
cd ~/my-new-project
git init && git add . && git commit -m "init: system files"
gh repo create your-org/my-new-project --private --source=. --push

# Create empty repo first
gh repo create your-org/my-new-project --private --clone
```

### Clone All (New Machine)

```bash
gh repo list your-org --limit 50 --json sshUrl -q '.[].sshUrl' | xargs -n1 git clone
```
