#!/bin/bash

# ============================================================
# TicketBookBot - START ALL SERVICES
# PRESERVES Baileys session (does NOT clear auth_info)
# ============================================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🚀 Starting TicketBookBot Services${NC}"
echo "========================================"

PROJECT_DIR="$HOME/TicketBookBot"
VENV_DIR="$HOME/TicketBookBot_venv"
INSTALL_DIR="$HOME/TicketBookBot_prereqs"
BAILEYS_DIR="$INSTALL_DIR/baileys-gateway"
LOG_DIR="$PROJECT_DIR/logs"

# Create logs directory
mkdir -p "$LOG_DIR"

# ============================================================
# Function: Check if service is running
# ============================================================

is_running() {
    nc -z localhost $1 2>/dev/null
}

# ============================================================
# START POSTGRESQL
# ============================================================

echo -e "\n${YELLOW}1. Starting PostgreSQL...${NC}"
if command -v brew &> /dev/null; then
    brew services start postgresql 2>/dev/null || true
else
    sudo systemctl start postgresql 2>/dev/null || true
fi

if is_running 5432; then
    echo -e "${GREEN}✅ PostgreSQL is running${NC}"
else
    echo -e "${RED}❌ PostgreSQL failed to start${NC}"
fi

# ============================================================
# START REDIS
# ============================================================

echo -e "\n${YELLOW}2. Starting Redis...${NC}"
if command -v brew &> /dev/null; then
    brew services start redis 2>/dev/null || redis-server --daemonize yes 2>/dev/null || true
else
    sudo systemctl start redis-server 2>/dev/null || true
fi

if is_running 6379; then
    echo -e "${GREEN}✅ Redis is running${NC}"
else
    echo -e "${RED}❌ Redis failed to start${NC}"
fi

# ============================================================
# START OLLAMA
# ============================================================

echo -e "\n${YELLOW}3. Starting Ollama...${NC}"
if command -v ollama &> /dev/null; then
    if command -v brew &> /dev/null; then
        brew services start ollama 2>/dev/null || {
            ollama serve > "$LOG_DIR/ollama.log" 2>&1 &
        }
    else
        sudo systemctl start ollama 2>/dev/null || true
    fi
fi

if is_running 11434; then
    echo -e "${GREEN}✅ Ollama is running${NC}"
else
    echo -e "${YELLOW}⚠️  Ollama not running (optional)${NC}"
fi

# ============================================================
# START BAILEYS GATEWAY (PRESERVES SESSION)
# ============================================================

echo -e "\n${YELLOW}4. Starting Baileys Gateway...${NC}"

# Kill any existing Baileys processes
echo -e "${YELLOW}  Stopping existing Baileys processes...${NC}"
kill -9 $(lsof -ti :3001) 2>/dev/null && echo -e "${GREEN}  ✅ Killed process on port 3001${NC}" || echo -e "${GREEN}  ✅ Port 3001 was free${NC}"
pkill -f "node.*baileys" 2>/dev/null && echo -e "${GREEN}  ✅ Killed Baileys processes${NC}" || echo -e "${GREEN}  ✅ No Baileys processes${NC}"
pkill -f "node index.js" 2>/dev/null && echo -e "${GREEN}  ✅ Killed node processes${NC}" || echo -e "${GREEN}  ✅ No node processes${NC}"
sleep 2

# IMPORTANT: DO NOT clear auth_info - preserve session
echo -e "${YELLOW}  Preserving session (NOT clearing auth_info)...${NC}"
if [ -d "$BAILEYS_DIR/auth_info" ]; then
    echo -e "${GREEN}  ✅ Session preserved at $BAILEYS_DIR/auth_info${NC}"
    ls -la "$BAILEYS_DIR/auth_info/" 2>/dev/null || true
else
    echo -e "${YELLOW}  ⚠️  No session found. Will need QR scan.${NC}"
fi

# Start Baileys
cd "$BAILEYS_DIR"
if [ ! -d "node_modules" ]; then
    echo -e "${YELLOW}  Installing dependencies...${NC}"
    npm install
fi

echo -e "${YELLOW}  Starting Baileys on port 3001...${NC}"
npm start > "$LOG_DIR/baileys.log" 2>&1 &
BAILEYS_PID=$!
echo $BAILEYS_PID > "$LOG_DIR/baileys.pid"

sleep 5

if is_running 3001; then
    echo -e "${GREEN}✅ Baileys Gateway is running${NC}"
    echo -e "${BLUE}   📱 QR Code: http://localhost:3001/qr${NC}"
    echo -e "${BLUE}   📊 Status: http://localhost:3001/status${NC}"
else
    echo -e "${RED}❌ Baileys Gateway failed to start${NC}"
    echo -e "${YELLOW}   Check logs: tail -f $LOG_DIR/baileys.log${NC}"
fi

# ============================================================
# START DJANGO
# ============================================================

echo -e "\n${YELLOW}5. Starting Django...${NC}"
cd "$PROJECT_DIR"

# Kill existing Django
pkill -f "python manage.py runserver" 2>/dev/null || true
kill -9 $(lsof -ti :8000) 2>/dev/null || true
sleep 1

# Activate virtual environment
source "$VENV_DIR/bin/activate"

# Run migrations if needed
echo -e "${YELLOW}  Running migrations...${NC}"
python manage.py migrate --noinput 2>/dev/null || true

# Start Django
echo -e "${YELLOW}  Starting Django on port 8000...${NC}"
python manage.py runserver 0.0.0.0:8000 > "$LOG_DIR/django.log" 2>&1 &
DJANGO_PID=$!
echo $DJANGO_PID > "$LOG_DIR/django.pid"

deactivate
sleep 3

if is_running 8000; then
    echo -e "${GREEN}✅ Django is running${NC}"
else
    echo -e "${RED}❌ Django failed to start${NC}"
    echo -e "${YELLOW}   Check logs: tail -f $LOG_DIR/django.log${NC}"
fi

# ============================================================
# FINAL SUMMARY
# ============================================================

echo -e "\n${GREEN}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              ✅ ALL SERVICES STARTED                          ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""

echo -e "${BLUE}📋 SERVICES STATUS:${NC}"
echo -e "  • PostgreSQL:  $(is_running 5432 && echo "${GREEN}✅ Running${NC}" || echo "${RED}❌ Stopped${NC}")"
echo -e "  • Redis:       $(is_running 6379 && echo "${GREEN}✅ Running${NC}" || echo "${RED}❌ Stopped${NC}")"
echo -e "  • Ollama:      $(is_running 11434 && echo "${GREEN}✅ Running${NC}" || echo "${YELLOW}⚠️  Not running${NC}")"
echo -e "  • Baileys:     $(is_running 3001 && echo "${GREEN}✅ Running${NC}" || echo "${RED}❌ Stopped${NC}")"
echo -e "  • Django:      $(is_running 8000 && echo "${GREEN}✅ Running${NC}" || echo "${RED}❌ Stopped${NC}")"

echo ""
echo -e "${BLUE}🔗 URLs:${NC}"
echo -e "  • Django Admin: ${GREEN}http://localhost:8000/admin/${NC}"
echo -e "  • Baileys QR:   ${GREEN}http://localhost:3001/qr${NC}"
echo -e "  • Baileys Status: ${GREEN}http://localhost:3001/status${NC}"

echo ""
echo -e "${BLUE}🔑 Admin Credentials:${NC}"
echo -e "  • Username: ${GREEN}admin${NC}"
echo -e "  • Password: ${GREEN}admin123${NC}"

echo ""
echo -e "${BLUE}📝 Logs:${NC}"
echo -e "  • Baileys: tail -f $LOG_DIR/baileys.log"
echo -e "  • Django:  tail -f $LOG_DIR/django.log"

echo ""
echo -e "${YELLOW}🛑 To stop: ./stop_all.sh${NC}"
echo -e "${YELLOW}📊 To check: ./status.sh${NC}"

echo ""
echo -e "${GREEN}✅ All services started! Session preserved.${NC}"