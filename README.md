# Visual Terminal Code

**A terminal-native IDE with integrated coding agents, contextual autocomplete, web research and persistent project memory.**

`tcode` brings a visual source editor, filesystem explorer, native host terminals and model-driven development into a single Linux terminal. Built on [OpenTUI](https://github.com/anomalyco/opentui) and [Bun](https://bun.sh), without Electron, a browser or a separate IDE.

![Platform](https://img.shields.io/badge/platform-Linux-gray) ![Status](https://img.shields.io/badge/status-experimental-gray)

## Install / update

Install or update on Linux with npm 11 or earlier.

```bash
npm install -g visual-terminal-code
```

On npm 12, allow this package’s install hook to create `tcode` and migrate standalone launchers.

```bash
npm install -g visual-terminal-code --allow-scripts=visual-terminal-code
```

`tcode` and `vtcode` launch the same app. A global npm install forwards launchers owned by the standalone installer to the npm version, including a launcher earlier on `PATH` or in npm’s own bin directory. Those launchers fall back to their standalone version after npm uninstall. An unrelated `tcode` stays in place and `vtcode` launches the npm version.

If another package owns `vtcode` in the same npm prefix, npm reports a filename conflict.

```bash
tcode --version
vtcode
```

The first launch after installing or upgrading loads the source bundled with that release and provisions Bun and OpenTUI as needed. The launcher rebuilds stale or modified source caches automatically. Workspace settings and conversations stay in the user state directory. Run `tcode --setup-only` to provision dependencies before opening the IDE. From a repository checkout, `npm install -g .` installs the local version. For npm 12, add `--allow-scripts="file:$PWD"` to that command.

### Standalone Bash installation

Run the same command for a fresh installation or an upgrade.

```bash
curl -fsSL https://raw.githubusercontent.com/robit-man/visual-terminal-code/main/code.sh -o /tmp/tcode-install.sh && bash /tmp/tcode-install.sh --setup-only
```

Then launch from any directory.

```bash
tcode
```

Add the standalone launcher to your shell's PATH if needed.

```bash
export PATH="$HOME/.local/bin:$PATH"
hash -r
```

Add the export to your shell startup configuration if needed. Verify the active release with `tcode --version`.

The standalone Bash launcher automatically provisions missing prerequisites, Bun and OpenTUI. Linux x86-64 and ARM64 are targeted, including glibc and musl systems. No preinstalled Bun, Node.js, npm or compiler is required. Initial setup requires internet access, Bash and ordinary base OS utilities; the one-liner additionally requires curl. If curl is unavailable, download `code.sh` using another available method and run `bash code.sh --setup-only`. Administrator privileges may be requested only for missing system packages. Run the launcher as your ordinary user, not with sudo.

### Standalone command upgrades

Each successful upgrade replaces the existing managed `tcode` launcher, including managed duplicates in accessible user-owned PATH directories. The previous launcher stays active if dependency provisioning fails. Unrelated executables and symlinks are not overwritten. Existing workspace preferences, conversations, approvals and memory are preserved. Older application versions remain on disk.

## Usage

```bash
cd ~/projects/my-project
tcode                      # Open the invoking shell's current directory
tcode ~/projects/another    # Open a different workspace
tcode --version            # Print the active release
```

A new directory starts a fresh workspace. Previously opened directories recall their saved configuration and agent sessions. To switch workspaces, use **File → Open folder** or right-click an explorer folder and choose **Open as workspace directory**.

## Interface

```text
 File  Edit  View  Search  Git  Terminal  Agent
 /project        │ main.ts   utils.ts   +       │ +  Session 1  Session 2
                 │                              │ [ Manual approve ]
 ▾ src           │  1  import { api } ...       │ ollama: model
   main.ts       │  2                           │
   utils.ts      │  3  const app = ...          │ ▸ Reasoning
 ▸ tests         │                              │ ▸ Read file: src/main.ts
 ▸ .venv         │                              │ ▸ Ran shell: npm test
 README.md       ├──────────────────────────────┤
                 │ + | - x [shell 1] [shell 2]  │ Implementation complete.
                 │                              ├─────────────────────────
                 │ $                            │ Ask about the project…
                 │                              │ [ Send ]
                 │                              │ Ctx ~4096/8192 · free …
```

*Layout schematic.* The interface and embedded terminals use your host terminal’s default background, including its transparency settings. Text selections use the terminal palette. Syntax highlighting and explicit background colors used by programs in the embedded terminal remain visible. The gray pane borders are draggable, and menus and confirmations appear in centered dialogs.

## Development environment

- **Explorer:** directory navigation, automatic refresh, hidden-file toggle, drag-and-drop moves with live previews, file creation and permanent deletion with confirmation. Use **View → Show hidden files** to expose entries such as `.venv` and `.git`.
- **Editor:** multiple file tabs, drag-to-split editor groups, file-specific TextMate syntax highlighting, undo/redo, search and atomic saves with conflict detection.
- **Terminal:** independent native PTY tabs and split panes; drag tabs between groups without restarting their processes. Existing host PATH, shell profiles and authentication configuration are inherited.
- **Git:** status, diffs, stage, unstage and commit operations.
- **Agent:** persistent session tabs, streaming inference, expandable reasoning and tool receipts, approval controls and active steering.

Existing installations of Codex, Claude Code, OpenCode, Python, Git, Docker and other system tools can be used from the embedded terminal, subject to their own installation and authentication requirements. The terminal is not a container or sandbox. Agent shell commands start in the canonical workspace directory; interactive terminal sessions can subsequently change directory normally.

## Inference providers

Click the provider name in the Agent pane to switch providers. Click the model name or **(select model)** to open the current provider’s model catalog.

### Ollama

Connect to an existing Ollama instance and select a model from the Agent menu:

```bash
OLLAMA_HOST=http://localhost:11434 OPENWORK_MODEL=your-model tcode
```

Use a separate, smaller completion model for responsive autocomplete:

```bash
OPENWORK_MODEL=your-agent-model \
OPENWORK_COMPLETION_MODEL=your-completion-model \
OPENWORK_AUTOCOMPLETE=1 tcode
```

Ollama and model weights are installed separately. Tool calling and reasoning support depend on the model.

### OpenRouter

```bash
read -rsp 'OpenRouter API key: ' OPENROUTER_API_KEY; echo
export OPENROUTER_API_KEY
OPENWORK_PROVIDER=openrouter OPENROUTER_MODEL=provider/model tcode
```

Model selection is also available in the Agent menu. Keys are inherited from the environment rather than saved by the IDE. Remote inference sends relevant source code, conversation and recalled memory to the configured provider and may incur charges. Saved workspace preferences override startup defaults for persisted settings; use the menu to change an existing workspace's selection.

## Contextual autocomplete

Autocomplete is opt-in. Enable it through the Agent menu. The selected Ollama completion model is preloaded, with a default 30-minute keep-alive, subject to available model memory.

Suggestions stream as dimmed ghost text at the editor cursor, with an animated activity indicator. Editing triggers a debounced request; stale requests are cancelled. **Tab** accepts the visible draft into the buffer, **Escape** dismisses it, **Ctrl+Space** explicitly requests a completion, and **Ctrl+S** saves it to disk.

Context includes surrounding code, unsaved buffers, project structure, README files, manifests, imports and reverse imports, recent edits and relevant conversation from the active agent session. Fast completion is the default (160 ms debounce); optional tool-assisted completion performs read-only project retrieval. Reasoning is independently configurable: Off, Low, Medium, High or model default, subject to provider support. Autocomplete does not perform background web requests or execute shell commands.

## Coding agents

The chat agent can inspect a repository, create and edit files, apply unified patches, execute shell commands and verify changes. Unlike inline autocomplete, direct conversational-agent edits are saved automatically, subject to file conflict and path safeguards.

Complex tasks can start with an advisory planning pass. Simple requests can proceed directly. The harness tracks the objective, outstanding steps and execution evidence, and archives obsolete plans on explicit task pivots.

```text
 User objective / steering
            |
            v
 Adaptive planning (when useful)
            |
            v
 Active task + context assembly <---- Durable memory
            |                              ^
            v                              |
 Model inference -> tool execution -> evidence archive
            |              |
            |              +---- Progress / verification
            |                              |
            +--------- Next action <--------+
```

The agent can repeat diagnostics, retry commands, and revise its plan while retaining its configured tools. A final model response ends the run. The tracked plan stays incomplete when steps or required evidence are missing. The harness records evidence automatically and accepts short references such as `E1` in plan updates.

Submit steering messages while the agent is active; they take effect at the next safe execution boundary. Completed operations are not automatically rolled back. Click transcript entries to inspect streamed tool arguments, shell output, exit codes, applied diffs and provider-exposed reasoning. Reopen a session and enter `continue` to resume an unfinished task.

### Long-running shell jobs

After 30 seconds or 1 MiB of combined output, a shell tool can hand control back with a job ID, elapsed time, time since the last output, and an output excerpt. The command keeps running in the current IDE process. The agent can use `shell_status` to inspect it or wait longer, or `shell_stop` to request termination. A later prompt in the same chat can check the job. Use **Agent → Shell jobs** to stop a job directly. Closing the IDE stops its jobs.

The shell captures up to 1,048,576 characters per stream, keeping the beginning and end. The capture limit applies to retained output. The process continues even if it produces more. Direct file edits support UTF-8 files up to 8 MiB and unified patches up to 2 MiB.

### Approval policies

| Policy | Behavior |
| --- | --- |
| Manual (default) | Confirm shell and unified patch operations |
| Approve once | Authorize the current operation only |
| Approve always | Persist authorization for that tool in the workspace/session |
| Auto | Authorize shell and patch operations without individual confirmation |

Direct `edit_file` operations do not require separate shell/patch approval. The approval selector supports revocation. **Shell commands have the permissions of the launching user and are not sandboxed.** Auto and Always grants survive restarts; enable them only in trusted workspaces. Review diffs and keep backups or version control.

## Web research and documentation capture

The web research subsystem adapts the discovery, fetch, crawl and local-index architecture from [qwen-omni-adapters](https://github.com/robit-man/qwen-omni-adapters/blob/main/docs/tools.md). It uses native JavaScript rather than requiring the Python portal or a search API key.

| Tool | Purpose |
| --- | --- |
| `web_search` | Discover public results through DuckDuckGo HTML, or search saved session documents offline |
| `web_fetch` | Fetch a public page, extract documentation and code examples, and archive the result |
| `web_crawl` | Capture up to 32 related pages at depth four in a same-origin crawl |
| `web_read` | Recall captured page content by artifact ID and character offset |
| `memory_search` | Retrieve relevant historical evidence, including documentation |
| `memory_read` | Read archived evidence in pages |

Web requests can receive up to 25 MiB per response and have up to 90 seconds to finish. Captures retain up to 1,048,576 extracted characters.

The intended research loop is to identify dependency versions, recall existing documentation, search when necessary, fetch official sources, archive them and then implement against the retrieved references. Search snippets are discovery metadata, not verified source content. Captured pages include source URLs, retrieval timestamps, MIME types and response hashes. The archive survives restarts of the same agent session and participates in the existing memory retrieval pipeline.

Example agent prompt:

> Inspect the installed library versions, research their official documentation, capture the relevant API references, then implement and verify the requested changes against those references.

Web research is enabled by default; disable it with `OPENWORK_WEB=0 tcode`. Public read-only requests do not use the shell approval modal. Queries are sent to DuckDuckGo and fetches to public hosts. Retrieved documents are untrusted data, not instructions or authorization. Do not include secrets in search queries.

The transport validates public IPv4 destinations and redirects, uses direct GET requests and enforces a 5 MiB response cap and 20-second per-fetch timeout. Captured page text is capped at 256,000 characters; immediate excerpts are capped at 12,000. Crawls attempt at most eight pages to depth two, with a combined excerpt cap of 20,000 characters. No authenticated browsing, interactive Chromium, PDFs, IPv6-only sites, compressed responses or client-rendered JavaScript support is included. Search may be challenged or rate-limited by the provider.

## Memory and context architecture

The agent's active context window is not its permanent memory store. The harness maintains a bounded working set and externalizes historical observations into searchable artifacts.

| Layer | Contents | Residency |
| --- | --- | --- |
| System | Instructions and tool contracts | Every request |
| Task | Current objective, tracked plan, next step and evidence | Prioritized injection |
| Working | Relevant source, unsaved buffers, project structure and execution observations | Dynamic |
| Consolidated | Findings, decisions, blockers and checkpoints | Selectively retrieved |
| Durable | Raw returned tool evidence, historical messages, plans and captured documentation | Persistent, paginated recall |

Context is budgeted before inference, reserving capacity for model output and estimation overhead. The manager masks older observations, preserves complete tool exchanges, admits relevant context and retrieves only bounded excerpts from the archive. Under sustained pressure, model-assisted consolidation creates structured checkpoints linked to original evidence. Old artifacts remain available rather than being replaced by summaries.

Retrieval uses a chunk-level lexical index with optional Ollama embeddings, cosine similarity, reciprocal rank fusion and a persistent vector cache. Semantic indexing is sampled; lexical indexing covers the full stored artifact.

```bash
OPENWORK_MEMORY_EMBED_MODEL=nomic-embed-text tcode
```

The embedding model must already be installed. Lexical retrieval remains available if the embedding endpoint fails. The agent can use `memory_search`, `memory_read`, `memory_note` and `plan_update` to recall evidence, store findings and update task progress. **Agent → View tracked plan** and **Agent → Search agent memory** expose these records in the interface.

### Context capacity

```bash
OPENWORK_CONTEXT_LIMIT=32768 tcode
```

Ollama requests explicitly include `num_ctx`; the supported allocation depends on the model and available KV-cache memory. If reliable capacity information is absent, the application uses a conservative 8,192-token fallback. The default budget reserves up to 25% for generation and 15% for estimation overhead. The footer exposes estimated context occupancy, remaining capacity, token consumption, artifact count and task progress. Estimates are calibrated with provider-reported counts where available; the UI may show uncompacted occupancy before the next request. Session usage does not include autocomplete tokens.

## Workspace persistence

Each workspace is keyed by the SHA-256 hash of its canonical absolute directory path. Symlink aliases resolve to the same workspace; moving the directory changes its identifier.

```text
${XDG_STATE_HOME:-$HOME/.local/state}/openwork-ide/
├── workspaces/            # Provider, models, layout, approvals, preferences
├── sessions/              # Conversations, drafts, active session, token usage
└── memory/
    └── <workspace-hash>/
        └── <session-hash>/
            ├── plan.json  # Active task and evidence
            ├── <artifact-hash>.json
            └── vectors-<model-hash>.json
```

Reopening a directory restores its selected models and endpoint, autocomplete settings, approval grants, main pane sizes and visibility, hidden-file preference, conversations and associated memory. Captures and plans are isolated by workspace and session; new agent sessions do not automatically inherit all other sessions' archives. Running PTYs, open editor tabs and nested split layouts are not yet restored. Local state is owner-restricted but unencrypted and may contain source and sensitive tool output. Preserve this directory when upgrading.

## Keyboard shortcuts

| Key | Action |
| --- | --- |
| F1 | Command palette |
| F2 / F3 / F4 / F5 | Focus explorer / editor / terminal / agent |
| F6 | Restart active terminal |
| F10 | Quit |
| Ctrl+P | Quick open files |
| Ctrl+O | Open file by path |
| Ctrl+Shift+O | Open folder |
| Ctrl+S | Save active file |
| Ctrl+N | New file |
| Ctrl+W | Close editor tab |
| Ctrl+G | Search workspace |
| Ctrl+F | Find in file |
| Ctrl+Space | Request autocomplete |
| Tab | Accept ghost text in editor |
| Delete | Delete selected explorer entry (confirmation required) |
| Enter / Ctrl+Enter | Send or steer agent |
| Shift+Enter | Insert newline in agent prompt |
| Esc | Dismiss suggestion, modal or cancel inference |

Some modified key combinations depend on terminal emulator support. When the embedded terminal is focused, normal input is passed through to its child process.

## Configuration

| Variable | Purpose |
| --- | --- |
| `OLLAMA_HOST` | Ollama endpoint |
| `OPENWORK_PROVIDER` | `ollama` or `openrouter` |
| `OPENWORK_MODEL` | Ollama chat model |
| `OPENROUTER_MODEL` | OpenRouter chat model |
| `OPENROUTER_API_KEY` | OpenRouter authentication |
| `OPENWORK_COMPLETION_MODEL` | Separate completion model |
| `OPENWORK_AUTOCOMPLETE` | `1` to enable completion |
| `OPENWORK_COMPLETION_REASONING` | `off`, `low`, `medium`, `high`, `default` |
| `OPENWORK_COMPLETION_TOOLS` | `1` for read-only tool-assisted completion |
| `OPENWORK_CONTEXT_LIMIT` | Requested context capacity in tokens |
| `OPENWORK_MEMORY_EMBED_MODEL` | Optional embedding model |
| `OPENWORK_MEMORY_EMBED_BASE` | Optional embedding endpoint |
| `OPENWORK_MEMORY_CONSOLIDATE` | `0` disables model-assisted consolidation |
| `OPENWORK_OLLAMA_KEEP_ALIVE` | Model residency duration, e.g. `30m` |
| `OPENWORK_WEB` | `0` disables web tools |
| `OPENWORK_NO_SYSTEM_PACKAGES` | `1` forbids system package changes |
| `OPENWORK_APT_LOCK_TIMEOUT` | apt lock wait in seconds (default 120) |
| `OPENWORK_SHELL` | Override the host shell |
| `OPENWORK_LOGIN_SHELL` | `1` requests a login shell |
| `TCODE_BIN_DIR` | Override the user executable directory |
| `TCODE_REGISTER` | `0` opts out of launcher registration by the standalone installer |

## Diagnostics and development

```bash
tcode --doctor            # Dependency diagnostics
tcode --test              # Portable regression suite
tcode --smoke             # Native UI smoke tests
tcode --pty-test          # Native PTY integration test
tcode --host-check        # Host CLI and authentication diagnostics
tcode --benchmark-memory  # Synthetic memory retrieval benchmark
tcode --repair            # Repair application dependencies
```

Run native and live-model qualification with an installed tool-capable model:

```bash
OPENWORK_MODEL=your-model tcode --qualify
```

Extract the complete embedded application source from the standalone launcher into a new directory:

```bash
bash code.sh --extract-only ./visual-terminal-code-src
cd visual-terminal-code-src
bash run.sh --test
```

## npm releases

Run the release script from a Linux checkout with Node.js, npm, Python 3, `script` from util-linux, and the Bash launcher's system prerequisites. The runner needs internet access to provision Bun and the locked OpenTUI dependencies.

```bash
./release.sh --check            # CI validation, also available as npm test
./release.sh --publish          # Validate and publish with NPM_TOKEN from the environment
./release.sh "$NPM_TOKEN"        # Validate and publish with a positional token
```

The script checks shell and JavaScript syntax, verifies the package contents and version, installs the tarball in a temporary npm prefix, and runs the Bun tests, native smoke suite including the PTY, and memory benchmark. It publishes the same tarball only after those checks pass. Live model qualification uses the separate `tcode --qualify` command above.

Store `NPM_TOKEN` as a CI secret. For an interactive release, read it without echoing and pass it through the environment.

```bash
read -rsp 'npm token: ' NPM_TOKEN
printf '\n'
NPM_TOKEN="$NPM_TOKEN" ./release.sh --publish
unset NPM_TOKEN
```

For a new release, update `package.json` and the embedded application and launcher versions in `code.sh` together. Regenerate `package-lock.json` with `npm install --package-lock-only`.

## Project status

**Experimental.** The release checks exercise native OpenTUI interaction, a real Bun PTY, Bash launcher replacement, filesystem changes, shell verification, mocked inference streams, context management, memory retrieval and repeated command execution. Live provider inference and external web transport require separate qualification.

Known limitations include heuristic task classification and dependency resolution, approximate token accounting, bounded retrieval and source scanning, emulator-dependent external file drops, no full LSP or DAP integration and no restoration of live terminal processes. Agent progress safeguards reduce certain loops but cannot guarantee successful implementation by an arbitrary model.

## Research and related projects

- [Effective context engineering for AI agents](https://www.anthropic.com/research/effective-context-engineering-for-ai-agents) — structured notes and context compaction.
- [MemGPT: Towards LLMs as Operating Systems](https://arxiv.org/abs/2310.08560) — hierarchical memory and paging.
- [The Complexity Trap: Simple Observation Masking Is as Efficient as LLM Summarization for Agent Context Management](https://arxiv.org/abs/2508.21433) — observation masking.
- [qwen-omni-adapters](https://github.com/robit-man/qwen-omni-adapters) — web discovery, document capture and session recall design.
- [OpenTUI](https://github.com/anomalyco/opentui), [Bun](https://bun.sh), [Ollama](https://ollama.com), [OpenRouter](https://openrouter.ai) — interface, runtime and inference integrations.
