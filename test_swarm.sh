#!/bin/bash

##############################################################################
# ZeroClaw Multi-Agent Swarm Test Script
#
# This script tests all agents individually and then tests the complete
# multi-agent workflow through the manager
#
# Usage: ./test_swarm.sh
##############################################################################

set -e

SWARM_DIR="$HOME/zeroclaw_swarm"
AGENTS=("manager:8080" "researcher:8081" "coder:8082" "searcher:8083")

echo "🧪 ZeroClaw Multi-Agent Swarm Test Suite"
echo "=========================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test counters
PASSED=0
FAILED=0

# Function to test if an endpoint is reachable
test_endpoint() {
    local name=$1
    local port=$2
    local url="http://localhost:$port/webhook"

    echo -n "Testing $name endpoint... "

    if curl -s -f -m 5 -X POST "$url" \
        -H "Content-Type: application/json" \
        -d '{"message": "test"}' > /dev/null 2>&1; then
        echo -e "${GREEN}✓ PASS${NC}"
        ((PASSED++))
        return 0
    else
        echo -e "${RED}✗ FAIL${NC}"
        ((FAILED++))
        return 1
    fi
}

# Function to test agent functionality
test_agent_functionality() {
    local name=$1
    local port=$2
    local test_message=$3
    local url="http://localhost:$port/webhook"

    echo ""
    echo "Testing $name functionality..."
    echo "Request: $test_message"

    response=$(curl -s -m 30 -X POST "$url" \
        -H "Content-Type: application/json" \
        -d "{\"message\": \"$test_message\"}" 2>&1)

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Response received${NC}"
        echo "Response preview (first 200 chars):"
        echo "$response" | head -c 200
        echo ""
        echo "..."
        ((PASSED++))
        return 0
    else
        echo -e "${RED}✗ Failed to get response${NC}"
        echo "Error: $response"
        ((FAILED++))
        return 1
    fi
}

echo "📋 Phase 1: Connectivity Tests"
echo "==============================="
echo ""

# Test all endpoints for basic connectivity
for agent_spec in "${AGENTS[@]}"; do
    IFS=':' read -r name port <<< "$agent_spec"
    test_endpoint "$name" "$port"
done

echo ""
echo "📋 Phase 2: Individual Agent Functionality Tests"
echo "================================================="

# Test Searcher (simplest, uses local model)
if test_endpoint "searcher" "8083" > /dev/null 2>&1; then
    test_agent_functionality "searcher" "8083" "Search for Python tutorials"
else
    echo -e "${YELLOW}⚠️  Skipping searcher functionality test (endpoint unreachable)${NC}"
fi

# Test Researcher
if test_endpoint "researcher" "8081" > /dev/null 2>&1; then
    test_agent_functionality "researcher" "8081" "What is Rust programming language?"
else
    echo -e "${YELLOW}⚠️  Skipping researcher functionality test (endpoint unreachable)${NC}"
fi

# Test Coder
if test_endpoint "coder" "8082" > /dev/null 2>&1; then
    test_agent_functionality "coder" "8082" "Write a simple Hello World in Python"
else
    echo -e "${YELLOW}⚠️  Skipping coder functionality test (endpoint unreachable)${NC}"
fi

echo ""
echo "📋 Phase 3: Multi-Agent Orchestration Test"
echo "==========================================="

if test_endpoint "manager" "8080" > /dev/null 2>&1; then
    echo ""
    echo "Testing Manager orchestration with a complex task..."
    echo "This will test the manager's ability to delegate to specialists."
    echo ""

    task="Research what TypeScript is and write a simple example function with type annotations"

    echo "Task: $task"
    echo ""
    echo "Expected behavior:"
    echo "  1. Manager delegates to Researcher for TypeScript info"
    echo "  2. Manager delegates to Coder for example code"
    echo "  3. Manager synthesizes and returns combined response"
    echo ""
    echo -e "${YELLOW}⏳ This may take 10-30 seconds...${NC}"
    echo ""

    response=$(curl -s -m 60 -X POST "http://localhost:8080/webhook" \
        -H "Content-Type: application/json" \
        -d "{\"message\": \"$task\"}" 2>&1)

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Manager orchestration successful${NC}"
        echo ""
        echo "Response:"
        echo "=========="
        echo "$response"
        echo ""
        ((PASSED++))
    else
        echo -e "${RED}✗ Manager orchestration failed${NC}"
        echo "Error: $response"
        ((FAILED++))
    fi
else
    echo -e "${YELLOW}⚠️  Skipping orchestration test (manager endpoint unreachable)${NC}"
fi

echo ""
echo "=========================================="
echo "📊 Test Summary"
echo "=========================================="
echo -e "Passed: ${GREEN}$PASSED${NC}"
echo -e "Failed: ${RED}$FAILED${NC}"
echo ""

if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}✨ All tests passed!${NC}"
    echo ""
    echo "Your swarm is fully operational and ready to use."
    echo ""
    echo "Try a complex task:"
    echo "  curl -X POST http://localhost:8080/webhook \\"
    echo "    -H 'Content-Type: application/json' \\"
    echo "    -d '{\"message\": \"Research Rust async frameworks and write comparison code\"}'"
    exit 0
else
    echo -e "${RED}❌ Some tests failed${NC}"
    echo ""
    echo "Troubleshooting steps:"
    echo "  1. Check if all agents are running: ./status_swarm.sh"
    echo "  2. Check logs: tail -f ~/zeroclaw_swarm/*/logs/gateway_*.log"
    echo "  3. Verify API keys are set (ANTHROPIC_API_KEY, OPENROUTER_API_KEY)"
    echo "  4. Ensure Ollama is running: ollama list"
    exit 1
fi
