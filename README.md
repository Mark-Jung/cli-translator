# cli-translator

Type in Korean. Claude responds in English and shows you what you said.

A [Claude Code hook](https://code.claude.com/docs/en/hooks) that translates Korean prompts to English using [TranslateGemma](https://blog.google/innovation-and-ai/technology/developers-tools/translategemma/) running locally via [Ollama](https://ollama.com). Zero API cost.

## What It Does

When you type in Korean, Claude starts every response by showing you the English translation:

```
You:    이 테스트가 왜 실패하는지 확인해줘

Claude: > In English: Please help me understand why this test is failing.

        Looking at the test output...
```

English prompts pass through with zero overhead.

## Install

```bash
git clone https://github.com/Mark-Jung/cli-translator.git
cd cli-translator
./scripts/setup.sh
```

The setup script:
- Installs [Ollama](https://ollama.com) if not present
- Pulls TranslateGemma 4B (~3.3GB)
- Installs the hook globally to `~/.claude/` so it works in **any project**

Then use Claude Code anywhere:

```bash
claude
```

## Requirements

- macOS or Linux
- ~4GB disk space for the translation model
- [jq](https://jqlang.github.io/jq/) (installed via Homebrew on most Macs)

## Performance

| Scenario | Latency |
|----------|---------|
| English prompt | 0ms |
| Korean prompt (model warm) | ~2s |
| Korean prompt (cold start) | ~5s (first prompt only) |

## Configuration

| Environment Variable | Default | Description |
|---------------------|---------|-------------|
| `OLLAMA_URL` | `http://localhost:11434` | Ollama API endpoint |
| `OLLAMA_MODEL` | `translategemma` | Model (`translategemma:12b` for better quality) |
| `OLLAMA_TIMEOUT` | `15` | Max seconds for translation |
| `OLLAMA_KEEP_ALIVE` | `5m` | Set to `-1` to keep model loaded permanently |

## How It Works

```
Korean prompt → UserPromptSubmit hook → Korean detected?
                                         ├─ No  → exit (0ms)
                                         └─ Yes → TranslateGemma (Ollama) → English injected as context
                                                  → Claude shows translation + responds in English
```

The hook is a bash script at `~/.claude/hooks/translate-korean.sh` registered in `~/.claude/settings.json`. It:

1. Reads the prompt, checks for Korean characters (`[가-힣ㄱ-ㅎㅏ-ㅣ]`)
2. Calls Ollama's API with the TranslateGemma prompt template
3. Injects the English translation as context with an instruction for Claude to show it

If Ollama isn't running or translation fails, it falls back gracefully -- Claude understands Korean natively and will still show an English translation.

## Uninstall

```bash
rm ~/.claude/hooks/translate-korean.sh
```

Then remove the `UserPromptSubmit` hook entry from `~/.claude/settings.json`.

## Benchmarks

Run `./scripts/benchmark.sh` to test translation quality and latency on your machine.
