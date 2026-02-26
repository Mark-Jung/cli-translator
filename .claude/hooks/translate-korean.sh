#!/bin/bash
# translate-korean.sh
# UserPromptSubmit hook: detects Korean input and translates to English
# via TranslateGemma running locally on Ollama.

set -euo pipefail

OLLAMA_URL="${OLLAMA_URL:-http://localhost:11434}"
OLLAMA_MODEL="${OLLAMA_MODEL:-translategemma}"
OLLAMA_TIMEOUT="${OLLAMA_TIMEOUT:-15}"

# Read JSON input from stdin
INPUT=$(cat)
PROMPT=$(echo "$INPUT" | jq -r '.prompt // empty')

# Exit immediately if prompt is empty
if [ -z "$PROMPT" ]; then
  exit 0
fi

# Exit immediately if no Korean characters detected (zero latency for English)
# Matches Hangul syllables (가-힣), Jamo consonants (ㄱ-ㅎ), and Jamo vowels (ㅏ-ㅣ)
if ! printf '%s\n' "$PROMPT" | grep -q '[가-힣ㄱ-ㅎㅏ-ㅣ]'; then
  exit 0
fi

# Check if Ollama is reachable (1s timeout)
if ! curl -sf --max-time 1 "${OLLAMA_URL}/api/tags" > /dev/null 2>&1; then
  echo "The user's prompt is in Korean. Start your response by showing the English translation of their prompt as a blockquote (> In English: ...), then answer their request in English."
  exit 0
fi

# Build the translation request
REQUEST_BODY=$(jq -n --arg text "$PROMPT" --arg model "$OLLAMA_MODEL" '{
  "model": $model,
  "stream": false,
  "messages": [{
    "role": "user",
    "content": ("You are a professional Korean (ko) to English (en) translator. Produce only the English translation, without any additional explanations or commentary.\n\n\n" + $text)
  }]
}')

# Call TranslateGemma via Ollama
RESPONSE=$(curl -sf --max-time "${OLLAMA_TIMEOUT}" "${OLLAMA_URL}/api/chat" \
  -H "Content-Type: application/json" \
  -d "$REQUEST_BODY" 2>/dev/null) || true

# Parse translation from response (guard against empty/invalid JSON)
if [ -n "${RESPONSE:-}" ]; then
  TRANSLATION=$(echo "$RESPONSE" | jq -r '.message.content // empty' 2>/dev/null) || true
else
  TRANSLATION=""
fi

# Fallback if translation failed
if [ -z "$TRANSLATION" ]; then
  echo "The user's prompt is in Korean. Start your response by showing the English translation of their prompt as a blockquote (> In English: ...), then answer their request in English."
  exit 0
fi

# Inject English translation as additional context
# Instruct Claude to always show the user their prompt in English so they can learn
jq -n --arg translation "$TRANSLATION" '{
  "hookSpecificOutput": {
    "hookEventName": "UserPromptSubmit",
    "additionalContext": ("[ENGLISH_TRANSLATION]\n" + $translation + "\n[/ENGLISH_TRANSLATION]\nThe user wrote in Korean. The above is the English translation of their prompt. You MUST start your response with:\n\n> In English: " + $translation + "\n\nThen proceed to answer their request normally in English.")
  }
}'
