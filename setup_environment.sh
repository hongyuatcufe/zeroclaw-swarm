#!/bin/bash

##############################################################################
# ZeroClaw Multi-Agent Swarm Environment Setup Script
#
# This script helps you set up the required environment and dependencies
#
# Usage: ./setup_environment.sh
##############################################################################

echo "🔧 ZeroClaw Multi-Agent Swarm Environment Setup"
echo "================================================"
echo ""

# Check if zeroclaw is installed
echo "Checking for zeroclaw..."
if command -v zeroclaw &> /dev/null; then
    version=$(zeroclaw --version 2>&1 || echo "unknown")
    echo "  ✓ zeroclaw is installed: $version"
else
    echo "  ✗ zeroclaw is not installed"
    echo ""
    echo "Please install zeroclaw first:"
    echo "  cargo install zeroclaw"
    echo ""
    echo "Or build from source:"
    echo "  git clone https://github.com/zeroclaw/zeroclaw"
    echo "  cd zeroclaw"
    echo "  cargo install --path ."
    echo ""
    exit 1
fi

echo ""

# Check for Ollama (required for Searcher agent)
echo "Checking for Ollama..."
if command -v ollama &> /dev/null; then
    echo "  ✓ Ollama is installed"

    # Check if mistral model is available
    if ollama list | grep -q "mistral"; then
        echo "  ✓ Mistral model is available"
    else
        echo "  ✗ Mistral model not found"
        echo ""
        echo "Pulling mistral model (this may take a few minutes)..."
        ollama pull mistral
        if [ $? -eq 0 ]; then
            echo "  ✓ Mistral model downloaded successfully"
        else
            echo "  ✗ Failed to download mistral model"
        fi
    fi
else
    echo "  ✗ Ollama is not installed"
    echo ""
    echo "Ollama is required for the Searcher agent (local model)."
    echo "Install it from: https://ollama.ai/download"
    echo ""
    echo "For macOS:"
    echo "  brew install ollama"
    echo ""
    echo "After installation, pull the mistral model:"
    echo "  ollama pull mistral"
    echo ""
fi

echo ""

# Check for required environment variables
echo "Checking environment variables..."

ENV_FILE="$HOME/zeroclaw_swarm/.env"
EXAMPLE_FILE="$HOME/zeroclaw_swarm/.env.example"

if [ -f "$ENV_FILE" ]; then
    echo "  ✓ .env file exists"
    source "$ENV_FILE"
else
    echo "  ✗ .env file not found"
    echo ""
    echo "Creating .env file from template..."
    if [ -f "$EXAMPLE_FILE" ]; then
        cp "$EXAMPLE_FILE" "$ENV_FILE"
        echo "  ✓ Created $ENV_FILE"
        echo ""
        echo "  ⚠️  Please edit $ENV_FILE and add your API keys"
    fi
fi

# Check specific API keys
if [ -z "$ANTHROPIC_API_KEY" ]; then
    echo "  ✗ ANTHROPIC_API_KEY not set (required for Manager)"
else
    echo "  ✓ ANTHROPIC_API_KEY is set"
fi

if [ -z "$OPENROUTER_API_KEY" ]; then
    echo "  ✗ OPENROUTER_API_KEY not set (required for Researcher)"
else
    echo "  ✓ OPENROUTER_API_KEY is set"
fi

echo ""

# Check if workspace directories exist
echo "Checking workspace directories..."
SWARM_DIR="$HOME/zeroclaw_swarm"
REQUIRED_DIRS=("manager/.zeroclaw" "researcher/.zeroclaw" "coder/.zeroclaw" "searcher/.zeroclaw")

ALL_EXIST=true
for dir in "${REQUIRED_DIRS[@]}"; do
    if [ -d "$SWARM_DIR/$dir" ]; then
        echo "  ✓ $dir exists"
    else
        echo "  ✗ $dir missing"
        ALL_EXIST=false
    fi
done

if [ "$ALL_EXIST" = false ]; then
    echo ""
    echo "  ⚠️  Some workspace directories are missing"
    echo "     This should have been created during setup"
fi

echo ""

# Create logs directories
echo "Creating logs directories..."
for agent in manager researcher coder searcher; do
    mkdir -p "$SWARM_DIR/$agent/logs"
done
echo "  ✓ Logs directories created"

echo ""

# Summary
echo "================================================"
echo "📋 Setup Summary"
echo "================================================"
echo ""

if command -v zeroclaw &> /dev/null && \
   command -v ollama &> /dev/null && \
   [ -n "$ANTHROPIC_API_KEY" ] && \
   [ -n "$OPENROUTER_API_KEY" ]; then
    echo "✅ Environment is ready!"
    echo ""
    echo "Next steps:"
    echo "  1. Start the swarm: ./start_swarm.sh"
    echo "  2. Check status: ./status_swarm.sh"
    echo "  3. Run tests: ./test_swarm.sh"
else
    echo "⚠️  Environment setup incomplete"
    echo ""
    echo "Please complete the following:"
    if ! command -v zeroclaw &> /dev/null; then
        echo "  - Install zeroclaw: cargo install zeroclaw"
    fi
    if ! command -v ollama &> /dev/null; then
        echo "  - Install Ollama: brew install ollama"
        echo "  - Pull mistral model: ollama pull mistral"
    fi
    if [ -z "$ANTHROPIC_API_KEY" ] || [ -z "$OPENROUTER_API_KEY" ]; then
        echo "  - Set API keys in $ENV_FILE"
    fi
fi

echo ""
