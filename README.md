# Visual Terminal Code

**A terminal-native, AI-integrated development environment.**

Visual Terminal Code (`tcode`) combines a visual source editor, filesystem explorer, native system terminals, autonomous coding agents, contextual inline autocomplete and persistent project memory into a single terminal application.

Built with OpenTUI and Bun. No Electron, browser, Node.js installation or external IDE required.

## Installation

Install directly from GitHub:

```bash
curl -fsSL https://raw.githubusercontent.com/robit-man/visual-terminal-code/main/code.sh -o /tmp/tcode-install.sh && bash /tmp/tcode-install.sh --setup-only
```

Then launch from any directory:

```bash
tcode
```

If your shell cannot locate `tcode`, add the user executable directory to your PATH:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

The installer automatically provisions Bun, OpenTUI and required system dependencies. Subsequent launches reuse the installed runtime.

Linux x86-64 and ARM64 are targeted. Internet access is required for initial installation.

Alternatively, download and launch the standalone script directly:

```bash
bash code.sh
```

## Usage

Open the current working directory:

```bash
tcode
```

Open a specific project:

```bash
tcode ~/projects/my-project
```

Start a new project:

```bash
mkdir my-project
cd my-project
tcode
```

Previously opened directories automatically restore their saved workspace configuration, agent sessions, task plans and associated memory.

## Interface

```text
 File  Edit  View  Search  Git  Terminal  Agent
 /workspace    │ main.py   utils.py   +    │ +  Agent sessions
               │                          │
 ▾ src         │ 1  import torch          │ [ Manual approve ]
   main.py     │ 2                        │ ollama: model
   utils.py    │ 3  def index_files():    │
 ▸ tests       │ 4      ...               │ ▸ Reasoning
 ▸ .venv       │                          │ ▸ Read file: main.py
 README.md     │                          │ ▸ Ran shell: pytest
               ├──────────────────────────┤
               │ + | - x [shell 1]        │ Implementation complete.
               │                          │
               │ $                        ├──────────────────────
               │                          │ Ask about the project...
               │                          │ [ Send ]
               │                          │ Ctx 4,096/32,768
```

The interface uses minimal grayscale styling, connected draggable pane boundaries, colored source syntax and native terminal output.

## Features

### Development environment

- Interactive filesystem explorer with automatic refresh.
- File and directory drag-and-drop with live relocation previews.
- Hidden-file visibility controls.
- File creation, deletion, importing and workspace navigation.
- Multiple editor tabs and recursively split editor panes.
- Syntax highlighting, undo/redo, search and atomic file saves.
- Git status, diffs, staging, unstaging and commits.
- Mouse-driven pane resizing and contextual modal dialogs.
- Native host terminal sessions with independent tabs and split panes.

### Native terminal access

Integrated terminals run directly on the host system under the current user account.

Existing executables, shell configuration, environment variables and authentication are inherited, allowing existing installations of tools such as:

- Codex
- Claude Code
- OpenCode
- Git
- Docker
- Python
- Ollama

No separate container or isolated shell environment is required.

### Autonomous coding agents

The integrated agent can inspect, create, modify and verify project implementations directly.

Capabilities include:

- Adaptive planning and persistent task tracking.
- Automatic source file creation and modification.
- Unified patch application.
- Raw shell command execution.
- Repository inspection and code search.
- Symbol and dependency discovery.
- Git diff inspection.
- Streaming responses, tool calls and shell output.
- Expandable provider-exposed reasoning traces.
- Active steering during execution.
- Multiple persistent agent conversations.
- Context-aware memory retrieval and compaction.

Agent execution has no fixed tool-round limit. Repeated-grounding detection helps prevent stalled agents from continuously inspecting the same environment without making implementation progress.

### Inference providers

Visual Terminal Code supports local and remote inference through Ollama and OpenRouter.

| Provider | Agent | Autocomplete | Tool calling |
|---|---|---|---|
| Ollama | Supported | Supported | Model dependent |
| OpenRouter | Supported | Supported | Model dependent |

Models can be selected directly from the Agent menu.

### Ollama

Use an existing local or remote Ollama instance:

```bash
OLLAMA_HOST=http://localhost:11434 \
OPENWORK_MODEL=your-model \
tcode
```

Ollama and model weights must be installed separately.

A different model can be assigned specifically to autocomplete:

```bash
OPENWORK_MODEL=your-agent-model \
OPENWORK_COMPLETION_MODEL=your-completion-model \
OPENWORK_AUTOCOMPLETE=1 \
tcode
```

### OpenRouter

Configure an OpenRouter API key:

```bash
read -rsp "OpenRouter API key: " OPENROUTER_API_KEY
echo
export OPENROUTER_API_KEY
```

Launch:

```bash
OPENWORK_PROVIDER=openrouter tcode
```

Select an available model through the Agent menu.

## AI autocomplete

Inline autocomplete provides a Copilot-style editing experience using configurable local or remote models.

Suggestions stream directly into the editor as dimmed ghost text. A cursor-adjacent animated indicator shows when inference is active.

- Tab accepts the current suggestion.
- Escape dismisses the suggestion.
- Ctrl+Space explicitly requests completion.
- Ctrl+S saves accepted changes.
- Continued typing invalidates outdated predictions.

Autocomplete incorporates:

- Source code surrounding the cursor.
- Unsaved editor content.
- Imported and importing files.
- Project structure.
- README files and package manifests.
- Recent edits.
- Ongoing agent conversations and development intent.

Autocomplete and conversational agents share relevant project context, allowing ongoing architectural discussions to influence subsequent code predictions.

Autocomplete supports fast single-request inference and read-only tool-assisted contextual retrieval.

Reasoning can be independently configured to Off, Low, Medium, High or model default, subject to provider support.

When enabled with Ollama, the selected completion model is preloaded into memory to reduce cold-start latency.

## Agent approval policies

| Policy | Behavior |
|---|---|
| Manual | Request approval for shell and patch execution |
| Approve once | Authorize the current operation |
| Approve always | Authorize subsequent calls of that tool within the session |
| Auto | Automatically authorize shell and patch execution |

Approval preferences are persisted independently for each workspace and agent session.

Direct conversational-agent file edits are applied automatically and saved to disk, with conflict protection for unsaved editor changes. Inline autocomplete remains read-only until accepted.

**Security notice:** Shell execution is not sandboxed. Automatic approval grants the agent the operating system permissions of the launching user. Only enable it in trusted environments.

## Agent architecture

```text
User objective / steering
            |
            v
    Adaptive planning
            |
            v
    Persistent task state
            |
            v
    Context assembly <---------- Durable memory
            |                          ^
            v                          |
    Model inference                    |
            |                          |
            v                          |
    Tool execution --------------------+
            |
            v
    Evidence and progress
            |
            +------> Continue execution
            |
            v
    Verification / completion
```

Simple requests can proceed directly to execution. Complex tasks receive an advisory planning pass before implementation.

The execution harness maintains task objectives, completed steps, outstanding requirements, blockers and verification evidence independently of the model's context window.

Interrupted tasks can be resumed by reopening the associated session and entering `continue`.

## Persistent memory

Visual Terminal Code uses a hierarchical memory architecture designed for long-running agent tasks and constrained model context windows.

| Memory layer | Purpose |
|---|---|
| System context | Instructions and tool contracts |
| Working context | Immediate execution state and relevant source |
| Task context | Objectives, plans, progress and outstanding requirements |
| Consolidated memory | Historical findings, decisions and checkpoints |
| Durable artifacts | Searchable conversations, plans and tool results |

Rather than continuously injecting an expanding conversation history, the context manager selectively retains relevant information and offloads older observations into persistent artifacts.

Memory features include:

- Context-budget-aware admission.
- Automatic observation masking and compaction.
- Content-addressed artifact storage.
- Structured task checkpoints.
- Evidence-linked plan tracking.
- BM25-style lexical retrieval.
- Optional semantic embedding retrieval.
- Reciprocal rank fusion.
- Persistent vector caching.
- Model-assisted semantic consolidation.
- Paginated artifact recall.

### Semantic memory

Enable semantic retrieval using an installed Ollama embedding model:

```bash
OPENWORK_MEMORY_EMBED_MODEL=nomic-embed-text tcode
```

Lexical retrieval remains available if the embedding service is unavailable.

The agent can access historical information through dedicated memory tools:

| Tool | Purpose |
|---|---|
| `memory_search` | Retrieve relevant historical artifacts |
| `memory_read` | Inspect stored evidence |
| `memory_note` | Persist significant findings |
| `plan_update` | Update tracked task progress |

This memory architecture is informed by research into hierarchical agent memory, externalized context management, observation masking and hybrid retrieval.

## Context management

The agent interface exposes context occupancy, available capacity, output reservations, cumulative token usage, memory artifact count and tracked task progress.

Context is dynamically compacted before inference to accommodate the configured model window.

To explicitly allocate a larger context window:

```bash
OPENWORK_CONTEXT_LIMIT=32768 tcode
```

For larger supported models:

```bash
OPENWORK_CONTEXT_LIMIT=131072 tcode
```

Actual context capacity depends on the model, provider and available system or GPU memory.

Token occupancy is estimated before inference and calibrated using provider-reported consumption where available.

## Workspace persistence

Each project is identified by its canonical absolute directory path.

Reopening a workspace restores:

- Agent sessions and conversation history.
- Active session and tracked task.
- Selected inference provider and models.
- Autocomplete configuration.
- Reasoning preferences.
- Tool approval settings.
- Main pane dimensions and visibility.
- Hidden-file visibility.
- Durable memory and historical execution evidence.

Local state is stored outside the project repository:

```text
~/.local/state/openwork-ide/
├── workspaces/
├── sessions/
└── memory/
    └── <workspace-hash>/
        └── <session-hash>/
            ├── plan.json
            ├── <artifact-hash>.json
            └── vectors-<model-hash>.json
```

State is isolated by workspace and agent session. It is stored locally with owner-only permissions, but is not encrypted.

Reinstalling or upgrading the application does not require deleting workspace state.

## Keyboard shortcuts

| Shortcut | Action |
|---|---|
| F1 | Command palette |
| F2 | Focus explorer |
| F3 | Focus editor |
| F4 | Focus terminal |
| F5 | Focus agent |
| F6 | Restart active terminal |
| F10 | Quit |
| Ctrl+P | Quick file search |
| Ctrl+O | Open file |
| Ctrl+Shift+O | Open folder |
| Ctrl+S | Save |
| Ctrl+N | New file |
| Ctrl+W | Close editor tab |
| Ctrl+G | Search workspace |
| Ctrl+F | Find in file |
| Ctrl+Space | Generate autocomplete |
| Tab | Accept inline completion |
| Delete | Delete selected explorer entry |
| Enter | Submit agent prompt |
| Shift+Enter | Insert prompt newline |
| Escape | Dismiss suggestion or cancel active inference |

Mouse controls are available throughout the interface. Some key combinations depend on terminal emulator support.

## Configuration

| Environment variable | Purpose |
|---|---|
| `OLLAMA_HOST` | Ollama server endpoint |
| `OPENWORK_PROVIDER` | `ollama` or `openrouter` |
| `OPENWORK_MODEL` | Ollama agent model |
| `OPENROUTER_MODEL` | OpenRouter agent model |
| `OPENROUTER_API_KEY` | OpenRouter authentication |
| `OPENWORK_COMPLETION_MODEL` | Dedicated completion model |
| `OPENWORK_AUTOCOMPLETE` | Enable inline autocomplete |
| `OPENWORK_COMPLETION_REASONING` | Completion reasoning level |
| `OPENWORK_COMPLETION_TOOLS` | Enable tool-assisted completion |
| `OPENWORK_CONTEXT_LIMIT` | Requested context window |
| `OPENWORK_MEMORY_EMBED_MODEL` | Semantic memory embedding model |
| `OPENWORK_MEMORY_EMBED_BASE` | Embedding server endpoint |
| `OPENWORK_MEMORY_CONSOLIDATE` | Enable semantic consolidation |
| `OPENWORK_OLLAMA_KEEP_ALIVE` | Model residency duration |
| `OPENWORK_NO_SYSTEM_PACKAGES` | Disable system package installation |
| `TCODE_BIN_DIR` | Override executable installation directory |

Previously saved workspace preferences take precedence over startup defaults for persisted settings.

## Updating

Run the installation command again:

```bash
curl -fsSL https://raw.githubusercontent.com/robit-man/visual-terminal-code/main/code.sh -o /tmp/tcode-install.sh && bash /tmp/tcode-install.sh --setup-only
```

New application versions are installed independently of existing workspace state.

## Diagnostics and testing

```bash
tcode --doctor
tcode --test
tcode --smoke
tcode --pty-test
tcode --host-check
tcode --benchmark-memory
```

Run live model qualification:

```bash
OPENWORK_MODEL=your-model tcode --qualify
```

Repair application dependencies:

```bash
tcode --repair
```

Disable system package modifications:

```bash
OPENWORK_NO_SYSTEM_PACKAGES=1 tcode
```

## Source extraction

The complete application source is embedded within the standalone Bash launcher.

Extract it for inspection, modification or development:

```bash
bash code.sh --extract-only ./visual-terminal-code-src
cd visual-terminal-code-src
```

The source includes the application, bootstrap scripts, memory engine, inference integrations, regression tests and native qualification scripts.

## Project status

Current version: **0.1.25 — Experimental**

The portable regression suite contains 206 passing tests covering filesystem operations, agent orchestration, streaming inference protocols, context compaction, persistent memory, workspace isolation and execution progress.

Native rendering, terminal compatibility and live model performance require further qualification across supported environments.

Known limitations include heuristic dependency resolution, approximate context estimation, incomplete semantic indexing, emulator-dependent external file drops and the absence of a complete LSP or debugger integration. Running terminal processes and open editor tabs are not currently restored across application restarts.

## Research foundations

- [Effective Context Engineering for AI Agents](https://www.anthropic.com/research/effective-context-engineering-for-ai-agents)
- [MemGPT: Towards LLMs as Operating Systems](https://arxiv.org/abs/2310.08560)
- [The Complexity Trap: Simple Observation Masking Is as Efficient as LLM Summarization for Agent Context Management](https://arxiv.org/abs/2508.21433)
- [OpenTUI](https://github.com/anomalyco/opentui)
- [Bun](https://bun.sh)
- [Ollama](https://ollama.com)
- [OpenRouter](https://openrouter.ai)

---

**Visual Terminal Code — a terminal-native development environment for human and machine collaboration.**
