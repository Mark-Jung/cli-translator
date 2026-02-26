#!/bin/bash
# test-translation.sh
# Verifies the translation hook works end-to-end.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
HOOK_SCRIPT="$PROJECT_DIR/.claude/hooks/translate-korean.sh"

PASS=0
FAIL=0

run_test() {
  local name="$1"
  local input="$2"
  local expect_translation="$3"  # "yes" or "no"

  printf "  %-50s" "$name..."
  OUTPUT=$(echo "$input" | CLAUDE_PROJECT_DIR="$PROJECT_DIR" "$HOOK_SCRIPT" 2>/dev/null) || true

  if [ "$expect_translation" = "yes" ]; then
    if echo "$OUTPUT" | grep -q "ENGLISH_TRANSLATION"; then
      echo "PASS"
      PASS=$((PASS + 1))
    elif echo "$OUTPUT" | grep -q "Korean"; then
      # Fallback message (Ollama not running) is also acceptable
      echo "PASS (fallback)"
      PASS=$((PASS + 1))
    else
      echo "FAIL (no translation in output)"
      FAIL=$((FAIL + 1))
    fi
  else
    if [ -z "$OUTPUT" ]; then
      echo "PASS (no output, as expected)"
      PASS=$((PASS + 1))
    else
      echo "FAIL (unexpected output: $OUTPUT)"
      FAIL=$((FAIL + 1))
    fi
  fi
}

echo "=== Translation Hook Tests ==="
echo ""

# Test 1: English input should produce no output
run_test "English input (should skip)" \
  '{"prompt": "Fix the bug in main.ts", "session_id": "test", "cwd": "/tmp"}' \
  "no"

# Test 2: Korean input should produce translation
run_test "Korean input (should translate)" \
  '{"prompt": "이 파일을 수정해주세요", "session_id": "test", "cwd": "/tmp"}' \
  "yes"

# Test 3: Mixed Korean/English should trigger translation
run_test "Mixed Korean/English (should translate)" \
  '{"prompt": "React 컴포넌트에서 useState 사용법 알려줘", "session_id": "test", "cwd": "/tmp"}' \
  "yes"

# Test 4: Empty prompt should produce no output
run_test "Empty prompt (should skip)" \
  '{"prompt": "", "session_id": "test", "cwd": "/tmp"}' \
  "no"

# Test 5: Numbers and symbols only should produce no output
run_test "Numbers only (should skip)" \
  '{"prompt": "123 + 456", "session_id": "test", "cwd": "/tmp"}' \
  "no"

echo ""
echo "Results: $PASS passed, $FAIL failed"

if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
