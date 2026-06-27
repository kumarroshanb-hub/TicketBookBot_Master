#!/bin/bash

# ============================================================
# Script 03: Setup Redis
# ============================================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🔴 Setting up Redis${NC}"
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

# Install Redis if not installed
if ! command -v redis-server &> /dev/null; then
    echo -e "${YELLOW}Installing Redis...${NC}"
    if [[ "$OS_TYPE" == "macos" ]]; then
        if ! command -v brew &> /dev/null; then
            echo -e "${RED}❌ Homebrew not found. Please install Homebrew first.${NC}"
            exit 1
        fi
        brew install redis
    else
        sudo apt-get update
        sudo apt-get install -y redis-server
    fi
    echo -e "${GREEN}✅ Redis installed${NC}"
else
    echo -e "${GREEN}✅ Redis already installed${NC}"
fi

# Start Redis
echo -e "${YELLOW}Starting Redis...${NC}"
if [[ "$OS_TYPE" == "macos" ]]; then
    brew services start redis 2>/dev/null || {
        echo -e "${YELLOW}Brew service failed, starting Redis directly...${NC}"
        redis-server --daemonize yes 2>/dev/null || true
    }
else
    sudo systemctl start redis-server
    sudo systemctl enable redis-server
fi

sleep 2

# Verify Redis is running
if redis-cli ping 2>/dev/null | grep -q "PONG"; then
    echo -e "${GREEN}✅ Redis is running on localhost:6379${NC}"
else
    echo -e "${RED}❌ Redis failed to start${NC}"
    echo -e "${YELLOW}Please start it manually: brew services start redis${NC}"
fi

echo -e "\n${GREEN}✅ Redis setup complete!${NC}"