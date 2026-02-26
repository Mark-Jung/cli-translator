#!/bin/bash
# translate-korean.sh
# UserPromptSubmit hook: detects Korean input and translates to English.
# Primary: TranslateGemma via Ollama (free, local)
# Fallback: Claude Haiku via `claude -p` (uses existing subscription)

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

# --- Helper: translate via claude -p (fallback, uses subscription) ---
translate_with_claude() {
  local text="$1"

  if ! command -v claude &> /dev/null; then
    return 1
  fi

  claude -p \
    --model haiku \
    --no-session-persistence \
    "Translate the following Korean text to English. Output ONLY the English translation, nothing else.

$text" 2>/dev/null
}

# --- Helper: output translation result ---
emit_translation() {
  local translation="$1"
  local source="$2"  # "gemma" or "claude"

  if [ "$source" = "gemma" ]; then
    # TranslateGemma: clean output, no tag
    jq -n --arg translation "$translation" '{
      "hookSpecificOutput": {
        "hookEventName": "UserPromptSubmit",
        "additionalContext": ("[ENGLISH_TRANSLATION]\n" + $translation + "\n[/ENGLISH_TRANSLATION]\nThe user wrote in Korean. The above is the English translation. You MUST start your response with:\n\n> In English: " + $translation + "\n\nThen proceed to answer their request normally in English.")
      }
    }'
  else
    # Claude fallback: tag it so user knows
    jq -n --arg translation "$translation" '{
      "hookSpecificOutput": {
        "hookEventName": "UserPromptSubmit",
        "additionalContext": ("[ENGLISH_TRANSLATION]\n" + $translation + "\n[/ENGLISH_TRANSLATION]\nThe user wrote in Korean. The above is the English translation. You MUST start your response with:\n\n> **[Claude translation]** In English: " + $translation + "\n\nThen proceed to answer their request normally in English.")
      }
    }'
  fi
}

# --- Try TranslateGemma via Ollama first ---
TRANSLATION=""

if curl -sf --max-time 1 "${OLLAMA_URL}/api/tags" > /dev/null 2>&1; then
  REQUEST_BODY=$(jq -n --arg text "$PROMPT" --arg model "$OLLAMA_MODEL" '{
    "model": $model,
    "stream": false,
    "messages": [{
      "role": "user",
      "content": ("You are a professional Korean (ko) to English (en) translator. Produce only the English translation, without any additional explanations or commentary.\n\n\n" + $text)
    }]
  }')

  RESPONSE=$(curl -sf --max-time "${OLLAMA_TIMEOUT}" "${OLLAMA_URL}/api/chat" \
    -H "Content-Type: application/json" \
    -d "$REQUEST_BODY" 2>/dev/null) || true

  if [ -n "${RESPONSE:-}" ]; then
    TRANSLATION=$(echo "$RESPONSE" | jq -r '.message.content // empty' 2>/dev/null) || true
  fi

  if [ -n "$TRANSLATION" ]; then
    emit_translation "$TRANSLATION" "gemma"
    exit 0
  fi
fi

# --- Fallback: claude -p with Haiku (uses subscription) ---
TRANSLATION=$(translate_with_claude "$PROMPT") || true

if [ -n "${TRANSLATION:-}" ]; then
  emit_translation "$TRANSLATION" "claude"
  exit 0
fi

# --- Last resort: ask the main model to translate inline ---
echo "The user's prompt is in Korean. Start your response with your own English translation in this exact format:

> **[Claude translation]** In English: <your translation here>

Then answer their request in English."
exit 0
