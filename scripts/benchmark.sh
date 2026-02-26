#!/bin/bash
# benchmark.sh
# Runs realistic Korean dev prompts through TranslateGemma and displays
# translations side-by-side with latency for quality evaluation.

set -euo pipefail

OLLAMA_URL="${OLLAMA_URL:-http://localhost:11434}"
OLLAMA_MODEL="${OLLAMA_MODEL:-translategemma}"

# Check Ollama is running
if ! curl -sf --max-time 2 "${OLLAMA_URL}/api/tags" > /dev/null 2>&1; then
  echo "ERROR: Ollama is not running. Start with: ollama serve"
  exit 1
fi

# Check model is available
MODEL_LIST=$(ollama list 2>/dev/null || true)
if ! echo "$MODEL_LIST" | grep -qi "translategemma"; then
  echo "ERROR: $OLLAMA_MODEL not pulled. Run: ollama pull $OLLAMA_MODEL"
  exit 1
fi

translate() {
  local text="$1"
  local body
  body=$(jq -n --arg text "$text" --arg model "$OLLAMA_MODEL" '{
    "model": $model,
    "stream": false,
    "messages": [{
      "role": "user",
      "content": ("You are a professional Korean (ko) to English (en) translator. Produce only the English translation, without any additional explanations or commentary.\n\n\n" + $text)
    }]
  }')

  curl -sf --max-time 30 "${OLLAMA_URL}/api/chat" \
    -H "Content-Type: application/json" \
    -d "$body" 2>/dev/null | jq -r '.message.content // "TRANSLATION FAILED"'
}

# Test prompts: realistic Korean dev prompts of varying complexity
PROMPTS=(
  # Simple task instruction
  "이 파일을 수정해주세요"
  # Mixed Korean/English with technical terms
  "React 컴포넌트에서 useState 사용법 알려줘"
  # Bug report style
  "로그인 페이지에서 버튼을 클릭하면 에러가 발생합니다"
  # Code review request
  "이 함수의 성능을 개선할 수 있는 방법이 있나요?"
  # Complex multi-part instruction
  "API 엔드포인트를 만들어줘. POST /api/users로 요청하면 사용자를 생성하고, GET /api/users로 요청하면 목록을 반환해야 해"
  # Git/devops task
  "main 브랜치에서 새로운 feature 브랜치를 만들고, 변경사항을 커밋해줘"
  # Debugging instruction
  "이 테스트가 왜 실패하는지 확인해줘. TypeError가 발생하는 것 같아"
  # Architecture question
  "데이터베이스 스키마를 설계해야 하는데, 사용자와 주문 테이블 사이의 관계를 어떻게 설정하면 좋을까?"
)

echo "=== TranslateGemma Quality Benchmark ==="
echo "Model: $OLLAMA_MODEL"
echo "Prompts: ${#PROMPTS[@]}"
echo ""

# Warm up the model with a throwaway translation
echo "Warming up model..."
translate "테스트" > /dev/null 2>&1
echo ""

TOTAL_TIME=0
COUNT=0

for prompt in "${PROMPTS[@]}"; do
  COUNT=$((COUNT + 1))
  echo "--- Prompt $COUNT/${#PROMPTS[@]} ---"
  echo "KO: $prompt"

  START=$(date +%s%N)
  result=$(translate "$prompt")
  END=$(date +%s%N)

  ELAPSED_MS=$(( (END - START) / 1000000 ))
  TOTAL_TIME=$((TOTAL_TIME + ELAPSED_MS))

  echo "EN: $result"
  echo "    (${ELAPSED_MS}ms)"
  echo ""
done

AVG=$((TOTAL_TIME / COUNT))
echo "=== Results ==="
echo "Total: ${TOTAL_TIME}ms for $COUNT translations"
echo "Average: ${AVG}ms per translation"
