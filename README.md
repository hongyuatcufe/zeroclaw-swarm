# zeroclaw-swarm

A multi-agent swarm built on top of [zeroclaw](https://github.com/zeroclaw-labs/zeroclaw), consisting of four specialized AI agents that collaborate via HTTP to handle complex research, coding, and information retrieval tasks. A Manager agent (Claude Sonnet 4.6) receives user requests and orchestrates three specialist sub-agents — Researcher, Coder, and Searcher — each running as an isolated zeroclaw daemon in its own workspace. Communication between agents happens through the zeroclaw `http_request` tool, which POSTs to each agent's `/webhook` endpoint. This setup requires a patched build of zeroclaw to fix four bugs that prevent tools from executing, tool specs from reaching the LLM, agent-to-agent localhost calls from going through, and long request chains from timing out.

---

## Architecture

```
User
  |
  | POST /webhook
  v
+---------------------------------------------+
|  Manager  (port 8080)                       |
|  Model: anthropic/claude-sonnet-4.6         |
|  Provider: openrouter                       |
|  Tools: http_request, memory_*, file_*      |
+---------------------------------------------+
       |              |              |
       | POST         | POST         | POST
       | /webhook     | /webhook     | /webhook
       v              v              v
+------------+  +-------------+  +------------------+
| Researcher |  |    Coder    |  |     Searcher     |
| port 8081  |  | port 8082   |  | port 8083        |
| gpt-4o-mini|  | z-ai/glm-5  |  | step-3.5-flash   |
|            |  |             |  | :free            |
| web_search |  | file_read   |  | web_search_tool  |
| memory_*   |  | file_write  |  |                  |
|            |  | web_search  |  |                  |
+------------+  +-------------+  +------------------+

All agents: openrouter provider, zeroclaw daemon --port <port>
```

---

## How It Works

Each agent runs as a separate `zeroclaw daemon` process bound to a dedicated port. The workspace for each agent is selected via the `ZEROCLAW_WORKSPACE` environment variable at startup, which causes zeroclaw to load `config.toml` from the root of that workspace directory (not from `.zeroclaw/config.toml`). This provides hard isolation: each agent has its own SQLite memory store, its own tool permissions, and its own system prompt (SOUL.md).

When the Manager receives a request at `http://localhost:8080/webhook`, it analyzes the task, consults its memory (`memory_recall`) for prior relevant work, delegates subtasks to specialist agents via `http_request` POSTs to their `/webhook` endpoints, and synthesizes the results before responding. The Manager also persists valuable findings via `memory_store`, creating a shared knowledge base across sessions. Sub-agents do not communicate with each other; all coordination flows exclusively through the Manager.

---

## Prerequisites

This swarm **requires a patched build of zeroclaw**. The upstream binary from `cargo install zeroclaw` will not work correctly — tools will not execute, tool specs will be silently dropped, agent-to-agent HTTP calls will be blocked, and long chains will time out at 30 seconds. See [Source Patches](#source-patches) for the exact changes required.

- Rust toolchain (stable, 1.78+)
- An [OpenRouter](https://openrouter.ai) API key (all four agents use the `openrouter` provider)
- `lsof` available on the system (used by `start_swarm.sh` for port conflict detection)

---

## Setup

### 1. Clone and build the patched zeroclaw

All four bug fixes and PR #1085 (agentic delegate mode) are already applied in the fork.
No manual patching required:

```bash
git clone https://github.com/hongyuatcufe/zeroclaw
cd zeroclaw
cargo build --release
cp target/release/zeroclaw ~/.cargo/bin/zeroclaw
```

> The upstream repo at [zeroclaw-labs/zeroclaw](https://github.com/zeroclaw-labs/zeroclaw)
> will **not** work without the patches. See [Source Patches](#source-patches) for details
> on what was fixed and why.

### 2. Clone this repository

```bash
git clone <this-repo> ~/zeroclaw_swarm
cd ~/zeroclaw_swarm
```

### 3. Configure environment variables

```bash
cp .env.example .env
```

Edit `.env` and set your OpenRouter API key. All four agents route through OpenRouter:

```bash
OPENROUTER_API_KEY=sk-or-...
```

The `ANTHROPIC_API_KEY` entry in `.env.example` is not required: the Manager uses `openrouter` as its provider, not the Anthropic API directly.

### 4. Verify workspace structure

Each agent directory must contain a `config.toml` at its root and a `.zeroclaw/` directory (created by zeroclaw on first init). The config file is loaded from the workspace root, **not** from `.zeroclaw/config.toml`.

```
~/zeroclaw_swarm/
  .env
  start_swarm.sh
  stop_swarm.sh
  manager/
    config.toml        <- loaded via ZEROCLAW_WORKSPACE
    SOUL.md            <- manager system prompt
    .zeroclaw/         <- zeroclaw state directory (must exist)
  researcher/
    config.toml
    .zeroclaw/
  coder/
    config.toml
    .zeroclaw/
  searcher/
    config.toml
    .zeroclaw/
```

Initialize any workspace that has not been used before:

```bash
ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/manager    zeroclaw init
ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/researcher zeroclaw init
ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/coder      zeroclaw init
ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/searcher   zeroclaw init
```

### 5. Start the swarm

```bash
chmod +x start_swarm.sh stop_swarm.sh
./start_swarm.sh
```

Sub-agents (researcher, coder, searcher) are started before the Manager. Each agent is launched as:

```bash
ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/<name> zeroclaw daemon --port <port>
```

Logs are written to `~/zeroclaw_swarm/<name>/logs/daemon_<timestamp>.log`.

### 6. Stop the swarm

```bash
./stop_swarm.sh
```

The stop script sends SIGTERM to all `zeroclaw daemon` processes and force-kills any that do not exit within 5 seconds.

---

## Usage

All user-facing requests go to the Manager at port 8080. The Manager decides which specialists to involve.

### Basic request

```bash
curl -X POST http://localhost:8080/webhook \
  -H 'Content-Type: application/json' \
  -d '{"message": "Research Rust async runtimes and write a comparison guide with example code"}'
```

### Research-only request

```bash
curl -X POST http://localhost:8080/webhook \
  -H 'Content-Type: application/json' \
  -d '{"message": "What are the latest developments in WebAssembly component model support?"}'
```

### Code generation

```bash
curl -X POST http://localhost:8080/webhook \
  -H 'Content-Type: application/json' \
  -d '{"message": "Write a Python CLI tool that fetches weather data from OpenWeatherMap with error handling"}'
```

### Direct sub-agent call (bypass Manager, for testing)

```bash
curl -X POST http://localhost:8081/webhook \
  -H 'Content-Type: application/json' \
  -d '{"message": "Compare Tokio vs async-std for Rust async runtimes"}'
```

---

## Agent Configuration Reference

| Agent      | Port | Model                       | Provider   | Autonomy   | Tools                                              | Max Iterations |
|------------|------|-----------------------------|------------|------------|----------------------------------------------------|----------------|
| Manager    | 8080 | anthropic/claude-sonnet-4.6 | openrouter | full       | http_request, memory_*, file_read, file_write, shell | 10           |
| Researcher | 8081 | openai/gpt-4o-mini          | openrouter | supervised | web_search_tool, memory_recall, memory_store       | 5              |
| Coder      | 8082 | z-ai/glm-5                  | openrouter | supervised | file_read, file_write, web_search_tool             | 5              |
| Searcher   | 8083 | stepfun/step-3.5-flash:free | openrouter | supervised | web_search_tool                                    | 3              |

**Notable configuration differences between Manager and sub-agents:**

- Manager has `[http_request] enabled = true` with `allowed_domains = ["localhost", "127.0.0.1", "::1"]`. Sub-agents have `http_request` disabled.
- Manager autonomy level is `full`. Sub-agents are `supervised`.
- All agents set `message_timeout_secs = 300` (patched from the upstream 30-second axum hardcoded timeout).
- All agents: `require_pairing = false`, `memory.backend = "sqlite"`, `web_search.provider = "duckduckgo"`.
- Config is loaded from `<ZEROCLAW_WORKSPACE>/config.toml`, not `.zeroclaw/config.toml`.

---

## Source Patches

Four bugs in upstream zeroclaw must be fixed before building. Without these patches the swarm will silently drop tool calls, block agent-to-agent HTTP, or time out on chains longer than 30 seconds.

### Patch 1 — `gateway/mod.rs`: webhook handler must invoke the tool call loop

**Problem:** The webhook handler called a single chat completion and returned the raw LLM response. Any tool-use blocks in the response were never executed — the agent appeared to reply but performed no actions.

**Fix:** Replace the single `chat_completion()` call in the webhook handler with `run_tool_call_loop()`. The loop iterates: call LLM → execute all tool calls → feed results back as tool messages → repeat until the LLM returns a final text response.

### Patch 2 — `providers/reliable.rs`: tool specs must be forwarded to the LLM

**Problem:** The `ReliableProvider` wrapper's `chat()` method did not pass the `tools` field from the incoming request to the underlying provider. Tool specifications were silently dropped, so the LLM never received the tool list and never emitted tool-use blocks.

**Fix:** Add a `chat()` override in `ReliableProvider` that passes the full request — including the `tools` array — through to the inner provider unchanged.

### Patch 3 — `tools/http_request.rs`: SSRF guard must honor `allowed_domains` for localhost

**Problem:** The SSRF protection in the `http_request` tool unconditionally blocked all requests to `localhost`, `127.0.0.1`, and `::1`, regardless of what was listed in `allowed_domains` in the config. Agent-to-agent HTTP calls were impossible.

**Fix:** Before applying the SSRF block, check whether the target hostname is explicitly listed in `allowed_domains`. If it is, allow the request. The Manager's `config.toml` lists `allowed_domains = ["localhost", "127.0.0.1", "::1"]` to enable sub-agent calls.

### Patch 4 — `gateway/mod.rs`: axum request timeout must use `message_timeout_secs` from config

**Problem:** The axum tower middleware applied a hardcoded 30-second request timeout to all webhook requests. Multi-agent chains — where the Manager calls a sub-agent, waits for its tool loop to complete, and synthesizes — routinely exceed 30 seconds and were killed mid-flight with a timeout error.

**Fix:** Read `message_timeout_secs` from the config (default `300`) and pass it to the axum timeout layer instead of the hardcoded value. All configs in this repo set `message_timeout_secs = 300`.

### Also applied: PR #1085 (agentic delegate mode)

Cherry-picked from `zeroclaw-labs/zeroclaw` pull request #1085. This PR adds the `agentic` delegate mode used in the Manager's sub-agent definitions (`agentic = true` in `[agents.*]` config blocks), enabling the Manager to declare structured routing rules for each specialist with per-agent model, tool, and system prompt overrides.

---

## Deployment Modes

| Mode | This repo | Alternative |
|------|-----------|-------------|
| **Approach** | Multi-workspace HTTP | Agentic delegate (PR #1085 native) |
| **Isolation** | Each agent is a separate OS process with its own workspace, memory DB, and config | All agents defined inside a single Manager config under `[agents.*]` |
| **Communication** | Manager uses `http_request` tool to POST to sub-agent `/webhook` endpoints | Manager uses built-in delegate mechanism; no HTTP between processes |
| **Model mixing** | Trivial — each agent's `config.toml` sets its own `default_model` independently | Supported via per-agent `model` field in `[agents.*]` |
| **Observability** | Each agent writes its own log file; independent SQLite memory DBs | Single process log; shared memory context |
| **Restart granularity** | Individual agents can be restarted without affecting others | Restarting the Manager restarts all delegates |
| **Complexity** | Four separate daemon processes; port management required | Single process; simpler operation |

The multi-workspace HTTP approach was chosen because it provides hard memory isolation between agents, allows each agent to run a different model with no coordination overhead, and makes per-agent log inspection straightforward.

---

## Troubleshooting

**Agent fails to start — "Missing .zeroclaw directory"**

Run `ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/<name> zeroclaw init` for the affected agent.

**Manager responds but never calls sub-agents**

Verify Patch 1 (tool call loop) and Patch 2 (tool specs forwarded) were applied. Without them, the LLM response containing a tool-use block is returned to the caller instead of being executed.

**`http_request` tool returns "SSRF protection: blocked"**

Patch 3 was not applied, or the Manager's config does not list `localhost` in `allowed_domains`. Verify `manager/config.toml` contains:

```toml
[http_request]
enabled = true
allowed_domains = ["localhost", "127.0.0.1", "::1"]
```

**Request times out after ~30 seconds**

Patch 4 was not applied. Rebuild zeroclaw with the `message_timeout_secs` timeout patch applied.

**Sub-agent returns empty output or no tool results**

Check the sub-agent's log. Common causes:
- `OPENROUTER_API_KEY` not set or invalid in `.env`
- The model ID in `config.toml` is no longer available on OpenRouter (e.g., `stepfun/step-3.5-flash:free` may be rate-limited at peak times)
- `web_search` failing due to DuckDuckGo rate limiting; retry after a few seconds

**Port already in use**

`start_swarm.sh` skips agents whose port is occupied. Run `./stop_swarm.sh` first, or kill the conflicting process directly:

```bash
lsof -ti :8080 | xargs kill
```

**View live agent logs**

```bash
tail -f ~/zeroclaw_swarm/manager/logs/daemon_*.log
tail -f ~/zeroclaw_swarm/researcher/logs/daemon_*.log
tail -f ~/zeroclaw_swarm/coder/logs/daemon_*.log
tail -f ~/zeroclaw_swarm/searcher/logs/daemon_*.log
```
