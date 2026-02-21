# ZeroClaw Multi-Agent Swarm - Quick Start Guide

Get your multi-agent system running in under 5 minutes!

## Prerequisites Check

Before starting, ensure you have:

```bash
# 1. Rust and Cargo installed
cargo --version

# 2. ZeroClaw installed
cargo install zeroclaw

# 3. Ollama installed (for local Searcher agent)
brew install ollama  # macOS
ollama pull mistral
```

## Step-by-Step Setup

### Step 1: Set API Keys (2 minutes)

```bash
cd ~/zeroclaw_swarm

# Copy the example environment file
cp .env.example .env

# Edit and add your API keys
nano .env  # or use your preferred editor
```

Add your keys to `.env`:
```bash
ANTHROPIC_API_KEY=sk-ant-xxxxx     # Get from https://console.anthropic.com/
OPENROUTER_API_KEY=sk-or-xxxxx    # Get from https://openrouter.ai/
```

Load the environment variables:
```bash
source .env
# Or add to your ~/.zshrc or ~/.bashrc for persistence
```

### Step 2: Verify Environment (1 minute)

```bash
./setup_environment.sh
```

You should see all green checkmarks ✓. If not, follow the suggested fixes.

### Step 3: Start the Swarm (1 minute)

```bash
./start_swarm.sh
```

Expected output:
```
🚀 Starting ZeroClaw Multi-Agent Swarm...
==========================================

📦 Starting researcher agent on port 8081...
   ✓ Started with PID: 12345
   ✅ researcher is running

📦 Starting coder agent on port 8082...
   ✓ Started with PID: 12346
   ✅ coder is running

📦 Starting searcher agent on port 8083...
   ✓ Started with PID: 12347
   ✅ searcher is running

📦 Starting manager agent on port 8080...
   ✓ Started with PID: 12348
   ✅ manager is running

✨ Swarm is ready!
```

### Step 4: Test It (1 minute)

```bash
./test_swarm.sh
```

Or manually test with a simple request:

```bash
curl -X POST http://localhost:8080/webhook \
  -H "Content-Type: application/json" \
  -d '{"message": "What is Rust and why is it popular?"}'
```

## First Real Task

Try a complex multi-agent task:

```bash
curl -X POST http://localhost:8080/webhook \
  -H "Content-Type: application/json" \
  -d '{"message": "Research Python async programming best practices and write example code showing async/await usage"}'
```

**What happens:**
1. Manager receives your request
2. Manager delegates to Researcher: "Find Python async best practices"
3. Researcher searches and returns findings
4. Manager delegates to Coder: "Write example code based on research"
5. Coder generates production-ready code
6. Manager combines both and returns to you

## Useful Commands

### Check Status
```bash
./status_swarm.sh
```

### View Logs
```bash
# All agents
tail -f ~/zeroclaw_swarm/*/logs/gateway_*.log

# Specific agent
tail -f ~/zeroclaw_swarm/manager/logs/gateway_*.log
```

### Stop the Swarm
```bash
./stop_swarm.sh
```

### Restart
```bash
./stop_swarm.sh && ./start_swarm.sh
```

## Example Tasks to Try

Use the examples script:
```bash
./examples.sh 1  # Simple question
./examples.sh 5  # Research + Code generation
./examples.sh 7  # Complete workflow
```

Or try these manually:

**Example 1: Code Generation**
```bash
curl -X POST http://localhost:8080/webhook \
  -H "Content-Type: application/json" \
  -d '{"message": "Write a Python function to validate email addresses with regex and proper error handling"}'
```

**Example 2: Research**
```bash
curl -X POST http://localhost:8080/webhook \
  -H "Content-Type: application/json" \
  -d '{"message": "Research the differences between Docker and Podman"}'
```

**Example 3: Multi-Agent Workflow**
```bash
curl -X POST http://localhost:8080/webhook \
  -H "Content-Type: application/json" \
  -d '{"message": "Research OAuth2 authentication flow, then write a Rust implementation using the best practices"}'
```

## Troubleshooting

### Problem: Agent won't start

**Symptom:** Port already in use
```
⚠️  Warning: Port 8080 is already in use
```

**Solution:**
```bash
# Check what's using the port
lsof -i :8080

# Kill it
kill <PID>

# Or stop all zeroclaw processes
./stop_swarm.sh
```

### Problem: API errors

**Symptom:** Getting 401 or authentication errors

**Solution:**
```bash
# Check if API keys are set
echo $ANTHROPIC_API_KEY
echo $OPENROUTER_API_KEY

# If empty, source your .env file
source ~/zeroclaw_swarm/.env
```

### Problem: Ollama not running

**Symptom:** Searcher agent fails to start

**Solution:**
```bash
# Start Ollama service
ollama serve

# In another terminal, pull the model
ollama pull mistral

# Verify it's running
ollama list
```

### Problem: No response from Manager

**Symptom:** Request hangs or times out

**Solution:**
```bash
# Check if all agents are running
./status_swarm.sh

# Check logs for errors
tail -f ~/zeroclaw_swarm/manager/logs/gateway_*.log

# Restart the swarm
./stop_swarm.sh
./start_swarm.sh
```

## Next Steps

1. **Read the full README:** `cat README.md`
2. **Customize agents:** Edit the `SOUL.md` files in each agent directory
3. **Adjust models:** Edit `config.toml` files to use different AI models
4. **Monitor performance:** Check logs and response times
5. **Scale up:** Add more specialist agents as needed

## Architecture at a Glance

```
Your Request
     ↓
Manager (Claude 3.5 Sonnet) - Port 8080
     ├→ Researcher (GPT-4 Turbo) - Port 8081
     ├→ Coder (DeepSeek Coder) - Port 8082
     └→ Searcher (Mistral/Ollama) - Port 8083
     ↓
Synthesized Response
```

## Cost Optimization Tips

1. **Use local models where possible**: The Searcher uses Ollama (free)
2. **Adjust temperatures**: Lower = more deterministic, often fewer tokens
3. **Cache results**: Enable memory to avoid redundant API calls
4. **Choose appropriate models**:
   - Complex reasoning: GPT-4, Claude
   - Code generation: DeepSeek Coder (cheaper)
   - Simple tasks: Mistral via Ollama (free)

## Support

- **Configuration issues:** Check `README.md` troubleshooting section
- **ZeroClaw bugs:** https://github.com/zeroclaw/zeroclaw/issues
- **Agent behavior:** Edit respective `SOUL.md` files

---

**You're all set! 🚀**

Your multi-agent swarm is ready to tackle complex tasks by coordinating specialist agents.

Try it out with:
```bash
./examples.sh 5
```
