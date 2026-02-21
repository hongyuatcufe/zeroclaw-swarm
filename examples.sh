#!/bin/bash

##############################################################################
# ZeroClaw Multi-Agent Swarm Example Usage
#
# This script contains example commands for testing the swarm
#
# Usage: ./examples.sh [example_number]
#   or run individual examples by copying the curl commands
##############################################################################

MANAGER_URL="http://localhost:8080/webhook"

echo "🎯 ZeroClaw Multi-Agent Swarm Examples"
echo "======================================"
echo ""

if [ -z "$1" ]; then
    echo "Usage: ./examples.sh [1-7]"
    echo ""
    echo "Available examples:"
    echo "  1 - Simple question (single agent)"
    echo "  2 - Research task"
    echo "  3 - Code generation task"
    echo "  4 - Web search task"
    echo "  5 - Multi-agent: Research + Code"
    echo "  6 - Multi-agent: Search + Analysis"
    echo "  7 - Complex: Research + Code + Documentation"
    echo ""
    echo "Or run the commands directly:"
    echo ""
    cat "$0" | grep -A 5 "# Example [0-9]:"
    exit 0
fi

case $1 in
    1)
        echo "📝 Example 1: Simple Question"
        echo "This tests basic Manager functionality"
        echo ""
        # Example 1: Simple question
        curl -X POST "$MANAGER_URL" \
            -H "Content-Type: application/json" \
            -d '{"message": "What is Python and why is it popular?"}'
        ;;

    2)
        echo "🔬 Example 2: Research Task"
        echo "This delegates to the Researcher specialist"
        echo ""
        # Example 2: Research task
        curl -X POST "$MANAGER_URL" \
            -H "Content-Type: application/json" \
            -d '{"message": "Research the differences between Rust and Go programming languages. Focus on memory safety, concurrency, and use cases."}'
        ;;

    3)
        echo "💻 Example 3: Code Generation"
        echo "This delegates to the Coder specialist"
        echo ""
        # Example 3: Code generation
        curl -X POST "$MANAGER_URL" \
            -H "Content-Type: application/json" \
            -d '{"message": "Write a Python function that validates email addresses using regex. Include error handling and type hints."}'
        ;;

    4)
        echo "🔍 Example 4: Web Search"
        echo "This delegates to the Searcher specialist"
        echo ""
        # Example 4: Web search
        curl -X POST "$MANAGER_URL" \
            -H "Content-Type: application/json" \
            -d '{"message": "Search for the latest updates on React Server Components released in 2024"}'
        ;;

    5)
        echo "🔬💻 Example 5: Research + Code (Multi-Agent)"
        echo "This involves both Researcher and Coder"
        echo "Expected: Research OAuth2, then generate implementation"
        echo ""
        # Example 5: Multi-agent orchestration (Research + Code)
        curl -X POST "$MANAGER_URL" \
            -H "Content-Type: application/json" \
            -d '{"message": "Research OAuth2 authentication flow and then write a Python implementation using the best practices you found"}'
        ;;

    6)
        echo "🔍🔬 Example 6: Search + Analysis (Multi-Agent)"
        echo "This involves Searcher and Researcher"
        echo "Expected: Search for news, then analyze trends"
        echo ""
        # Example 6: Search + Analysis
        curl -X POST "$MANAGER_URL" \
            -H "Content-Type: application/json" \
            -d '{"message": "Search for recent AI developments in 2024 and analyze the key trends"}'
        ;;

    7)
        echo "🔬💻📝 Example 7: Complete Workflow (Multi-Agent)"
        echo "This involves Researcher, Coder, and potentially Searcher"
        echo "Expected: Research async patterns, generate code, create documentation"
        echo ""
        # Example 7: Complete workflow
        curl -X POST "$MANAGER_URL" \
            -H "Content-Type: application/json" \
            -d '{"message": "Research Rust async programming patterns, write example code demonstrating tokio::spawn and async/await, and explain how it works"}'
        ;;

    *)
        echo "Invalid example number. Please choose 1-7"
        exit 1
        ;;
esac

echo ""
echo ""
echo "======================================"
