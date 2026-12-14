# Koe (声)

A background-first macOS voice input tool. Press a hotkey, speak, and the corrected text is pasted into whatever app you're using.

For more information, visit the documentation at **[koe.li](https://koe.li)**.

> [!NOTE]
> The **WeType (On-Device / 微信输入法)** offline ASR provider has been removed after receiving a cease-and-desist letter from Tencent regarding WeChat Input Method (微信输入法). Existing users who previously selected WeType should switch to another ASR provider in Settings (such as Apple Speech, MLX, sherpa-onnx, or a cloud provider).

## The Name

**Koe** (声, pronounced "ko-eh") is the Japanese word for *voice*. Written as こえ in hiragana, it's one of the most fundamental words in the language — simple, clear, and direct. That's exactly the philosophy behind this tool: your voice goes in, clean text comes out, with nothing in between. No flashy UI, no unnecessary steps. Just 声 — voice, in its purest form.

## Why Koe?

I tried nearly every voice input app on the market. They were either paid, ugly, or inconvenient — bloated UIs, clunky dictionary management, and too many clicks to do simple things.

Koe takes a different approach:

- **Minimal runtime UI.** Koe stays out of the way with a menu bar item, a small floating status pill with native frosted-glass vibrancy during active sessions, optional post-processing template actions above the result bubble, and an optional built-in settings window when you actually need to configure it.
- **All configuration lives in plain text files** under `~/.koe/`. You can edit them with any text editor, vim, a script, or the built-in settings UI.
- **Dictionary is a plain `.txt` file.** No need to open an app and add words one by one through a GUI. Just edit `~/.koe/dictionary.txt` — one term per line. You can even use Claude Code or other AI tools to bulk-generate domain-specific terms.
- **Changes take effect immediately.** Edit any config file and the new settings are used automatically. ASR, LLM, dictionary, and prompt changes apply on the next hotkey press. Hotkey changes are detected within a few seconds. No restart, no reload button.
- **Tiny footprint.** Even after installation, Koe stays **under 15 MB**, and its memory usage is typically **around 20 MB**. It launches fast, wastes almost no disk space, and stays out of your way.
- **Built with native macOS technologies.** Objective-C handles hotkeys, audio capture, clipboard access, permissions, and paste automation directly through Apple's own APIs.
- **Rust does the heavy lifting.** The performance-critical core runs in Rust, which gives Koe low overhead, fast execution, and strong memory safety guarantees.
- **No Chromium tax.** Many comparable Electron-based apps ship at **200+ MB** and carry the overhead of an embedded Chromium runtime. Koe avoids that entire stack, which helps keep memory usage low and the app feeling lightweight.

## How It Works

1. Press the trigger shortcut (default: **Fn**, configurable). Use `hold` to
   press-and-hold, `toggle` to tap once to start/stop, or `double_tap` to
   double-tap to start and single-tap to stop.
2. Audio streams in real-time to a cloud ASR service (Doubao/豆包 by ByteDance)
3. A floating status pill shows real-time interim recognition text as you speak
4. To skip LLM correction for one dictation, press **Return** or **keypad Enter** as soon as you release the trigger or tap to stop. Koe waits for the final transcript. You can also press Return or click the overlay during correction.
5. By default, Koe pastes the result into the active input field. If you skip correction, you get the original transcript.
6. If overlay templates are enabled, you can optionally click a template or press `1-9` to rewrite the result and copy that variant to the clipboard

ASR provider support:

- **Cloud**: **Doubao (豆包)** and **Qwen (通义)** streaming ASR
- **Local**: **Apple Speech** (macOS 26+, zero-config on-device), **MLX** (Apple Silicon, Qwen3-ASR models), and **sherpa-onnx** (CPU, streaming zipformer models)
- **LLM**: **OpenAI Chat Completions**, **OpenAI Responses**, **Anthropic Messages**, compatible gateways, or **MLX** local models
- **Planned**: future ASR support may include the **OpenAI Transcriptions API**

## Installation

Koe is **Apple Silicon only**. Two prebuilt apps are published per release:
**Koe** (the standard app; cloud + Apple Speech providers) and **Koe MLX**
(adds on-device MLX model support). Both are signed, notarized, and update
themselves via Sparkle.

### Homebrew

```bash
brew install koe --cask
```

### Release

You can also download the latest release directly from GitHub:

- [Download the latest release](https://github.com/missuo/koe/releases/latest)

### App Updates

Koe updates itself in-app via [Sparkle](https://sparkle-project.org/). Each build
variant checks its own appcast feed hosted in this repository:

- **Koe** (standard): `https://raw.githubusercontent.com/missuo/koe/main/docs/appcast.xml`
- **Koe MLX**: `https://raw.githubusercontent.com/missuo/koe/main/docs/appcast-mlx.xml`

Updates are checked automatically every 6 hours (and on demand from the menu bar
with `Check for Updates...`). When a new version is available, Sparkle downloads
the signed, notarized zip, verifies its EdDSA signature against the public key
embedded in the app, and installs it in place — no browser round-trip.

The appcasts (and the legacy `docs/update-feed.json` used by pre-Sparkle builds)
are updated automatically by the release workflow on every tagged release; they
are not edited by hand. See [docs/release-signing.md](docs/release-signing.md)
for the full release pipeline.

### Build from Source

#### Prerequisites

- macOS 14.0+
- Apple Silicon Mac
- Rust toolchain (`rustup`)
- Xcode with command line tools
- [xcodegen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

#### Build

```bash
git clone https://github.com/missuo/koe.git
cd koe

# Generate Xcode project
cd KoeApp && xcodegen && cd ..

# Build the standard app (cloud + Apple Speech)
make build

# Build the MLX app (adds on-device MLX models)
make build-mlx
```

#### Run

```bash
make run
```

Or open the built app directly:

```bash
open ~/Library/Developer/Xcode/DerivedData/Koe-*/Build/Products/Release/Koe.app
```

### Permissions

Koe requires **three core macOS permissions** to function, plus one provider-specific
permission when you use Apple Speech. You'll be prompted to grant them on first launch.
Without any of the three core permissions, Koe cannot complete its main workflow.

| Permission | Why it's needed | What happens without it |
|---|---|---|
| **Microphone** | Captures audio from your mic and streams it to the ASR service for speech recognition. | Koe cannot hear you at all. Recording will not start. |
| **Accessibility** | Simulates a `Cmd+V` keystroke to paste the corrected text into the active input field of any app. | Koe will still copy the text to your clipboard, but cannot auto-paste. You'll need to paste manually. |
| **Input Monitoring** | Listens for the trigger key (default: **Fn**, configurable) globally so Koe can detect when you press/release it, regardless of which app is in the foreground. | Koe cannot detect the hotkey. You won't be able to trigger recording. |
| **Speech Recognition** | Required only when using the Apple Speech provider (macOS 26+). Allows on-device speech recognition. | Other providers (cloud, MLX, sherpa-onnx) work without this permission. |

To grant permissions: **System Settings → Privacy & Security** → enable Koe under the relevant categories above.

Koe may also ask for **Notifications** permission. This is optional and is only used
for warning/error notifications and update-related diagnostics.

## Configuration

All config files live in `~/.koe/` and are auto-generated on first launch. You
can edit them directly, or use the built-in settings window (Setup Wizard) from
the menu bar. The settings window includes tabs for ASR, LLM, Controls, Dictionary,
System Prompt, Templates, and About. The System Prompt tab edits `system_prompt.txt`;
the Templates tab manages prompt-template visibility, ordering, and prompts; advanced
knobs such as `user_prompt.txt`, ASR custom `headers`, and advanced profile fields such as
`no_reasoning_control` and `allow_private_http` remain file-based settings. When a local ASR provider is selected, the ASR tab shows
provider-specific controls: model picker with download/delete for MLX and
Sherpa-ONNX, or language picker with asset status and download for Apple Speech.
The LLM tab supports multiple profiles for OpenAI-compatible APIs, APFEL, and
local MLX models. Selecting MLX shows a model picker with download/status controls
instead of API fields.

```
~/.koe/
├── config.yaml          # Main configuration
├── dictionary.txt       # User dictionary (hotwords + LLM correction)
├── history.db           # Usage statistics (SQLite, auto-created)
├── system_prompt.txt    # LLM system prompt (customizable)
├── user_prompt.txt      # LLM user prompt template (customizable)
└── models/              # Local ASR models
    ├── mlx/
    │   └── Qwen3-ASR-0.6B-4bit/
    │       ├── .koe-manifest.json
    │       └── *.safetensors, config.json, ...
    └── sherpa-onnx/
        └── bilingual-zh-en/
            ├── .koe-manifest.json
            └── *.onnx, tokens.txt, ...
```

### config.yaml

Below is the full configuration with explanations for every field.

#### ASR (Speech Recognition)

Koe uses a provider-based ASR config layout. Built-in providers: **Doubao**, **Qwen**, **Apple Speech** (local, macOS 26+), **MLX** (local, Apple Silicon), and **sherpa-onnx** (local, CPU).

```yaml
asr:
  # ASR provider: "doubao", "qwen", "apple-speech", "mlx", "sherpa-onnx"
  provider: "doubao"

  doubao:
    # WebSocket endpoint. Default uses ASR 2.0 optimized bidirectional streaming.
    # Do not change unless you know what you're doing.
    url: "wss://openspeech.bytedance.com/api/v3/sauc/bigmodel_async"

    # Volcengine credentials — get these from the 火山引擎 console.
    # Go to: https://console.volcengine.com/speech/app → create an app → copy App ID and Access Token.
    app_key: ""          # X-Api-App-Key (火山引擎 App ID)
    access_key: ""       # X-Api-Access-Key (火山引擎 Access Token)

    # Resource ID for billing. Default is the standard duration-based billing plan.
    resource_id: "volc.seedasr.sauc.duration"

    # Connection timeout in milliseconds. Increase if you have slow network.
    connect_timeout_ms: 3000

    # How long to wait for the final ASR result after you stop speaking (ms).
    # If ASR doesn't return a final result within this time, the best available result is used.
    final_wait_timeout_ms: 5000

    # Disfluency removal (语义顺滑). Removes spoken repetitions and filler words like 嗯, 那个.
    # Recommended: true. Set to false if you want raw transcription.
    enable_ddc: true

    # Inverse text normalization (文本规范化). Converts spoken numbers, dates, etc.
    # e.g., "二零二四年" → "2024年", "百分之五十" → "50%"
    # Recommended: true.
    enable_itn: true

    # Automatic punctuation. Inserts commas, periods, question marks, etc.
    # Recommended: true.
    enable_punc: true

    # Two-pass recognition (二遍识别). First pass gives fast streaming results,
    # second pass re-recognizes with higher accuracy. Slight latency increase (~200ms)
    # but significantly better accuracy, especially for technical terms.
    # Recommended: true.
    enable_nonstream: true

    # Optional custom HTTP headers for compatible third-party WS gateways.
    # When set, Koe sends exactly these headers instead of the built-in auth set.
    # headers:
    #   X-Custom-Header: "value"

  # Qwen (DashScope) streaming ASR
  qwen:
    url: "wss://dashscope.aliyuncs.com/api-ws/v1/realtime"
    api_key: ""
    model: "qwen3-asr-flash-realtime"
    language: "zh"
    connect_timeout_ms: 3000
    final_wait_timeout_ms: 5000

    # Optional custom HTTP headers for compatible third-party WS gateways.
    # headers:
    #   X-Custom-Header: "value"

  # Apple Speech local ASR (macOS 26+, system-managed assets)
  apple-speech:
    locale: "zh_CN"                        # available locales depend on system; see Setup Wizard

  # MLX local ASR (Apple Silicon only, requires model download)
  mlx:
    model: "mlx/Qwen3-ASR-0.6B-4bit"    # relative to ~/.koe/models/, or absolute path
    delay_preset: "realtime"              # realtime | agent | subtitle
    language: "auto"                      # auto | zh | en

  # Sherpa-ONNX local ASR (CPU, requires model download)
  sherpa-onnx:
    model: "sherpa-onnx/bilingual-zh-en"  # relative to ~/.koe/models/, or absolute path
    num_threads: 2                         # CPU inference threads
    hotwords_score: 1.5                    # dictionary term boost
    endpoint_silence: 1.2                  # trailing silence for sentence boundary (seconds)
```

Older Koe versions stored Doubao fields directly under `asr:`. Current builds
migrate that flat format into the provider-based v2 layout automatically.

#### LLM (Text Correction)

After ASR, the transcript is sent to an LLM for correction (capitalization,
spacing, terminology, filler word removal). Koe stores multiple LLM profiles and
uses `llm.active_profile` to choose the endpoint for correction.

- **OpenAI Chat Completions** — OpenAI and compatible cloud/self-hosted endpoints
- **OpenAI Responses** — the native Responses API used by current OpenAI text and reasoning models
- **Anthropic Messages** — the native Claude Messages API, including Anthropic-compatible gateways
- **APFEL** — an OpenAI-compatible local endpoint preset at `http://127.0.0.1:11434/v1`
- **MLX** (Apple Silicon only) — fully offline local inference using Qwen3 models, no API key required

All remote profiles, including APFEL, share the LLM HTTP client across sessions
with HTTP/2 support and connection pooling for lower latency. Requests and
authentication are encoded using the selected protocol; responses collect only
visible text and ignore reasoning, thinking, and tool blocks. Model IDs are not
hard-coded, so any text-output model accepted by the selected API can be entered
or chosen from its `/models` endpoint. Specialized image, audio, embedding, and
moderation models are not text-correction models. MLX profiles run on-device via
the KoeMLX Swift package.

Koe does not install, start, restart, or choose a port for APFEL. Install and
start APFEL separately with `apfel --serve` or `apfel service install/start`,
then select the APFEL profile in Koe.

```yaml
llm:
  # Set to false to skip LLM correction and paste raw ASR output directly.
  enabled: true

  # Built-ins: openai, openai-responses, anthropic, apfel, and mlx.
  active_profile: "openai"

  # LLM sampling parameters. temperature: 0 = deterministic, best for correction tasks.
  # These are global correction parameters shared by all profiles.
  temperature: 0
  top_p: 1

  # LLM request timeout in milliseconds.
  timeout_ms: 8000

  # Max tokens in LLM response. 1024 is plenty for voice input correction.
  max_output_tokens: 1024

  # How many dictionary entries to include in the LLM prompt.
  # 0 = send all entries (recommended for dictionaries under ~500 entries).
  # Set a limit if your dictionary is very large and you want to reduce prompt size.
  dictionary_max_candidates: 0

  # Paths to prompt files, relative to ~/.koe/.
  # Edit these files to customize how the LLM corrects text.
  system_prompt_path: "system_prompt.txt"
  user_prompt_path: "user_prompt.txt"

  profiles:
    openai:
      name: "OpenAI Chat Completions"
      provider: "openai"
      api_protocol: "openai_chat"
      base_url: "https://api.openai.com/v1"
      api_key: ""          # supports ${LLM_API_KEY}
      model: "gpt-5.4-nano"
      endpoint_path: "/chat/completions"
      max_token_parameter: "max_completion_tokens"
      no_reasoning_control: "none"

    openai-responses:
      name: "OpenAI Responses"
      provider: "openai"
      api_protocol: "openai_responses"
      base_url: "https://api.openai.com/v1"
      api_key: ""          # supports ${LLM_API_KEY}
      model: "gpt-5.4-nano"
      endpoint_path: "/responses"
      max_token_parameter: "max_completion_tokens"
      no_reasoning_control: "none"

    anthropic:
      name: "Anthropic Messages"
      provider: "anthropic"
      api_protocol: "anthropic_messages"
      base_url: "https://api.anthropic.com/v1"
      api_key: ""          # supports ${ANTHROPIC_API_KEY}
      model: ""            # choose or enter any text-capable Claude model
      endpoint_path: "/messages"
      max_token_parameter: "max_tokens"
      no_reasoning_control: "none"

    apfel:
      name: "APFEL"
      provider: "apfel"
      api_protocol: "openai_chat"
      base_url: "http://127.0.0.1:11434/v1"
      api_key: ""          # APFEL does not require an API key by default
      model: "apple-foundationmodel"
      endpoint_path: "/chat/completions"
      max_token_parameter: "max_tokens"
      no_reasoning_control: "none"

    mlx:
      name: "MLX Local"
      provider: "mlx"
      mlx:
        model: "mlx/Qwen3-0.6B-4bit"  # relative to ~/.koe/models/, or absolute path
```

Remote LLM endpoints must use `https://`; plain `http://` is accepted only for
`localhost` / `127.0.0.1` / `::1`. To use an HTTP-only server on your own
network (e.g. `http://192.168.1.10:8000/v1`), add `allow_private_http: true` to
that profile. The opt-in only covers private-network hosts — RFC 1918
addresses, Tailscale/CGNAT `100.64.0.0/10`, link-local, IPv6 unique-local, and
`*.local` names — never public hosts or other DNS names.

> **Warning:** with `allow_private_http` enabled, the API key and your
> transcribed speech travel unencrypted and can be read by anyone on that
> network. Only enable it for networks you trust (a VPN such as Tailscale
> already encrypts traffic between your devices).

#### Feedback (Sound Effects)

```yaml
feedback:
  start_sound: false   # Play sound when recording starts
  stop_sound: false    # Play sound when recording stops
  error_sound: false   # Play sound on errors
```

#### Hotkey

```yaml
hotkey:
  # Trigger shortcut for voice input.
  # Options: fn | left_option | right_option | left_command | right_command | left_control | right_control
  # You can also use a raw macOS keycode number such as 96 (F5) or 122 (F1),
  # or a normalized key combo such as "command+shift+49",
  # or a mouse button such as "mouse_button_4" (Back) or "mouse_button_5" (Forward).
  trigger_key: "fn"
  trigger_mode: "hold"  # "hold" | "toggle" | "double_tap"
```

| Option | Key | Notes |
|---|---|---|
| `fn` | Fn/Globe key | Default. Works on all Mac keyboards |
| `left_option` | Left Option | Good alternative if Fn is remapped |
| `right_option` | Right Option | Least likely to conflict with shortcuts |
| `left_command` | Left Command | May conflict with system shortcuts |
| `right_command` | Right Command | Less conflict-prone than left Command |
| `left_control` | Left Control | Available on all Mac keyboards |
| `right_control` | Right Control | Only on full-size/external keyboards |
| `mouse_button_4` | Mouse side button (Back) | Also `mouse_button_3` (middle), `mouse_button_5` (Forward), and higher. Left/right click can't be used |

Hotkey changes take effect automatically within a few seconds. Koe now uses a
single trigger shortcut model:

- `hold`: press-and-hold to record, release to stop
- `toggle`: tap once to start, tap again to stop
- `double_tap`: double-tap to start, then tap once to stop. This is especially
  useful with `left_command` or `right_command`; Command-key combinations such
  as Command-C do not count toward the double-tap gesture.

You can choose a named modifier key, a raw macOS keycode, or record a custom
shortcut combination directly in the Controls pane. Recorded combinations are
normalized in config and shown with friendly labels in the menu bar and settings
UI instead of raw numeric key values.

#### Dictionary

```yaml
dictionary:
  path: "dictionary.txt"  # Relative to ~/.koe/
```

### Dictionary

The dictionary serves two purposes:

1. **ASR hotwords** — sent to the speech recognition engine to improve accuracy for specific terms
2. **LLM correction** — included in the prompt so the LLM prefers these spellings and terms

Edit `~/.koe/dictionary.txt`:

```
# One term per line. Lines starting with # are comments.
Cloudflare
PostgreSQL
Kubernetes
GitHub Actions
VS Code
```

#### Bulk-Generating Dictionary Terms

Instead of typing terms one by one, you can use AI tools to generate domain-specific vocabulary. For example, with [Claude Code](https://claude.com/claude-code):

```
You: Add common DevOps and cloud infrastructure terms to my dictionary file at ~/.koe/dictionary.txt
```

Or with a simple shell command:

```bash
# Append terms from a project's codebase
grep -roh '[A-Z][a-zA-Z]*' src/ | sort -u >> ~/.koe/dictionary.txt

# Append terms from a package.json
jq -r '.dependencies | keys[]' package.json >> ~/.koe/dictionary.txt
```

Since the dictionary is just a text file, you can version-control it, share it across machines, or script its maintenance however you like.

### Prompts

The LLM correction behavior is fully customizable via two prompt files:

- **`~/.koe/system_prompt.txt`** — defines the correction rules (capitalization, spacing, punctuation, filler word removal, etc.)
- **`~/.koe/user_prompt.txt`** — template that assembles the ASR output, interim history, and dictionary into the final LLM request

The Setup Wizard edits `system_prompt.txt` directly. `user_prompt.txt` is still
supported, but it is an advanced manual-edit file rather than a first-class UI pane.

Available template placeholders in `user_prompt.txt`:

| Placeholder | Description |
|---|---|
| `{{asr_text}}` | The final ASR transcript text |
| `{{interim_history}}` | ASR interim revision history — shows how the transcript changed over time, helping the LLM identify uncertain words |
| `{{dictionary_entries}}` | Filtered dictionary entries for LLM context |

#### Prefix-cache-friendly ordering

The built-in user prompt places the dictionary before interim history and the
final ASR transcript. For providers that reuse exact prompt prefixes, this can
extend cache reuse when the rendered dictionary block stays unchanged. The
benefit is strongest with the default `dictionary_max_candidates: 0` and a
stable dictionary. If a positive candidate limit filters and reorders a larger
dictionary for each transcript, the rendered dictionary itself becomes dynamic
and the cache benefit may be smaller.

DeepSeek enables exact-prefix caching automatically. OpenAI applies prompt
caching only for eligible models and requests. For the Anthropic protocol, Koe
sends `cache_control` breakpoints automatically: one on the system prompt and
one at the end of the stable head of the user prompt (everything before the
first `{{asr_text}}` / `{{interim_history}}` placeholder, which covers the
dictionary in the default field order). Anthropic silently skips caching when
the prefix is below the model's minimum cacheable length, and cache writes are
billed at a small premium over plain input tokens, so short prompts simply
behave as before. Local MLX models do not use a remote prompt cache.

Koe never overwrites an existing `~/.koe/user_prompt.txt`. Existing users who
want this ordering must update that file manually so the fields appear as
dictionary, interim history, then final ASR transcript. Koe will use the new
order automatically only when creating a missing prompt file.

The default prompts are tuned for software developers working in mixed Chinese-English, but you can adapt them for any language or domain.
If either prompt file is missing or empty, Koe falls back to the built-in defaults
compiled into `koe-core`.

### Prompt Templates

Koe can optionally keep the overlay visible after the default correction and show
rewrite templates above the result bubble. The Templates pane lets you add, edit,
remove, reorder, and enable or disable up to 9 templates.

```yaml
llm:
  prompt_templates_enabled: true

prompt_templates:
  - name: "翻译英文"
    enabled: true
    shortcut: 1
    system_prompt: "将用户的语音输入翻译为流畅的英文。保持原意，不要添加额外内容。只输出翻译结果。"

  - name: "邮件润色"
    enabled: true
    shortcut: 2
    system_prompt: "将用户的语音输入整理为简洁、礼貌、自然的英文邮件内容。只输出最终邮件正文。"
```

- `llm.prompt_templates_enabled` is the global switch for showing template buttons in the overlay.
- `enabled` controls whether a specific template is shown.
- `shortcut` is the contextual overlay slot (`1-9`) after reordering.
- `system_prompt` and `system_prompt_path` are mutually exclusive.

After the normal correction is pasted, you can hover or click a template button,
or press `1-9`, to run a second-pass rewrite. Rewrite results are copied to the
clipboard instead of being auto-pasted, so you can decide whether to use them.

## Usage Statistics

Koe automatically tracks your voice input usage in a local SQLite database at `~/.koe/history.db`. You can view a summary directly in the menu bar dropdown — it shows total characters, words, recording time, session count, and input speed.

### Database Schema

```sql
CREATE TABLE sessions (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    timestamp INTEGER NOT NULL,   -- Unix timestamp
    duration_ms INTEGER NOT NULL, -- Recording duration in milliseconds
    text TEXT NOT NULL,            -- Final transcribed text
    char_count INTEGER NOT NULL,  -- CJK character count
    word_count INTEGER NOT NULL   -- English word count
);
```

### Querying Your Data

You can query the database directly with `sqlite3`:

```bash
# View all sessions
sqlite3 ~/.koe/history.db "SELECT * FROM sessions ORDER BY timestamp DESC LIMIT 10;"

# Total stats
sqlite3 ~/.koe/history.db "SELECT COUNT(*) as sessions, SUM(duration_ms)/1000 as total_seconds, SUM(char_count) as chars, SUM(word_count) as words FROM sessions;"

# Daily breakdown
sqlite3 ~/.koe/history.db "SELECT date(timestamp, 'unixepoch', 'localtime') as day, COUNT(*) as sessions, SUM(char_count) as chars, SUM(word_count) as words FROM sessions GROUP BY day ORDER BY day DESC;"
```

You can also build your own dashboard or visualization on top of this database — it's just a standard SQLite file.

## Local ASR

Koe supports three on-device speech recognition providers:

- **Apple Speech** (macOS 26+) — uses Apple's built-in SpeechAnalyzer. Select the provider and language in the Setup Wizard — speech assets are managed by macOS and downloaded automatically on first use (or manually via the Setup Wizard). No API key needed. Dictionary entries are automatically passed as contextual strings for vocabulary bias.
- **MLX** (Apple Silicon) — runs Qwen3-ASR models via the MLX framework. Requires model download (~680 MB–2.5 GB).
- **sherpa-onnx** (CPU) — runs streaming zipformer models. Requires model download (~189 MB–735 MB).

MLX and sherpa-onnx models are managed through `.koe-manifest.json` files under `~/.koe/models/`. You can manage them in two ways:

1. **Setup Wizard** — select a local provider in the ASR tab, pick a model from the dropdown, and click the download button. Progress is shown inline with a progress bar.
2. **Koe CLI** — command-line model management (see below).

### Koe CLI

The `koe` CLI tool manages local models:

```bash
# List all discovered models and their status
koe model list

# Download a model
koe model pull mlx/Qwen3-ASR-0.6B-4bit

# Check model status
koe model status mlx/Qwen3-ASR-0.6B-4bit

# Remove downloaded files (keeps manifest for re-download)
koe model remove mlx/Qwen3-ASR-0.6B-4bit

# Generate manifest from a HuggingFace repo
koe manifest generate mlx-community/Qwen3-ASR-0.6B-4bit \
    --provider mlx --description "Qwen3 ASR 0.6B 4-bit"
```

### Available Models

**MLX ASR (Apple Silicon)**:
- `mlx/Qwen3-ASR-0.6B-4bit` — Qwen3 ASR 0.6B 4-bit (~680 MB, fast)
- `mlx/Qwen3-ASR-1.7B-4bit` — Qwen3 ASR 1.7B 4-bit (~1.5 GB, higher accuracy)
- `mlx/Oruk-Fourier-2B-8bit` — Oruk Fourier 2B 8-bit (~2.5 GB, English only, CC BY-NC 4.0)

**MLX LLM (Apple Silicon)**:
- `mlx/Qwen3-0.6B-4bit` — Qwen3 LLM 0.6B 4-bit (~335 MB, fast)
- `mlx/Qwen3-1.7B-4bit` — Qwen3 LLM 1.7B 4-bit (~938 MB, higher accuracy)

**sherpa-onnx (CPU)**:
- `sherpa-onnx/bilingual-zh-en` — Bilingual Chinese-English (~189 MB)
- `sherpa-onnx/multilingual-8lang` — 8-language multilingual (~322 MB)
- `sherpa-onnx/zh-xlarge` — Chinese extra-large (~735 MB, best accuracy)

### Fully Offline Mode

When both ASR and LLM are set to local MLX providers, Koe runs entirely on-device with no network access required — ideal for privacy-sensitive use cases. GPU memory usage depends on the model combination:

- **Lightest** (ASR 0.6B + LLM 0.6B): ~1.2 GB — runs comfortably on any Apple Silicon Mac
- **Heaviest** (ASR 1.7B + LLM 1.7B): ~2.9 GB — still fits easily in 8 GB unified memory

APFEL also runs the model outside Koe and exposes it through a local
OpenAI-compatible HTTP endpoint. Koe only calls that endpoint; it does not manage
the APFEL service lifecycle.

### Model Manifest

Each model directory contains a `.koe-manifest.json` describing the model and its files:

```json
{
  "provider": "mlx",
  "mode": "asr",
  "description": "Qwen3 ASR 0.6B 4-bit (fast, lightweight)",
  "repo": "mlx-community/Qwen3-ASR-0.6B-4bit",
  "files": [
    {"name": "config.json", "size": 7187, "sha256": "...", "url": "https://huggingface.co/..."}
  ]
}
```

The `mode` field (`"asr"` or `"llm"`) determines where the model appears in the Setup Wizard.

Default manifests are installed automatically on first launch. `koe model pull` downloads the actual model files using the URLs and verifies them with sha256 checksums.

## AI-Assisted Setup

Koe provides a skill that works with any AI coding agent (Claude Code, Codex, etc.) to guide you through the entire setup process interactively.

### Install the Skill

```bash
npx skills add missuo/koe
```

The command will let you choose which AI coding tool to install the skill for.

### What It Does

Once installed, the `koe-setup` skill will:

1. Check your installation and permissions
2. Walk you through ASR and LLM credential setup
3. Ask about your profession and generate a **personalized dictionary** tailored to your domain
4. Customize the **system prompt** based on your use case
5. Help you configure the trigger key and sound feedback

This is especially useful for first-time users who want a guided, interactive setup experience.

## Build Variants

Koe ships two Xcode schemes (both Apple Silicon):

| Scheme | App | Zip | Idle Memory | Description |
|--------|-----|-----|--------|-------------|
| **Koe** | ~19 MB | ~7 MB | ~13 MB | Standard app. Cloud + Apple Speech only. |
| **Koe-MLX** | ~86 MB | ~24 MB | ~40 MB | Adds on-device MLX model support. All providers. |

```bash
# Standard app (default; cloud + Apple Speech only)
make build

# MLX app (adds local MLX models)
make build-mlx
```

The standard app excludes MLX and sherpa-onnx, producing a smaller app that doesn't require downloading on-device ASR models (~189 MB–1.5 GB) — for most users this is the right choice. Cloud providers (Doubao, Qwen) work on supported macOS versions; Apple Speech requires macOS 26+.

Local ASR providers are controlled by Rust feature flags in `koe-core/Cargo.toml`: `mlx`, `apple-speech`, `sherpa-onnx` (all enabled by default). Each Xcode scheme passes the appropriate `--features` flags to `cargo build`.

## Architecture

Koe is built as a native macOS app with two layers:

- **Objective-C shell** — handles macOS integration: hotkey detection, audio capture, clipboard management, paste simulation, menu bar UI, and usage statistics (SQLite)
- **Rust core library** — handles ASR, OpenAI Chat/Responses and Anthropic Messages LLM correction, local MLX inference, config/model management, transcript aggregation, and session orchestration
- **Swift KoeMLX package** — bridges MLX inference to Rust via C FFI for on-device ASR (Qwen3-ASR) and LLM text correction (Qwen3) on Apple Silicon
- **Swift KoeAppleSpeech package** — bridges Apple's SpeechAnalyzer to Rust via C FFI for zero-config on-device ASR (macOS 26+)

The two layers communicate via C FFI (Foreign Function Interface). The Rust core is compiled as a static library (`libkoe_core.a`) and linked into the Xcode project.

```
┌──────────────────────────────────────────────────┐
│  macOS (Objective-C)                             │
│  ┌──────────┐ ┌──────────┐ ┌───────────────────┐│
│  │ Hotkey   │ │ Audio    │ │ Clipboard + Paste ││
│  │ Monitor  │ │ Capture  │ │                   ││
│  └────┬─────┘ └────┬─────┘ └────────▲──────────┘│
│       │             │                │           │
│  ┌────▼─────────────▼────────────────┴─────────┐ │
│  │           SPRustBridge (FFI)                 │ │
│  └────────────────┬────────────────────────────┘ │
│                   │                              │
│  ┌────────────────┴───────┐  ┌────────────────┐  │
│  │ Menu Bar + Status Bar  │  │ History Store  │  │
│  │ (SPStatusBarManager)   │  │ (SQLite)       │  │
│  └────────────────────────┘  └────────────────┘  │
└───────────────────┼──────────────────────────────┘
                    │ C ABI
┌───────────────────▼──────────────────────────────┐
│  Rust Core (libkoe_core.a)                       │
│  ┌──────────────────────────┐ ┌────────────────┐  │
│  │ ASR Providers            │ │ Config + Dict  │  │
│  │ ┌────────┐ ┌───────────┐ │ │ + Prompts      │  │
│  │ │ Doubao │ │ Qwen      │ │ │ + Models       │  │
│  │ │ (WS)   │ │ (WS)      │ │ └────────────────┘  │
│  │ ├────────┤ ├───────────┤ │ ┌────────────────┐  │
│  │ │ MLX    │ │ sherpa-   │ │ │ LLM            │  │
│  │ │ (FFI)  │ │ onnx(CPU) │ │ │ HTTP or MLX    │  │
│  │ ├────────┤ ├───────────┤ │ └───────▲────────┘  │
│  │ │ Apple  │ │           │ │                     │
│  │ │ Speech │ │           │ │                     │
│  │ └────────┘ └───────────┘ │                     │
│  └──────────┬───────────────┘         │           │
│  ┌──────────▼─────────────────────────┴────────┐  │
│  │ TranscriptAggregator                        │  │
│  │ (interim → definite → final + history)      │  │
│  └─────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────┘
```

### ASR Pipeline

Cloud providers (Doubao, Qwen):

1. Audio streams via WebSocket to the cloud ASR service
2. First-pass streaming results arrive in real-time (`Interim` events) and are displayed in the overlay
3. Second-pass re-recognition confirms segments with higher accuracy (`Definite` events)

Local providers (Apple Speech, MLX, sherpa-onnx):

1. Audio is processed on-device — Apple Speech via SpeechAnalyzer (macOS 26+), MLX via Swift FFI on Apple Silicon, sherpa-onnx via a dedicated CPU worker thread
2. Streaming results are emitted through the same `Interim`/`Definite`/`Final` event model

All providers:

4. `TranscriptAggregator` merges all results and tracks interim revision history
5. Final transcript + interim history + dictionary are sent to the LLM for correction (cloud API or local MLX)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for commit conventions, PR guidelines, and the full contributor workflow.

## Contributors

[![Contributors](https://contrib.rocks/image?repo=missuo/koe)][contributors]

[contributors]: https://github.com/missuo/koe/graphs/contributors

- Vincent Yang — creator and maintainer
- Zhang Erning ([@erning](https://github.com/erning)) — local ASR stack (MLX + sherpa-onnx), Apple Speech provider, local MLX LLM, Koe-lite build variant, and a large body of core/runtime fixes
- luolei ([@foru17](https://github.com/foru17)) — 1.0.14 release cycle: prompt templates, shortcut workflow, overlay diff animation, and settings/overlay interaction polish
- Davy ([@thedavidweng](https://github.com/thedavidweng)) — multi-profile LLM system, configurable LLM invert modifier, NSAlert-based permission prompts, and audio/logging fixes
- hyspace ([@hyspace](https://github.com/hyspace)) — LLM HTTP client reuse and HTTP/2, connection warm-up, and GPT-5 reasoning effort handling
- Macyou ([@nmvr2600](https://github.com/nmvr2600)) — Qwen ASR provider
- Simon Mau ([@simonxmau](https://github.com/simonxmau)) — auto-wrapping interim transcription display and jitter fixes

## License

MIT
