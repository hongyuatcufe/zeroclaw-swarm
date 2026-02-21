#!/bin/bash

##############################################################################
# ZeroClaw Multi-Agent Swarm Startup Script
#
# This script starts all agent workspaces for the multi-agent system:
# - Manager (port 8080) - Orchestrator
# - Researcher (port 8081) - Research specialist
# - Coder (port 8082) - Code generation specialist
# - Searcher (port 8083) - Web search specialist
#
# Usage: ./start_swarm.sh
##############################################################################

set -e  # Exit on error

SWARM_DIR="$HOME/zeroclaw_swarm"
AGENTS=("researcher:8081" "coder:8082" "searcher:8083" "manager:8080")

# Load environment variables from .env file
if [ -f "$SWARM_DIR/.env" ]; then
    export $(grep -v '^#' "$SWARM_DIR/.env" | xargs)
    echo "✓ Loaded environment variables from $SWARM_DIR/.env"
fi

echo "🚀 Starting ZeroClaw Multi-Agent Swarm..."
echo "=========================================="

# Set zeroclaw path
ZEROCLAW_BIN="$HOME/.cargo/bin/zeroclaw"

# Check if zeroclaw is installed
if [ ! -f "$ZEROCLAW_BIN" ]; then
    echo "❌ Error: zeroclaw not found at $ZEROCLAW_BIN"
    echo "Please install zeroclaw first:"
    echo "  cargo install zeroclaw"
    exit 1
fi

# Check if swarm directory exists
if [ ! -d "$SWARM_DIR" ]; then
    echo "❌ Error: Swarm directory not found: $SWARM_DIR"
    echo "Please run the setup first to create workspace directories"
    exit 1
fi

# Function to check if port is already in use
check_port() {
    local port=$1
    if lsof -Pi :$port -sTCP:LISTEN -t >/dev/null 2>&1; then
        return 0  # Port in use
    else
        return 1  # Port available
    fi
}

# Function to start an agent
start_agent() {
    local name=$1
    local port=$2
    local workspace="$SWARM_DIR/$name"

    echo ""
    echo "📦 Starting $name agent on port $port..."

    # Check if workspace is configured
    if [ ! -d "$workspace/.zeroclaw" ]; then
        echo "⚠️  Warning: Workspace $workspace not configured properly"
        echo "   Missing .zeroclaw directory. Skipping..."
        return 1
    fi

    # Check if port is already in use
    if check_port $port; then
        echo "⚠️  Warning: Port $port is already in use"
        echo "   Another process may be running. Skipping..."
        return 1
    fi

    # Create logs directory if it doesn't exist
    mkdir -p "$workspace/logs"

    # Start the daemon in background (enables agent loop + tool execution)
    ZEROCLAW_WORKSPACE="$workspace" nohup "$ZEROCLAW_BIN" daemon --port "$port" \
        > "$workspace/logs/daemon_$(date +%Y%m%d_%H%M%S).log" 2>&1 &

    local pid=$!
    echo "   ✓ Started with PID: $pid"
    echo "   📄 Logs: $workspace/logs/daemon_*.log"

    # Give it a moment to start
    sleep 2

    # Verify it's still running
    if ps -p $pid > /dev/null 2>&1; then
        echo "   ✅ $name is running"
        return 0
    else
        echo "   ❌ $name failed to start (check logs)"
        return 1
    fi
}

# Start all agents
STARTED=0
FAILED=0

for agent_spec in "${AGENTS[@]}"; do
    IFS=':' read -r name port <<< "$agent_spec"

    if start_agent "$name" "$port"; then
        ((STARTED++))
    else
        ((FAILED++))
    fi
done

echo ""
echo "=========================================="
echo "📊 Startup Summary:"
echo "   ✅ Started: $STARTED agents"
echo "   ❌ Failed: $FAILED agents"
echo ""

if [ $STARTED -gt 0 ]; then
    echo "✨ Swarm is ready!"
    echo ""
    echo "Agent Endpoints:"
    echo "  - Manager:    http://localhost:8080/webhook"
    echo "  - Researcher: http://localhost:8081/webhook"
    echo "  - Coder:      http://localhost:8082/webhook"
    echo "  - Searcher:   http://localhost:8083/webhook"
    echo ""
    echo "📋 Management Commands:"
    echo "  - View status:  ./status_swarm.sh"
    echo "  - View logs:    tail -f $SWARM_DIR/*/logs/daemon_*.log"
    echo "  - Stop swarm:   ./stop_swarm.sh"
    echo ""
    echo "💡 Test the manager:"
    echo "  curl -X POST http://localhost:8080/webhook \\"
    echo "    -H 'Content-Type: application/json' \\"
    echo "    -d '{\"message\": \"Research Rust async and write example code\"}'"
    echo ""
else
    echo "❌ Failed to start any agents. Check logs for details."
    exit 1
fi
