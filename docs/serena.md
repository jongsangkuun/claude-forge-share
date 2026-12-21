# Serena, 쉽게 이해하기

> 이 글은 이 저장소가 등록하는 **Serena** MCP 서버가 무엇이고 왜 쓰는지 그림부터 잡는 안내입니다.
> 정확한 설치·조건은 [README.md](../README.md) 와 [SETUP.ko.md](../SETUP.ko.md) 를 보세요.

---

## 한 줄 요약

- **Serena** = Claude Code 에게 **IDE 같은 "코드 이해 능력"** 을 붙여 주는 도구 모음(MCP 서버)입니다.
- 파일을 통째로 읽는 대신, **함수·클래스 같은 "심볼" 단위**로 코드를 찾고·참조를 추적하고·고칠 수 있게 해 줍니다.
- 이 저장소에서는 **`serena` 명령이 설치돼 있을 때만** 등록됩니다. 없으면 조용히 건너뜁니다.

---

## 1. Serena 가 왜 필요한가요?

### 비유로 먼저

Serena 없이 코드를 읽는 건, 두꺼운 책에서 특정 내용을 찾을 때 **1쪽부터 끝까지 눈으로 훑는 것**과 같습니다. 오래 걸리고, 중요한 곳을 놓치기도 쉽죠.

Serena 는 그 책에 붙은 **색인(index)과 상호 참조표**입니다. "이 함수가 어디서 정의됐지?", "이걸 쓰는 곳이 어디어디지?" 를 **바로 펼쳐서** 짚어 줍니다.

### 기술적으로

Serena 는 **언어 서버(LSP)** 를 활용해 **심볼 단위의 의미 기반(semantic) 코드 검색·편집** 도구를 제공합니다. IDE 가 "정의로 이동", "사용처 찾기" 를 해 주는 것과 같은 일을, Claude Code 가 **도구로 호출**할 수 있게 열어 주는 것입니다.

- 파일 전체를 프롬프트에 때려 넣지 않으니 **토큰(맥락)을 아낍니다.**
- 이름이 아니라 **실제 코드 구조**로 찾으니, 큰 저장소에서도 정확합니다.

주요 도구 예시:

| 도구 | 하는 일 |
|------|---------|
| `find_symbol` | 이름 경로로 함수·클래스 같은 **심볼을 찾음** |
| `find_referencing_symbols` | 그 심볼을 **참조(사용)하는 곳**을 찾음 |
| (그 외) | 심볼 단위 편집·리팩터링·디버깅 보조 도구들 |

---

## 2. 이 저장소에서 어떻게 등록되나요?

`install.sh` 가 사용자 범위(`-s user`)로 MCP 서버를 등록합니다. 이 명령은 Serena 공식 문서의 Claude Code 설정과 같습니다.

```bash
claude mcp add -s user serena -- \
  serena start-mcp-server --context claude-code --project-from-cwd
```

- `--context claude-code` : Claude Code 에 맞춘 모드로 실행
- `--project-from-cwd` : **지금 작업 중인 폴더**를 프로젝트로 잡음

### 꼭 기억할 점

- **`serena` 명령이 있을 때만** 등록됩니다. 없으면 `install.sh` 가 *"serena 명령이 없어 등록을 건너뜁니다"* 라고 알리고 넘어갑니다. 쓰려면 먼저 [oraios/serena](https://github.com/oraios/serena) 를 설치한 뒤 `./install.sh` 를 다시 돌리세요.
- 사용자 범위에 같은 이름이 **이미 있으면** `install.sh` 는 건드리지 않고 그대로 둡니다 ("그대로 둠: MCP serena").

---

## 3. `.serena/` 폴더는 뭔가요?

Serena 는 프로젝트마다 **설정과 메모리**를 `.serena/` 폴더에 둡니다.

| 항목 | 내용 |
|------|------|
| `project.yml` | 그 프로젝트의 Serena 설정 |
| `memories/` | Serena 가 프로젝트를 파악하며 적어 둔 메모 |
| `cache/` | 심볼 분석 캐시 |

이 저장소에서는 `.gitignore` 가 `.serena/` 를 **통째로 제외**합니다. 즉 이 폴더는 **각자 컴퓨터에만 있는 로컬 데이터**이고, 저장소에 올라가지 않습니다. (프로젝트 파악 정보라 공유 대상이 아닙니다.)

---

## 4. 어떻게 쓰면 되나요?

MCP 서버가 등록돼 있으면 Claude Code 가 **필요할 때 알아서** Serena 도구를 씁니다. 큰 코드베이스에서 "이 함수 어디서 쓰여?", "이 클래스 정의 찾아서 고쳐 줘" 같은 요청을 할 때 특히 힘을 발휘합니다.

- 처음 프로젝트에서는 Serena 가 코드 구조를 **한 번 훑어 파악(onboarding)** 합니다. 이때 만든 메모가 `.serena/memories/` 에 쌓입니다.
- Context7 이 **"바깥 라이브러리 문서"** 를 봐 준다면, Serena 는 **"내 프로젝트 안쪽 코드"** 를 짚어 줍니다. 역할이 반대쪽이라 서로 보완됩니다.

---

## 더 보기

- 스킬·herdr 의 큰 그림: [herdr 와 스킬, 쉽게 이해하기](../herdr-and-skills-easy-guide.md)
- 같은 폴더의 다른 설명: [superpowers](superpowers.md) · [context7](context7.md)
- 원 저장소: [oraios/serena](https://github.com/oraios/serena)

*이 문서는 개념 소개용입니다. 정확한 등록 내용·조건은 항상 [README.md](../README.md) 를 기준으로 삼으세요.*
