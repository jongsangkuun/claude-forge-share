# superpowers 플러그인, 쉽게 이해하기

> 이 글은 이 저장소가 설치하는 **superpowers 플러그인**이 무엇이고 왜 쓰는지 그림부터 잡는 안내입니다.
> 정확한 설치·조건은 [README.md](../README.md) 와 [SETUP.ko.md](../SETUP.ko.md) 를 보세요.

---

## 한 줄 요약

- **superpowers** = Claude Code 에게 **"일을 어떤 순서로 해야 하는지"** 를 적어 둔 **작업 방식 설명서(스킬) 묶음**입니다.
- 이 저장소가 [obra/superpowers-marketplace](https://github.com/obra/superpowers-marketplace) 에서 **플러그인으로 통째로 설치**합니다. (기준 버전 `7.1.0`)
- 핵심 역할은 **"코드를 쓰기 전에 멈춰서 계획·설계부터 하게 만드는 것"** 입니다.

---

## 1. 스킬과 플러그인은 뭐가 다른가요?

### 비유로 먼저

스킬 하나는 **요리 카드 한 장**입니다. "이런 상황엔 이 레시피대로 해" 라고 적힌 카드죠.

플러그인은 그런 **카드 묶음을 통째로 꽂아 넣는 바인더**입니다. 한 장씩 사는 게 아니라, 잘 맞는 카드 여러 장을 **한 번에** 책장에 꽂아 두는 겁니다.

- 이 저장소의 `skills/` 폴더 = 이 저장소에서 **개별 파일로 관리하는 카드 몇 장** (직접 만든 `review-flow`, 외부에서 가져온 `context7-mcp`)
- **superpowers** = 남이 잘 만들어 둔 **카드 묶음을 플러그인으로 통째로 가져온 것** (15장)

### 기술적으로

superpowers 는 `install.sh` 가 Claude Code 의 **플러그인 마켓플레이스**에서 받아 옵니다.

```bash
# install.sh 가 내부에서 실행하는 명령 (요약)
claude plugin marketplace add obra/superpowers-marketplace
claude plugin install superpowers@superpowers-marketplace
```

> 💡 Claude Code 안에서 슬래시 명령으로 직접 설치할 때는 `/plugin marketplace add …`, `/plugin install …` 를 씁니다. 위 `claude plugin …` 은 **터미널(셸)** 에서 실행하는 형태예요.

플러그인은 설치 명령으로 **버전을 고정할 수 없습니다.** 그래서 이 저장소는 기준 버전(`7.1.0`)만 적어 두고, 설치된 버전이 다르면 `install.sh` 가 **알려 주기만** 합니다. (강제로 맞추지 않아요.)

---

## 2. superpowers 가 왜 필요한가요?

### 비유로 먼저

실력 있는 요리사도 **급하면 순서를 건너뜁니다.** 간도 안 보고 접시부터 내가고, 재료 확인도 안 하고 불부터 켜죠.

superpowers 는 주방 벽에 붙은 **"반드시 지킬 순서표"** 입니다. "손부터 씻어라", "맛보기 전엔 완성이라 말하지 마라" 처럼, 급할 때 건너뛰기 쉬운 단계를 **강제로 거치게** 합니다.

### 기술적으로

Claude Code 는 평소엔 자기 판단으로 움직입니다. 그런데 그러면 **"계획 없이 바로 코드부터 쓰는"** 실수를 하기 쉽습니다. superpowers 의 스킬들은 이걸 막는 **작업 절차(process)** 를 미리 정해 둡니다.

- "새 기능 만들자" → 먼저 **브레인스토밍**으로 아이디어를 넓히고
- 요구사항이 정해지면 → **계획서(plan)** 부터 쓰고
- 코드를 쓸 땐 → **테스트 먼저(TDD)** 쓰고
- 다 됐다 싶으면 → **검증 명령을 실제로 돌려** 확인한 뒤에야 "완료" 라고 말하게

이 저장소의 `rules/golden-principles.md` 가 말하는 "코딩 전 설계(HARD-GATE)", "테스트 먼저", "증거 기반 완료" 원칙과 **짝을 이루는 실행 도구**가 바로 superpowers 입니다.

---

## 3. 자주 쓰는 superpowers 스킬

15개가 모두 설치되지만, 처음엔 아래 몇 개만 알아도 충분합니다. 스킬 이름 앞의 `superpowers:` 는 **"이 플러그인 소속"** 이라는 표시입니다.

| 스킬 | 언제 켜지나 | 하는 일 |
|------|-------------|---------|
| `superpowers:brainstorming` | 새 기능·컴포넌트 등 **뭔가 새로 만들기 전** | 바로 코딩하지 않고 아이디어·선택지를 먼저 넓힘 |
| `superpowers:writing-plans` | 요구사항이 정해졌을 때 | 코드를 건드리기 전에 단계별 **구현 계획서**를 씀 |
| `superpowers:test-driven-development` | 기능·버그 수정 구현할 때 | 테스트 먼저(RED) → 구현(GREEN) → 정리 순서 강제 |
| `superpowers:systematic-debugging` | 버그·실패를 만났을 때 | 추측으로 고치지 말고 **재현 → 원인 → 검증** 순서로 |
| `superpowers:verification-before-completion` | "다 됐다" 고 말하기 직전 | 검증 명령을 **실제로 돌려** 보고 나서만 완료 선언 |
| `superpowers:requesting-code-review` | 작업을 끝냈을 때 | 머지 전에 요구사항을 충족했는지 리뷰 받음 |

> 💡 **여러 스킬이 겹칠 땐 "과정 스킬" 이 먼저입니다.** 예를 들어 "X 만들자" 면 `brainstorming` 으로 방향을 잡은 **뒤에** 구현 스킬이 움직입니다.

---

## 4. 어떻게 쓰면 되나요?

대부분 **내가 따로 부를 필요가 없습니다.** 상황이 스킬 설명과 맞아떨어지면 Claude Code 가 알아서 꺼내 씁니다.

- "로그인 기능 만들어 줘" → `brainstorming` → `writing-plans` → (승인 후) `test-driven-development` 순으로 자연스럽게 흐릅니다.
- 필요하면 이름으로 직접 부를 수도 있습니다: `/brainstorming` 처럼요.

### 꼭 기억할 점

- superpowers 는 **Claude Code 전용** 입니다. 규칙 파일에 `superpowers:*` 스킬 이름이 그대로 들어 있어도, Codex·agy 로 내보낸 지침에서는 그 이름이 동작하지 않습니다.
- 플러그인이라 버전이 유동적입니다. `./install.sh` 를 다시 돌렸을 때 "기준과 다름" 안내가 떠도 **오류가 아닙니다.**

---

## 더 보기

- 스킬·herdr 의 큰 그림: [herdr 와 스킬, 쉽게 이해하기](../herdr-and-skills-easy-guide.md)
- 같은 폴더의 다른 설명: [context7](context7.md) · [serena](serena.md)
- 설치되는 플러그인·스킬 목록: [README.md](../README.md) 의 "스킬" 항목

*이 문서는 개념 소개용입니다. 정확한 버전·설치 조건은 항상 [README.md](../README.md) 를 기준으로 삼으세요.*
