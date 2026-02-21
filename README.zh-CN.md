# zeroclaw-swarm

基于 [zeroclaw](https://github.com/zeroclaw-labs/zeroclaw) 构建的多智能体协作系统，由四个专职 AI Agent 通过 HTTP 协作完成复杂的研究、编程和信息检索任务。Manager Agent（Claude Sonnet 4.6）负责接收用户请求并调度三个专职子 Agent（Researcher、Coder、Searcher），每个 Agent 在独立的 workspace 中作为隔离的 zeroclaw daemon 运行。Agent 间通过 zeroclaw 的 `http_request` 工具进行通信，Manager 向各子 Agent 的 `/webhook` 端点发送 POST 请求。本项目需要对 zeroclaw 源码打补丁以修复四个 Bug，否则工具无法执行、工具规格会被静默丢弃、Agent 间 HTTP 调用会被拦截、长请求链会在 30 秒内超时。

---

## 架构

```
用户
  |
  | POST /webhook
  v
+---------------------------------------------+
|  Manager  (端口 8080)                        |
|  模型: anthropic/claude-sonnet-4.6           |
|  Provider: openrouter                        |
|  工具: http_request, memory_*, file_*        |
+---------------------------------------------+
       |              |              |
       | POST         | POST         | POST
       | /webhook     | /webhook     | /webhook
       v              v              v
+------------+  +-------------+  +------------------+
| Researcher |  |    Coder    |  |     Searcher     |
| 端口 8081  |  |  端口 8082  |  |   端口 8083      |
| gpt-4o-mini|  | z-ai/glm-5  |  | step-3.5-flash   |
|            |  |             |  | :free            |
| web_search |  | file_read   |  | web_search_tool  |
| memory_*   |  | file_write  |  |                  |
|            |  | web_search  |  |                  |
+------------+  +-------------+  +------------------+

所有 Agent 均使用 openrouter 作为 provider
启动命令：zeroclaw daemon --port <端口>
```

---

## 工作原理

每个 Agent 作为独立的 `zeroclaw daemon` 进程运行，绑定专属端口。通过 `ZEROCLAW_WORKSPACE` 环境变量指定 workspace 路径，zeroclaw 从该目录的根路径加载 `config.toml`（**不是** `.zeroclaw/config.toml`）。这种设计实现了硬隔离：每个 Agent 拥有独立的 SQLite 记忆数据库、独立的工具权限和独立的系统提示词（SOUL.md）。

当 Manager 在 `http://localhost:8080/webhook` 收到请求时，它会分析任务，通过 `memory_recall` 查询历史记忆，使用 `http_request` 工具向各子 Agent 的 `/webhook` 端点发送 POST 请求进行任务委托，最后汇总结果后响应用户。Manager 还会通过 `memory_store` 将重要发现持久化，构建跨会话的共享知识库。子 Agent 之间不直接通信，所有协调工作均由 Manager 统一调度。

---

## 前提条件

本项目**需要打补丁的 zeroclaw 构建版本**。通过 `cargo install zeroclaw` 安装的上游二进制文件无法正常工作——工具不会执行、工具规格会被静默丢弃、Agent 间 HTTP 调用会被拦截、长请求链会在 30 秒内超时。详见[源码补丁](#源码补丁)章节。

- Rust 工具链（stable，1.78+）
- [OpenRouter](https://openrouter.ai) API Key（四个 Agent 均使用 openrouter 作为 provider）
- 系统中需有 `lsof` 命令（`start_swarm.sh` 用于端口冲突检测）

---

## 安装与配置

### 1. 克隆并构建已打补丁的 zeroclaw

四个 Bug 修复和 PR #1085（agentic delegate 模式）已在 fork 中全部应用，
无需手动打补丁：

```bash
git clone https://github.com/hongyuatcufe/zeroclaw
cd zeroclaw
cargo build --release
cp target/release/zeroclaw ~/.cargo/bin/zeroclaw
```

> 上游仓库 [zeroclaw-labs/zeroclaw](https://github.com/zeroclaw-labs/zeroclaw)
> 未打补丁，**无法**直接用于本项目。补丁内容详见[源码补丁](#源码补丁)章节。

### 2. 克隆本仓库

```bash
git clone <本仓库地址> ~/zeroclaw_swarm
cd ~/zeroclaw_swarm
```

### 3. 配置环境变量

```bash
cp .env.example .env
```

编辑 `.env`，填入你的 OpenRouter API Key。四个 Agent 均通过 OpenRouter 路由：

```bash
OPENROUTER_API_KEY=sk-or-...
```

> `.env.example` 中的 `ANTHROPIC_API_KEY` 不是必填项：Manager 使用 `openrouter` 作为 provider，不直接调用 Anthropic API。

### 4. 验证 workspace 结构

每个 Agent 目录的根路径需要有 `config.toml`。配置从 workspace 根路径加载，**不是**从 `.zeroclaw/config.toml` 加载。

```
~/zeroclaw_swarm/
  .env
  start_swarm.sh
  stop_swarm.sh
  manager/
    config.toml        <- 通过 ZEROCLAW_WORKSPACE 加载
    SOUL.md            <- Manager 系统提示词
    .zeroclaw/         <- zeroclaw 状态目录（需存在）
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

首次使用前初始化各 workspace：

```bash
ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/manager    zeroclaw init
ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/researcher zeroclaw init
ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/coder      zeroclaw init
ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/searcher   zeroclaw init
```

### 5. 启动 Swarm

```bash
chmod +x start_swarm.sh stop_swarm.sh
./start_swarm.sh
```

子 Agent（researcher、coder、searcher）先于 Manager 启动。每个 Agent 的启动命令为：

```bash
ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/<name> zeroclaw daemon --port <port>
```

日志写入 `~/zeroclaw_swarm/<name>/logs/daemon_<时间戳>.log`。

### 6. 停止 Swarm

```bash
./stop_swarm.sh
```

停止脚本向所有 `zeroclaw daemon` 进程发送 SIGTERM，5 秒内未退出的进程会被强制终止。

---

## 使用方法

所有用户请求发送至 Manager（端口 8080），由 Manager 决定调用哪些专职 Agent。

### 基础请求

```bash
curl -X POST http://localhost:8080/webhook \
  -H 'Content-Type: application/json' \
  -d '{"message": "Research Rust 异步运行时，比较 Tokio 和 async-std，并附上示例代码"}'
```

### 纯研究请求

```bash
curl -X POST http://localhost:8080/webhook \
  -H 'Content-Type: application/json' \
  -d '{"message": "WebAssembly 组件模型的最新进展是什么？"}'
```

### 代码生成

```bash
curl -X POST http://localhost:8080/webhook \
  -H 'Content-Type: application/json' \
  -d '{"message": "写一个带错误处理的 Python CLI 工具，从 OpenWeatherMap 获取天气数据"}'
```

### 直接调用子 Agent（绕过 Manager，用于测试）

```bash
curl -X POST http://localhost:8081/webhook \
  -H 'Content-Type: application/json' \
  -d '{"message": "比较 Tokio 和 async-std 的核心差异"}'
```

---

## Agent 配置参考

| Agent      | 端口 | 模型                        | Provider   | 自主等级   | 可用工具                                             | 最大迭代次数 |
|------------|------|-----------------------------|------------|------------|------------------------------------------------------|-------------|
| Manager    | 8080 | anthropic/claude-sonnet-4.6 | openrouter | full       | http_request, memory_*, file_read, file_write, shell | 10          |
| Researcher | 8081 | openai/gpt-4o-mini          | openrouter | supervised | web_search_tool, memory_recall, memory_store         | 5           |
| Coder      | 8082 | z-ai/glm-5                  | openrouter | supervised | file_read, file_write, web_search_tool               | 5           |
| Searcher   | 8083 | stepfun/step-3.5-flash:free | openrouter | supervised | web_search_tool                                      | 3           |

**Manager 与子 Agent 配置的主要区别：**

- Manager 配置 `[http_request] enabled = true`，`allowed_domains = ["localhost", "127.0.0.1", "::1"]`；子 Agent 禁用了 `http_request`。
- Manager 自主等级为 `full`，子 Agent 为 `supervised`。
- 所有 Agent 设置 `message_timeout_secs = 300`（由补丁 4 从上游硬编码的 30 秒改为可配置）。
- 所有 Agent 配置：`require_pairing = false`，`memory.backend = "sqlite"`，`web_search.provider = "duckduckgo"`。
- 配置从 `<ZEROCLAW_WORKSPACE>/config.toml` 加载，**不是** `.zeroclaw/config.toml`。

---

## 源码补丁

在构建前必须修复上游 zeroclaw 的四个 Bug。不应用这些补丁，swarm 将无声地丢弃工具调用、拦截 Agent 间 HTTP 请求，或在超过 30 秒的请求链上超时。

### 补丁 1 — `gateway/mod.rs`：webhook 处理器必须调用工具循环

**问题：** webhook 处理器只进行了一次 chat completion 调用并直接返回 LLM 的原始响应。响应中包含的任何工具调用块从未被执行——Agent 看似已回复，但实际上没有执行任何操作。

**修复：** 将 webhook 处理器中的单次 `chat_completion()` 调用替换为 `run_tool_call_loop()`。该循环的执行流程为：调用 LLM → 执行所有工具调用 → 将结果作为 tool message 回传 → 循环，直到 LLM 返回最终文本响应。

### 补丁 2 — `providers/reliable.rs`：工具规格必须转发至 LLM

**问题：** `ReliableProvider` 包装器的 `chat()` 方法没有将请求中的 `tools` 字段传递给底层 provider。工具规格被静默丢弃，LLM 从未收到工具列表，因此从不发出工具调用块。

**修复：** 在 `ReliableProvider` 中添加 `chat()` 方法覆盖，将完整请求（包括 `tools` 数组）原样传递给内部 provider。

### 补丁 3 — `tools/http_request.rs`：SSRF 防护必须遵循 `allowed_domains` 中的 localhost 配置

**问题：** `http_request` 工具中的 SSRF 防护无条件拦截所有发往 `localhost`、`127.0.0.1` 和 `::1` 的请求，无论 `allowed_domains` 配置了什么。Agent 间的 HTTP 调用根本无法进行。

**修复：** 在执行 SSRF 拦截前，先检查目标主机是否已被明确列入 `allowed_domains`。若已列入，则允许请求通过。Manager 的 `config.toml` 中配置了 `allowed_domains = ["localhost", "127.0.0.1", "::1"]` 以启用子 Agent 调用。

### 补丁 4 — `gateway/mod.rs`：axum 请求超时必须使用配置中的 `message_timeout_secs`

**问题：** axum tower 中间件对所有 webhook 请求应用了 30 秒的硬编码超时。多 Agent 协作链——Manager 调用子 Agent、等待其工具循环完成、汇总结果——通常超过 30 秒，请求会在执行中途被超时终止。

**修复：** 从配置中读取 `message_timeout_secs`（默认 `300`），传递给 axum timeout layer，替代硬编码值。本仓库所有配置均设置 `message_timeout_secs = 300`。

### 同时应用：PR #1085（agentic delegate 模式）

从 `zeroclaw-labs/zeroclaw` 的 PR #1085 cherry-pick。该 PR 添加了 agentic delegate 模式，Manager 的 `[agents.*]` 配置块中使用了 `agentic = true`，允许 Manager 为每个专职 Agent 声明结构化的路由规则，包括每个 Agent 独立的模型、工具和系统提示词配置。

---

## 部署模式对比

| 维度 | 本仓库（多 workspace HTTP） | 替代方案（agentic delegate） |
|------|--------------------------|--------------------------|
| **方式** | 多进程 HTTP 通信 | 进程内 delegate 调用 |
| **隔离性** | 每个 Agent 是独立进程，拥有独立 workspace、内存数据库和配置 | 所有 Agent 在单个 Manager 配置的 `[agents.*]` 中定义 |
| **通信** | Manager 通过 `http_request` 工具向子 Agent 的 `/webhook` 端点发送 POST | Manager 使用内置 delegate 机制，进程间无 HTTP 调用 |
| **模型混用** | 简单——每个 Agent 的 `config.toml` 独立设置 `default_model` | 通过 `[agents.*]` 中的 `model` 字段支持 |
| **可观测性** | 每个 Agent 写独立日志文件，独立 SQLite 内存数据库 | 单进程日志，共享内存上下文 |
| **重启粒度** | 可单独重启某个 Agent 而不影响其他 Agent | 重启 Manager 会重启所有 delegate |
| **复杂度** | 四个独立 daemon 进程，需要端口管理 | 单进程，操作更简单 |

本项目选择多 workspace HTTP 方案，原因是它提供了 Agent 间的硬内存隔离，允许每个 Agent 独立使用不同模型，且每个 Agent 的日志查看非常方便。

---

## 故障排查

**Agent 启动失败——"Missing .zeroclaw directory"**

对目标 Agent 运行：`ZEROCLAW_WORKSPACE=~/zeroclaw_swarm/<name> zeroclaw init`

**Manager 有响应但从不调用子 Agent**

确认补丁 1（工具调用循环）和补丁 2（工具规格转发）已应用。未应用这两个补丁时，包含工具调用块的 LLM 响应会直接返回给调用方，而不是被执行。

**`http_request` 工具返回 "SSRF protection: blocked"**

补丁 3 未应用，或 Manager 的配置中未将 `localhost` 列入 `allowed_domains`。确认 `manager/config.toml` 包含：

```toml
[http_request]
enabled = true
allowed_domains = ["localhost", "127.0.0.1", "::1"]
```

**请求约 30 秒后超时**

补丁 4 未应用。请使用应用了 `message_timeout_secs` 超时补丁的 zeroclaw 重新构建。

**子 Agent 返回空输出或无工具结果**

查看子 Agent 日志，常见原因：
- `.env` 中 `OPENROUTER_API_KEY` 未设置或无效
- `config.toml` 中的模型 ID 在 OpenRouter 上已不可用（例如 `stepfun/step-3.5-flash:free` 在高峰期可能有速率限制）
- `web_search` 因 DuckDuckGo 速率限制失败，等待几秒后重试

**端口已被占用**

`start_swarm.sh` 会跳过端口已被占用的 Agent。先运行 `./stop_swarm.sh`，或直接终止冲突进程：

```bash
lsof -ti :8080 | xargs kill
```

**查看 Agent 实时日志**

```bash
tail -f ~/zeroclaw_swarm/manager/logs/daemon_*.log
tail -f ~/zeroclaw_swarm/researcher/logs/daemon_*.log
tail -f ~/zeroclaw_swarm/coder/logs/daemon_*.log
tail -f ~/zeroclaw_swarm/searcher/logs/daemon_*.log
```
