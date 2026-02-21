#!/bin/bash

##############################################################################
# ZeroClaw Multi-Agent Swarm Shutdown Script
#
# This script stops all running zeroclaw gateway processes
#
# Usage: ./stop_swarm.sh
##############################################################################

echo "🛑 Stopping ZeroClaw Multi-Agent Swarm..."
echo "=========================================="

# Find all zeroclaw gateway/daemon processes
PIDS=$(pgrep -f "zeroclaw gateway" ; pgrep -f "zeroclaw daemon")

if [ -z "$PIDS" ]; then
    echo "ℹ️  No zeroclaw gateway/daemon processes found running"
    exit 0
fi

echo "Found zeroclaw processes with PIDs: $PIDS"
echo ""

# Kill each process
for pid in $PIDS; do
    if ps -p $pid > /dev/null 2>&1; then
        echo "Stopping PID $pid..."
        kill $pid

        # Wait up to 5 seconds for graceful shutdown
        for i in {1..5}; do
            if ! ps -p $pid > /dev/null 2>&1; then
                echo "  ✓ Process $pid stopped gracefully"
                break
            fi
            sleep 1
        done

        # Force kill if still running
        if ps -p $pid > /dev/null 2>&1; then
            echo "  ⚠️  Process $pid didn't stop gracefully, force killing..."
            kill -9 $pid
            echo "  ✓ Process $pid force killed"
        fi
    fi
done

echo ""
echo "=========================================="
echo "✅ All zeroclaw agents stopped"

# Check for any remaining processes
REMAINING=$(pgrep -f "zeroclaw gateway" ; pgrep -f "zeroclaw daemon")
if [ -n "$REMAINING" ]; then
    echo "⚠️  Warning: Some processes may still be running: $REMAINING"
    echo "You may need to manually kill them with: kill -9 $REMAINING"
else
    echo "✨ Swarm completely shut down"
fi
