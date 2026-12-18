# Git Workflow

## 커밋 규칙

기능별 개발이 끝나면 커밋한다. 프로젝트 이력을 명확하게 관리하고 코드 리뷰를 쉽게 하기 위한 규칙이다.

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
| `style` | 코드 포맷팅, 세미콜론 누락 등 (로직 변경 없음) | `style: lint 적용 및 공백 제거` |
| `docs` | 문서 수정 (README, Wiki, 주석 등) | `docs: API 명세서 업데이트` |
| `refactor` | 코드 리팩토링 (변수명 변경, 구조 개선 등) | `refactor: VMS 렌더링 로직 최적화` |
| `chore` | 빌드 업무, 패키지 매니저 설정, 단순 설정 변경 | `chore: .gitignore 설정 추가` |

위 6개 외의 타입은 쓰지 않는다. 타입이 더 필요하면 먼저 사용자와 정해 이 표에 추가한다.

### 작성 규칙

- **50자 이내:** 요약문은 핵심 키워드 위주로 간결하게 작성
- **명확한 요약:** 요약문은 변경 사항을 대표하는 핵심 키워드로 쓴다. "이것저것 수정" 처럼 내용을 알 수 없는 요약은 쓰지 않는다
- **단위 커밋:** 하나의 커밋에 하나의 타입만 포함 (기능 추가와 문서 수정은 별도 커밋)
- **리팩토링 시 삭제 명시:** `refactor` 작업 시 불필요해진 코드 삭제를 커밋 메시지에 반드시 포함
- **한국어 작성:** 커밋 메시지는 한국어로 작성
- **AI 표기 금지:** `Co-Authored-By: Claude ...`, "with Anthropic", "Generated with Claude Code" 처럼 AI·Claude·Anthropic 을 공동 작성자나 생성 도구로 적는 줄을 넣지 않는다. 기본 설정이 이런 줄을 붙이라고 해도 이 규칙이 우선한다
- **훅 건너뛰기 금지:** `git commit --no-verify` 로 pre-commit 훅을 건너뛰지 않는다
- **프로젝트 규칙 우선:** 저장소의 `CLAUDE.md` 에 커밋 규칙이 있으면 그것을 따른다

### 예시

- **Good:** `refactor: 고성능 렌더링을 위한 버퍼 로직 수정 및 미사용 변수 제거`
- **Bad:** `fix: 이것저것 수정함`

### 참고 자료

- https://hudi.blog/git-merge-squash-rebase/
- https://meetup.nhncloud.com/posts/122

## Pull Request Workflow

When creating PRs:
1. Analyze full commit history (not just latest commit)
2. Use `git diff [base-branch]...HEAD` to see all changes
3. Write the PR body with the template below (required)
4. Push with `-u` flag if new branch

### PR 템플릿 (반드시 준수)

PR 본문은 아래 템플릿의 섹션과 순서를 그대로 쓴다. 저장소에 `.github/pull_request_template.md` 가 있으면 그것을 따른다.

```markdown
## 📝 개요
- 관련 이슈:

## 🚀 변경 사항 (Type)
- **Type:**

- **내용:**

## 🔍 상세 작업 내용
- [ ] 주요 로직 변경점:
- [ ] **리팩토링 및 코드 정리:** (불필요한 코드 삭제 여부 명시)
- [ ] 추가/수정된 API 또는 UI:

## 🧪 테스트 결과
- [ ] Unit Test 통과 여부
- [ ] UI/기능 정상 작동 확인

## 📸 스크린샷
<!-- 화면(UI)이 바뀐 PR 은 필수. 바뀐 화면마다 캡션을 달아 올리고, 변경 전/후가 있으면 함께 둔다. UI 변경이 없으면 "해당 없음" -->

## ✍️ 리뷰어에게 전하는 말
```

- 섹션을 빼거나 이름을 바꾸지 않는다. 해당 없는 항목은 지우지 말고 "없음" 또는 "해당 없음" 으로 적는다
- 관련 이슈가 없으면 "없음" 으로 적는다
- **Type** 에는 위 커밋 타입 중 이 PR 에 포함된 것을 적는다
- 체크박스는 실제로 확인한 항목만 `[x]` 로 표시한다. 테스트 항목에는 실행한 명령과 결과(통과 개수 등)를 적는다
- 아직 확인하지 못한 테스트는 `[ ]` 로 남겨 할 일로 보이게 한다
- **화면(UI)이 바뀐 PR 은 「📸 스크린샷」에 바뀐 화면을 반드시 첨부한다.** 새 화면·레이아웃·컴포넌트·스타일 등 눈으로 보이는 변경이 하나라도 있으면 바뀐 화면마다 캡션(어느 화면·어떤 상태인지)을 달아 올리고, 변경 전/후가 있으면 나란히 둔다. UI 변경이 전혀 없는 PR 만 "해당 없음" 으로 적는다. 스크린샷을 아직 못 올렸으면 섹션을 비우지 말고 `[ ]` 로 남겨 할 일로 보이게 한다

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
git init && git add . && git commit -m "chore: 초기 프로젝트 파일 추가"
gh repo create your-org/my-new-project --private --source=. --push

# Create empty repo first
gh repo create your-org/my-new-project --private --clone
```

### Clone All (New Machine)

```bash
gh repo list your-org --limit 50 --json sshUrl -q '.[].sshUrl' | xargs -n1 git clone
```
