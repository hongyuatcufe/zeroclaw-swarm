#!/bin/bash

##############################################################################
# ZeroClaw Multi-Agent Swarm Status Script
#
# This script checks the status of all agents and their ports
#
# Usage: ./status_swarm.sh
##############################################################################

SWARM_DIR="$HOME/zeroclaw_swarm"
AGENTS=("manager:8080" "researcher:8081" "coder:8082" "searcher:8083")

echo "📊 ZeroClaw Multi-Agent Swarm Status"
echo "=========================================="
echo ""

# Function to check if port is listening
check_port() {
    local port=$1
    if lsof -Pi :$port -sTCP:LISTEN -t >/dev/null 2>&1; then
        return 0  # Port in use
    else
        return 1  # Port not in use
    fi
}

# Function to get PID for a port
get_pid_for_port() {
    local port=$1
    lsof -Pi :$port -sTCP:LISTEN -t 2>/dev/null | head -n 1
}

# Function to check agent health via HTTP
check_health() {
    local port=$1
    # Try to connect to the endpoint (timeout after 2 seconds)
    if curl -s -f -m 2 "http://localhost:$port/health" > /dev/null 2>&1; then
        return 0  # Healthy
    else
        # Try the webhook endpoint as fallback
        if curl -s -m 2 "http://localhost:$port/webhook" > /dev/null 2>&1; then
            return 0  # Responding
        else
            return 1  # Not responding
        fi
    fi
}

RUNNING=0
STOPPED=0

for agent_spec in "${AGENTS[@]}"; do
    IFS=':' read -r name port <<< "$agent_spec"

    printf "%-12s " "$name:"

    if check_port $port; then
        pid=$(get_pid_for_port $port)
        printf "✅ RUNNING (PID: %-6s Port: %s)" "$pid" "$port"

        # Check if actually responding
        if check_health $port; then
            printf " [responding]"
        else
            printf " [not responding]"
        fi

        ((RUNNING++))
    else
        printf "❌ STOPPED (Port: %s not listening)" "$port"
        ((STOPPED++))
    fi

    echo ""
done

echo ""
echo "=========================================="
echo "Summary: $RUNNING running, $STOPPED stopped"
echo ""

if [ $RUNNING -gt 0 ]; then
    echo "📋 Recent logs:"
    echo ""

    for agent_spec in "${AGENTS[@]}"; do
        IFS=':' read -r name port <<< "$agent_spec"

        if check_port $port; then
            log_dir="$SWARM_DIR/$name/logs"
            if [ -d "$log_dir" ]; then
                latest_log=$(ls -t "$log_dir"/gateway_*.log 2>/dev/null | head -n 1)
                if [ -n "$latest_log" ]; then
                    echo "  $name (last 3 lines):"
                    tail -n 3 "$latest_log" | sed 's/^/    /'
                    echo ""
                fi
            fi
        fi
    done
fi

if [ $RUNNING -eq 0 ]; then
    echo "💡 No agents running. Start the swarm with:"
    echo "   ./start_swarm.sh"
fi
