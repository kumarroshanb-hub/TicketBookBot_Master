#!/bin/bash

# ============================================================
# COMPLETE REMOVAL - Remove ALL Services
# PostgreSQL, Redis, Baileys, Django, Celery, etc.
# ============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${RED}⚠️  WARNING: This will remove ALL services and data!${NC}"
echo -e "${RED}This includes: PostgreSQL, Redis, Baileys, Django, and all data.${NC}"
echo ""
read -p "Are you sure you want to continue? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}Cancelled.${NC}"
    exit 0
fi

echo -e "${BLUE}🗑️  COMPLETE REMOVAL STARTED${NC}"
echo "========================================"

PROJECT_DIR="$HOME/TicketBookBot"
VENV_DIR="$HOME/TicketBookBot_venv"
INSTALL_DIR="$HOME/TicketBookBot_prereqs"
BAILEYS_DIR="$INSTALL_DIR/baileys-gateway"
LOG_DIR="$PROJECT_DIR/logs"

# ============================================================
# Step 1: Stop All Services
# ============================================================

echo -e "\n${YELLOW}Step 1: Stopping all services...${NC}"

# Stop Django
echo -e "  Stopping Django..."
pkill -f "python manage.py runserver" 2>/dev/null || true
kill -9 $(lsof -ti :8000) 2>/dev/null || true
echo -e "  ${GREEN}✅ Django stopped${NC}"

# Stop Celery
echo -e "  Stopping Celery..."
pkill -f "celery -A core worker" 2>/dev/null || true
pkill -f "celery" 2>/dev/null || true
echo -e "  ${GREEN}✅ Celery stopped${NC}"

# Stop Baileys
echo -e "  Stopping Baileys..."
pkill -f "node.*baileys" 2>/dev/null || true
pkill -f "node index.js" 2>/dev/null || true
kill -9 $(lsof -ti :3001) 2>/dev/null || true
echo -e "  ${GREEN}✅ Baileys stopped${NC}"

# Stop Redis
echo -e "  Stopping Redis..."
if command -v brew &> /dev/null; then
    brew services stop redis 2>/dev/null || true
else
    sudo systemctl stop redis-server 2>/dev/null || true
fi
pkill -f redis 2>/dev/null || true
echo -e "  ${GREEN}✅ Redis stopped${NC}"

# Stop PostgreSQL
echo -e "  Stopping PostgreSQL..."
if command -v brew &> /dev/null; then
    brew services stop postgresql 2>/dev/null || true
else
    sudo systemctl stop postgresql 2>/dev/null || true
fi
pkill -f postgres 2>/dev/null || true
echo -e "  ${GREEN}✅ PostgreSQL stopped${NC}"

# Stop Ollama
echo -e "  Stopping Ollama..."
if command -v brew &> /dev/null; then
    brew services stop ollama 2>/dev/null || true
else
    sudo systemctl stop ollama 2>/dev/null || true
fi
pkill -f ollama 2>/dev/null || true
echo -e "  ${GREEN}✅ Ollama stopped${NC}"

# ============================================================
# Step 2: Remove Virtual Environment
# ============================================================

echo -e "\n${YELLOW}Step 2: Removing virtual environment...${NC}"
if [ -d "$VENV_DIR" ]; then
    rm -rf "$VENV_DIR"
    echo -e "  ${GREEN}✅ Virtual environment removed${NC}"
else
    echo -e "  ${GREEN}✅ No virtual environment found${NC}"
fi

# ============================================================
# Step 3: Remove Project Directory
# ============================================================

echo -e "\n${YELLOW}Step 3: Removing project directory...${NC}"
if [ -d "$PROJECT_DIR" ]; then
    rm -rf "$PROJECT_DIR"
    echo -e "  ${GREEN}✅ Project directory removed${NC}"
else
    echo -e "  ${GREEN}✅ No project directory found${NC}"
fi

# ============================================================
# Step 4: Remove Prerequisites Directory
# ============================================================

echo -e "\n${YELLOW}Step 4: Removing prerequisites directory...${NC}"
if [ -d "$INSTALL_DIR" ]; then
    rm -rf "$INSTALL_DIR"
    echo -e "  ${GREEN}✅ Prerequisites directory removed${NC}"
else
    echo -e "  ${GREEN}✅ No prerequisites directory found${NC}"
fi

# ============================================================
# Step 5: Remove PostgreSQL Data
# ============================================================

echo -e "\n${YELLOW}Step 5: Removing PostgreSQL data...${NC}"
if [ -d "/usr/local/var/postgres" ]; then
    rm -rf /usr/local/var/postgres
    echo -e "  ${GREEN}✅ PostgreSQL data removed (Intel Mac)${NC}"
fi
if [ -d "/opt/homebrew/var/postgres" ]; then
    rm -rf /opt/homebrew/var/postgres
    echo -e "  ${GREEN}✅ PostgreSQL data removed (Apple Silicon)${NC}"
fi

# ============================================================
# Step 6: Uninstall PostgreSQL
# ============================================================

echo -e "\n${YELLOW}Step 6: Uninstalling PostgreSQL...${NC}"
if command -v brew &> /dev/null; then
    brew uninstall postgresql 2>/dev/null || true
    echo -e "  ${GREEN}✅ PostgreSQL uninstalled${NC}"
else
    sudo apt-get remove -y postgresql postgresql-contrib 2>/dev/null || true
    echo -e "  ${GREEN}✅ PostgreSQL uninstalled${NC}"
fi

# ============================================================
# Step 7: Uninstall Redis
# ============================================================

echo -e "\n${YELLOW}Step 7: Uninstalling Redis...${NC}"
if command -v brew &> /dev/null; then
    brew uninstall redis 2>/dev/null || true
    echo -e "  ${GREEN}✅ Redis uninstalled${NC}"
else
    sudo apt-get remove -y redis-server 2>/dev/null || true
    echo -e "  ${GREEN}✅ Redis uninstalled${NC}"
fi

# ============================================================
# Step 8: Uninstall Ollama
# ============================================================

echo -e "\n${YELLOW}Step 8: Uninstalling Ollama...${NC}"
if command -v ollama &> /dev/null; then
    # Ollama might not have a clean uninstall via brew
    if command -v brew &> /dev/null; then
        brew uninstall ollama 2>/dev/null || true
    fi
    # Remove Ollama data
    rm -rf ~/.ollama 2>/dev/null || true
    echo -e "  ${GREEN}✅ Ollama uninstalled${NC}"
fi

# ============================================================
# Step 9: Clean Homebrew
# ============================================================

echo -e "\n${YELLOW}Step 9: Cleaning Homebrew...${NC}"
if command -v brew &> /dev/null; then
    brew cleanup 2>/dev/null || true
    echo -e "  ${GREEN}✅ Homebrew cleaned${NC}"
fi

# ============================================================
# Step 10: Remove plist files
# ============================================================

echo -e "\n${YELLOW}Step 10: Removing plist files...${NC}"
rm -f ~/Library/LaunchAgents/homebrew.mxcl.postgresql*.plist 2>/dev/null || true
rm -f ~/Library/LaunchAgents/homebrew.mxcl.redis*.plist 2>/dev/null || true
rm -f ~/Library/LaunchAgents/homebrew.mxcl.ollama*.plist 2>/dev/null || true
echo -e "  ${GREEN}✅ Plist files removed${NC}"

# ============================================================
# Summary
# ============================================================

echo -e "\n${GREEN}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              ✅ REMOVAL COMPLETE                              ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${RED}📋 Removed Components:${NC}"
echo "   • Django project directory"
echo "   • Python virtual environment"
echo "   • Baileys Gateway"
echo "   • Celery"
echo "   • PostgreSQL (including data)"
echo "   • Redis"
echo "   • Ollama"
echo "   • All plist files"
echo ""
echo -e "${YELLOW}🚀 NEXT STEPS:${NC}"
echo "   1. Run: ./01_reinstall_everything.sh"
echo "   2. Or run the individual setup scripts in order"
echo ""