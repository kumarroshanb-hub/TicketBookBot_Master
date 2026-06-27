#!/bin/bash

# ============================================================
# Script 01: Setup Python 3.11 and Virtual Environment
# ============================================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}📦 Setting up Python 3.11 and Virtual Environment${NC}"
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
echo -e "${GREEN}✅ Detected OS: $OS_TYPE${NC}"

# Install Homebrew (macOS only)
if [[ "$OS_TYPE" == "macos" ]]; then
    if ! command -v brew &> /dev/null; then
        echo -e "${YELLOW}Installing Homebrew...${NC}"
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        if [[ -f "$HOME/.zshrc" ]]; then
            echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$HOME/.zshrc"
            eval "$(/opt/homebrew/bin/brew shellenv)"
        fi
        echo -e "${GREEN}✅ Homebrew installed${NC}"
    else
        echo -e "${GREEN}✅ Homebrew already installed${NC}"
    fi
fi

# Install Python 3.11
if ! command -v python3.11 &> /dev/null; then
    echo -e "${YELLOW}Installing Python 3.11...${NC}"
    if [[ "$OS_TYPE" == "macos" ]]; then
        brew install python@3.11
        brew link --overwrite python@3.11
    else
        sudo apt-get update
        sudo apt-get install -y python3.11 python3.11-venv python3.11-dev
    fi
    echo -e "${GREEN}✅ Python 3.11 installed${NC}"
else
    echo -e "${GREEN}✅ Python 3.11 already installed: $(python3.11 --version)${NC}"
fi

# Create virtual environment
VENV_DIR="$HOME/TicketBookBot_venv"
if [ -d "$VENV_DIR" ]; then
    echo -e "${YELLOW}Removing old virtual environment...${NC}"
    rm -rf "$VENV_DIR"
fi

echo -e "${YELLOW}Creating virtual environment...${NC}"
python3.11 -m venv "$VENV_DIR"
echo -e "${GREEN}✅ Virtual environment created at: $VENV_DIR${NC}"

# Activate and upgrade pip
source "$VENV_DIR/bin/activate"
pip install --upgrade pip
deactivate

echo -e "\n${GREEN}✅ Python setup complete!${NC}"
echo -e "${YELLOW}Virtual environment: $VENV_DIR${NC}"
echo -e "${YELLOW}Activate: source $VENV_DIR/bin/activate${NC}"