#!/bin/bash
# setup.sh
# One-command setup for the Korean-to-English translation hook.
# Installs the hook globally (~/.claude/) so it works in any project.
# Installs Ollama (if needed) and pulls TranslateGemma 4B.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SOURCE_HOOK="$PROJECT_DIR/.claude/hooks/translate-korean.sh"
MODEL="translategemma"

# Global install paths
CLAUDE_DIR="$HOME/.claude"
HOOKS_DIR="$CLAUDE_DIR/hooks"
SETTINGS_FILE="$CLAUDE_DIR/settings.json"
INSTALLED_HOOK="$HOOKS_DIR/translate-korean.sh"

echo "=== Korean-to-English Translation Hook Setup ==="
echo ""

# --- Step 1: Check for jq ---
echo "[1/6] Checking for jq..."
if ! command -v jq &> /dev/null; then
  echo "  jq is required but not installed."
  if [[ "$OSTYPE" == "darwin"* ]]; then
    echo "  Install with: brew install jq"
  else
    echo "  Install with: sudo apt-get install jq (Debian/Ubuntu)"
    echo "             or: sudo yum install jq (CentOS/RHEL)"
  fi
  exit 1
fi
echo "  jq found: $(which jq)"

# --- Step 2: Check/Install Ollama ---
echo "[2/6] Checking for Ollama..."
if command -v ollama &> /dev/null; then
  echo "  Ollama found: $(which ollama)"
else
  echo "  Ollama not found. Installing..."
  if [[ "$OSTYPE" == "darwin"* ]]; then
    if command -v brew &> /dev/null; then
      brew install ollama
    else
      echo "  Homebrew not found. Install Ollama manually from https://ollama.com/download"
      exit 1
    fi
  elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    curl -fsSL https://ollama.com/install.sh | sh
  else
    echo "  Unsupported platform: $OSTYPE"
    echo "  Install Ollama manually from https://ollama.com/download"
    exit 1
  fi
  echo "  Ollama installed successfully."
fi

# --- Step 3: Start Ollama if not running ---
echo "[3/6] Checking Ollama service..."
if curl -sf --max-time 2 http://localhost:11434/api/tags > /dev/null 2>&1; then
  echo "  Ollama is running."
else
  echo "  Starting Ollama..."
  if [[ "$OSTYPE" == "darwin"* ]]; then
    ollama serve &> /dev/null &
    sleep 3
  else
    if command -v systemctl &> /dev/null; then
      sudo systemctl start ollama 2>/dev/null || ollama serve &> /dev/null &
    else
      ollama serve &> /dev/null &
    fi
    sleep 3
  fi

  if curl -sf --max-time 2 http://localhost:11434/api/tags > /dev/null 2>&1; then
    echo "  Ollama started successfully."
  else
    echo "  Could not start Ollama. Start it manually with: ollama serve"
    exit 1
  fi
fi

# --- Step 4: Pull TranslateGemma model ---
echo "[4/6] Pulling TranslateGemma model (4B, ~3.3GB)..."
MODEL_LIST=$(ollama list 2>/dev/null || true)
if echo "$MODEL_LIST" | grep -qi "$MODEL"; then
  echo "  $MODEL is already pulled."
else
  echo "  Downloading $MODEL (this may take a few minutes)..."
  ollama pull "$MODEL"
  echo "  $MODEL pulled successfully."
fi

# --- Step 5: Install hook globally ---
echo "[5/6] Installing hook to ~/.claude/..."

# Create hooks directory
mkdir -p "$HOOKS_DIR"

# Copy hook script
cp "$SOURCE_HOOK" "$INSTALLED_HOOK"
chmod +x "$INSTALLED_HOOK"
echo "  Copied hook to $INSTALLED_HOOK"

# Add hook to settings.json
HOOK_CONFIG='{
  "hooks": {
    "UserPromptSubmit": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/translate-korean.sh",
            "timeout": 25,
            "statusMessage": "Translating Korean input..."
          }
        ]
      }
    ]
  }
}'

if [ -f "$SETTINGS_FILE" ]; then
  # Merge hook config into existing settings
  EXISTING=$(cat "$SETTINGS_FILE")

  # Check if UserPromptSubmit hook already exists
  if echo "$EXISTING" | jq -e '.hooks.UserPromptSubmit' > /dev/null 2>&1; then
    # Check if our hook is already registered
    if echo "$EXISTING" | jq -e '.hooks.UserPromptSubmit[].hooks[] | select(.command | contains("translate-korean"))' > /dev/null 2>&1; then
      echo "  Hook already registered in $SETTINGS_FILE"
    else
      # Append our hook to existing UserPromptSubmit hooks
      UPDATED=$(echo "$EXISTING" | jq '.hooks.UserPromptSubmit += [{"hooks": [{"type": "command", "command": "~/.claude/hooks/translate-korean.sh", "timeout": 25, "statusMessage": "Translating Korean input..."}]}]')
      echo "$UPDATED" > "$SETTINGS_FILE"
      echo "  Added hook to existing $SETTINGS_FILE"
    fi
  else
    # Add hooks key (merge with existing settings)
    UPDATED=$(echo "$EXISTING" | jq '. * {"hooks": {"UserPromptSubmit": [{"hooks": [{"type": "command", "command": "~/.claude/hooks/translate-korean.sh", "timeout": 25, "statusMessage": "Translating Korean input..."}]}]}}')
    echo "$UPDATED" > "$SETTINGS_FILE"
    echo "  Added hook config to $SETTINGS_FILE"
  fi
else
  # Create new settings file
  echo "$HOOK_CONFIG" > "$SETTINGS_FILE"
  echo "  Created $SETTINGS_FILE with hook config"
fi

# --- Step 6: Verify ---
echo "[6/6] Verifying..."
if [ -f "$SCRIPT_DIR/test-translation.sh" ]; then
  chmod +x "$SCRIPT_DIR/test-translation.sh"
  if "$SCRIPT_DIR/test-translation.sh"; then
    echo ""
    echo "=== Setup Complete ==="
  else
    echo ""
    echo "=== Setup Complete (with warnings) ==="
    echo "  The test translation had issues. The hook will still work with"
    echo "  graceful fallback if TranslateGemma is unavailable."
  fi
else
  echo ""
  echo "=== Setup Complete ==="
fi

echo ""
echo "The hook is installed globally. It works in ANY directory with Claude Code."
echo ""
echo "How to use:"
echo "  1. Open Claude Code anywhere: claude"
echo "  2. Type in Korean - it will be automatically translated to English"
echo "  3. Claude shows you the English version so you can learn"
echo "  4. English prompts work as normal with zero overhead"
echo ""
echo "To uninstall:"
echo "  rm ~/.claude/hooks/translate-korean.sh"
echo "  # Then remove the UserPromptSubmit hook from ~/.claude/settings.json"
echo ""
echo "Tips:"
echo "  - First Korean prompt may be slow (~3-8s) while model loads"
echo "  - Keep model loaded: export OLLAMA_KEEP_ALIVE=-1"
echo "  - Use a different model: export OLLAMA_MODEL=translategemma:12b"
