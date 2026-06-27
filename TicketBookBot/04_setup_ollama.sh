#!/bin/bash

# ============================================================
# Script 04: Setup Ollama
# ============================================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🤖 Setting up Ollama${NC}"
echo "========================================"

# Detect OS
if [[ "$OSTYPE" == "darwin"* ]]; then
    OS_TYPE="macos"
elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    OS_TYPE="linux"
else
    echo -e "${RED}❌ Unsupported OS: $OSTYPE${NC}"
    exit 1
fi

# Install Ollama if not installed
if ! command -v ollama &> /dev/null; then
    echo -e "${YELLOW}Installing Ollama...${NC}"
    curl -fsSL https://ollama.com/install.sh | sh
    if [[ "$OS_TYPE" == "linux" ]]; then
        sudo systemctl start ollama
        sudo systemctl enable ollama
    fi
    echo -e "${GREEN}✅ Ollama installed${NC}"
else
    echo -e "${GREEN}✅ Ollama already installed${NC}"
fi

# Start Ollama (macOS)
if [[ "$OS_TYPE" == "macos" ]]; then
    brew services start ollama 2>/dev/null || {
        echo -e "${YELLOW}Starting Ollama directly...${NC}"
        ollama serve > ~/TicketBookBot/logs/ollama.log 2>&1 &
    }
fi

sleep 3
echo -e "${GREEN}✅ Ollama setup complete!${NC}"