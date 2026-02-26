#!/bin/bash
# uninstall.sh
# Removes the Korean-to-English translation hook.

set -euo pipefail

HOOKS_DIR="$HOME/.claude/hooks"
SETTINGS_FILE="$HOME/.claude/settings.json"
HOOK_FILE="$HOOKS_DIR/translate-korean.sh"

echo "=== Uninstalling Korean-to-English Translation Hook ==="
echo ""

# --- Step 1: Remove hook script ---
if [ -f "$HOOK_FILE" ]; then
  rm "$HOOK_FILE"
  echo "  Removed $HOOK_FILE"
else
  echo "  Hook file not found (already removed?)"
fi

# --- Step 2: Remove hook from settings.json ---
if [ -f "$SETTINGS_FILE" ] && command -v jq &> /dev/null; then
  if jq -e '.hooks.UserPromptSubmit' "$SETTINGS_FILE" > /dev/null 2>&1; then
    # Remove hook entries that reference translate-korean
    UPDATED=$(jq '
      .hooks.UserPromptSubmit |= map(
        .hooks |= map(select(.command | contains("translate-korean") | not))
      )
      | .hooks.UserPromptSubmit |= map(select(.hooks | length > 0))
      | if .hooks.UserPromptSubmit | length == 0
        then del(.hooks.UserPromptSubmit)
        else .
        end
      | if .hooks | length == 0
        then del(.hooks)
        else .
        end
    ' "$SETTINGS_FILE")
    echo "$UPDATED" > "$SETTINGS_FILE"
    echo "  Removed hook from $SETTINGS_FILE"
  else
    echo "  No UserPromptSubmit hook found in settings (already removed?)"
  fi
else
  if [ -f "$SETTINGS_FILE" ]; then
    echo "  jq not found — please manually remove the translate-korean hook from $SETTINGS_FILE"
  fi
fi

echo ""
echo "=== Uninstall Complete ==="
