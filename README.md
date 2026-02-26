# cli-translator

한국어로 입력하면 Claude가 영어 번역을 보여주고, 영어로 응답합니다.

[Claude Code hook](https://code.claude.com/docs/en/hooks)으로 한국어 프롬프트를 [TranslateGemma](https://blog.google/innovation-and-ai/technology/developers-tools/translategemma/)를 통해 영어로 자동 번역합니다. 로컬에서 실행되어 API 비용이 없습니다.

## 왜 영어로 프롬프트해야 할까?

한국어로 AI 코딩 도구를 사용하면 **눈에 보이지 않는 비용**이 발생합니다.

### 1. 토큰 비용이 2.4배 더 비쌉니다

한국어는 같은 내용을 영어보다 [**2.36배 더 많은 토큰**](https://tonybaloney.github.io/posts/cjk-chinese-japanese-korean-llm-ai-best-practices.html)으로 처리합니다. 한국어의 유니코드 구현이 개별 자모(ㄱ,ㅏ,ㄴ) 대신 조합된 음절 블록(한)을 사용하기 때문에, 토큰화 효율이 떨어집니다.

예시:
- 영어: `"Fix the login bug"` → **5 토큰**
- 한국어: `"로그인 버그를 수정해줘"` → **~12 토큰**

같은 요청인데 **토큰을 2배 이상 소모**합니다. Claude Code 구독이든 API든, 더 빨리 한도에 도달합니다.

### 2. 응답 품질이 낮아집니다

[Oxford 연구](https://www.tomshardware.com/news/ai-usage-fees-favor-english-over-other-languages)에 따르면 한국어 프롬프트는 영어보다 **33% 더 많은 토큰**을 사용하면서도 정확도는 떨어집니다. 한국어 의료 시험에서 [GPT-4o는 83.2%](https://www.nature.com/articles/s41598-025-20066-x), Claude는 79.5%를 기록했는데, 영어 시험 대비 눈에 띄게 낮은 수치입니다.

### 3. 영어 프롬프트가 더 정확합니다

[다국어 프롬프트 연구](https://www.researchgate.net/publication/386436285_Multilingual_Prompting_in_LLMs_Investigating_the_Accuracy_and_Performance)에 따르면 영어 프롬프트는 **80-100% 정확도**를 달성하지만, 다른 언어로 번역된 동일한 프롬프트는 상당한 정확도 저하를 보입니다.

### 이 도구의 해결책

한국어로 편하게 입력하면, 자동으로 영어로 번역해서 Claude에 전달합니다. **영어 실력도 자연스럽게 향상**됩니다 -- 매번 내가 한국어로 뭐라고 했는지 영어로 보여주니까요.

## 작동 방식

한국어로 입력하면, Claude가 매번 영어 번역을 먼저 보여줍니다:

```
입력:   이 테스트가 왜 실패하는지 확인해줘

Claude: > In English: Please help me understand why this test is failing.

        테스트 출력을 확인해보면...
```

영어 입력은 추가 지연 없이 그대로 통과합니다.

## 설치

```bash
git clone https://github.com/Mark-Jung/cli-translator.git
cd cli-translator
./scripts/setup.sh
```

설치 스크립트가 자동으로:
- [Ollama](https://ollama.com)가 없으면 설치
- TranslateGemma 4B 모델 다운로드 (~3.3GB)
- hook을 `~/.claude/`에 설치하여 **모든 프로젝트에서 작동**

설치 후 아무 디렉토리에서 Claude Code 실행:

```bash
claude
```

한국어로 입력하면 자동으로 작동합니다.

## 필요 사항

- macOS 또는 Linux
- 디스크 공간 ~4GB (번역 모델용)
- [jq](https://jqlang.github.io/jq/) (macOS에서는 `brew install jq`)

## 성능

| 시나리오 | 지연 시간 |
|---------|----------|
| 영어 입력 | 0ms |
| 한국어 입력 (모델 로딩 완료) | ~2초 |
| 한국어 입력 (첫 번째 프롬프트) | ~5초 |

## 번역 소스 표시

번역이 어디서 왔는지 바로 알 수 있습니다:

- **TranslateGemma** (기본, 로컬): 태그 없이 깔끔하게 표시
  > In English: Please modify this file.

- **Claude Haiku** (TranslateGemma 불가 시): 태그 표시
  > **[Claude translation]** In English: Please modify this file.

## 설정

| 환경 변수 | 기본값 | 설명 |
|----------|-------|------|
| `OLLAMA_URL` | `http://localhost:11434` | Ollama API 주소 |
| `OLLAMA_MODEL` | `translategemma` | 모델 (더 높은 품질: `translategemma:12b`) |
| `OLLAMA_TIMEOUT` | `15` | 번역 최대 대기 시간 (초) |
| `OLLAMA_KEEP_ALIVE` | `5m` | 모델 상주: `-1`로 설정하면 영구 로딩 |

## 구조

```
한국어 입력 → UserPromptSubmit hook → 한국어 감지?
                                       ├─ 아니오 → 종료 (0ms)
                                       └─ 예 → TranslateGemma 번역 → 영어를 context로 주입
                                                ├─ 성공 → Claude가 번역 표시 + 영어로 응답
                                                └─ 실패 → claude -p --model haiku로 번역 (구독 사용)
```

## 삭제

```bash
rm ~/.claude/hooks/translate-korean.sh
```

그리고 `~/.claude/settings.json`에서 `UserPromptSubmit` hook을 삭제합니다.

## 벤치마크

번역 품질과 지연 시간을 직접 테스트:

```bash
./scripts/benchmark.sh
```
