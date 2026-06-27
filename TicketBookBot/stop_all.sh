#!/bin/bash

# ============================================================
# TicketBookBot - STOP ALL SERVICES
# Preserves Baileys session (does NOT clear auth_info)
# ============================================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🛑 Stopping All Services${NC}"
echo "========================================"

PROJECT_DIR="$HOME/TicketBookBot"
VENV_DIR="$HOME/TicketBookBot_venv"
INSTALL_DIR="$HOME/TicketBookBot_prereqs"
BAILEYS_DIR="$INSTALL_DIR/baileys-gateway"
LOG_DIR="$PROJECT_DIR/logs"

# ============================================================
# STOP DJANGO
# ============================================================

echo -e "\n${YELLOW}1. Stopping Django...${NC}"

# Kill by PID file
if [ -f "$LOG_DIR/django.pid" ]; then
    DJANGO_PID=$(cat "$LOG_DIR/django.pid" 2>/dev/null)
    if [ -n "$DJANGO_PID" ] && kill -0 $DJANGO_PID 2>/dev/null; then
        kill $DJANGO_PID 2>/dev/null && echo -e "${GREEN}  ✅ Django stopped (PID: $DJANGO_PID)${NC}" || echo -e "${YELLOW}  ⚠️  Could not kill PID $DJANGO_PID${NC}"
    fi
    rm -f "$LOG_DIR/django.pid"
fi

# Kill by process name
pkill -f "python manage.py runserver" 2>/dev/null && echo -e "${GREEN}  ✅ Killed Django processes${NC}" || echo -e "${GREEN}  ✅ No Django processes found${NC}"

# Kill by port
kill -9 $(lsof -ti :8000) 2>/dev/null && echo -e "${GREEN}  ✅ Killed process on port 8000${NC}" || echo -e "${GREEN}  ✅ Port 8000 was free${NC}"

echo -e "${GREEN}✅ Django stopped${NC}"

# ============================================================
# STOP BAILEYS GATEWAY (PRESERVES SESSION)
# ============================================================

echo -e "\n${YELLOW}2. Stopping Baileys Gateway...${NC}"

# Kill by PID file
if [ -f "$LOG_DIR/baileys.pid" ]; then
    BAILEYS_PID=$(cat "$LOG_DIR/baileys.pid" 2>/dev/null)
    if [ -n "$BAILEYS_PID" ] && kill -0 $BAILEYS_PID 2>/dev/null; then
        kill $BAILEYS_PID 2>/dev/null && echo -e "${GREEN}  ✅ Baileys stopped (PID: $BAILEYS_PID)${NC}" || echo -e "${YELLOW}  ⚠️  Could not kill PID $BAILEYS_PID${NC}"
    fi
    rm -f "$LOG_DIR/baileys.pid"
fi

# Kill by process name
pkill -f "node.*baileys" 2>/dev/null && echo -e "${GREEN}  ✅ Killed Baileys processes${NC}" || echo -e "${GREEN}  ✅ No Baileys processes found${NC}"
pkill -f "node index.js" 2>/dev/null && echo -e "${GREEN}  ✅ Killed node processes${NC}" || echo -e "${GREEN}  ✅ No node processes found${NC}"

# Kill by port
kill -9 $(lsof -ti :3001) 2>/dev/null && echo -e "${GREEN}  ✅ Killed process on port 3001${NC}" || echo -e "${GREEN}  ✅ Port 3001 was free${NC}"

# IMPORTANT: DO NOT clear auth_info - preserve session for next start
echo -e "${YELLOW}  Preserving session (NOT clearing auth_info)...${NC}"
if [ -d "$BAILEYS_DIR/auth_info" ] && [ -f "$BAILEYS_DIR/auth_info/creds.json" ]; then
    echo -e "${GREEN}  ✅ Session preserved at $BAILEYS_DIR/auth_info${NC}"
    echo -e "${GREEN}  ✅ creds.json exists - will auto-reconnect on next start${NC}"
else
    echo -e "${YELLOW}  ⚠️  No session found to preserve${NC}"
fi

echo -e "${GREEN}✅ Baileys Gateway stopped (session preserved)${NC}"

# ============================================================
# STOP POSTGRESQL
# ============================================================

echo -e "\n${YELLOW}3. Stopping PostgreSQL...${NC}"

if command -v brew &> /dev/null; then
    brew services stop postgresql 2>/dev/null && echo -e "${GREEN}  ✅ PostgreSQL stopped (brew)${NC}" || echo -e "${YELLOW}  ⚠️  PostgreSQL not running via brew${NC}"
else
    sudo systemctl stop postgresql 2>/dev/null && echo -e "${GREEN}  ✅ PostgreSQL stopped (systemctl)${NC}" || echo -e "${YELLOW}  ⚠️  PostgreSQL not running${NC}"
fi

# Kill any remaining postgres processes
pkill -f postgres 2>/dev/null && echo -e "${GREEN}  ✅ Killed remaining postgres processes${NC}" || echo -e "${GREEN}  ✅ No postgres processes found${NC}"

echo -e "${GREEN}✅ PostgreSQL stopped${NC}"

# ============================================================
# STOP REDIS
# ============================================================

echo -e "\n${YELLOW}4. Stopping Redis...${NC}"

if command -v brew &> /dev/null; then
    brew services stop redis 2>/dev/null && echo -e "${GREEN}  ✅ Redis stopped (brew)${NC}" || echo -e "${YELLOW}  ⚠️  Redis not running via brew${NC}"
else
    sudo systemctl stop redis-server 2>/dev/null && echo -e "${GREEN}  ✅ Redis stopped (systemctl)${NC}" || echo -e "${YELLOW}  ⚠️  Redis not running${NC}"
fi

# Kill any remaining redis processes
pkill -f redis 2>/dev/null && echo -e "${GREEN}  ✅ Killed remaining redis processes${NC}" || echo -e "${GREEN}  ✅ No redis processes found${NC}"

echo -e "${GREEN}✅ Redis stopped${NC}"

# ============================================================
# STOP OLLAMA (Optional)
# ============================================================

echo -e "\n${YELLOW}5. Stopping Ollama...${NC}"

if command -v brew &> /dev/null; then
    brew services stop ollama 2>/dev/null && echo -e "${GREEN}  ✅ Ollama stopped (brew)${NC}" || echo -e "${YELLOW}  ⚠️  Ollama not running via brew${NC}"
else
    sudo systemctl stop ollama 2>/dev/null && echo -e "${GREEN}  ✅ Ollama stopped (systemctl)${NC}" || echo -e "${YELLOW}  ⚠️  Ollama not running${NC}"
fi

# Kill any remaining ollama processes
pkill -f ollama 2>/dev/null && echo -e "${GREEN}  ✅ Killed remaining ollama processes${NC}" || echo -e "${GREEN}  ✅ No ollama processes found${NC}"

echo -e "${GREEN}✅ Ollama stopped${NC}"

# ============================================================
# VERIFY ALL PORTS ARE FREE
# ============================================================

echo -e "\n${YELLOW}6. Verifying all ports are free...${NC}"

PORTS=("5432" "6379" "3001" "8000" "11434")
SERVICES=("PostgreSQL" "Redis" "Baileys" "Django" "Ollama")

for i in "${!PORTS[@]}"; do
    PORT="${PORTS[$i]}"
    SERVICE="${SERVICES[$i]}"
    if lsof -i :$PORT > /dev/null 2>&1; then
        echo -e "${RED}  ⚠️  $SERVICE still running on port $PORT${NC}"
        # Force kill
        kill -9 $(lsof -ti :$PORT) 2>/dev/null || true
        echo -e "${YELLOW}  ✅ Force killed process on port $PORT${NC}"
    else
        echo -e "${GREEN}  ✅ $SERVICE port $PORT is free${NC}"
    fi
done

# ============================================================
# CLEAN UP PID FILES
# ============================================================

echo -e "\n${YELLOW}7. Cleaning up PID files...${NC}"
rm -f "$LOG_DIR"/*.pid 2>/dev/null && echo -e "${GREEN}  ✅ PID files cleaned${NC}" || echo -e "${GREEN}  ✅ No PID files to clean${NC}"

# ============================================================
# FINAL SUMMARY
# ============================================================

echo -e "\n${GREEN}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              ✅ ALL SERVICES STOPPED                          ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}📋 Stopped Services:${NC}"
echo -e "  • ${GREEN}Django${NC} (Port 8000)"
echo -e "  • ${GREEN}Baileys${NC} (Port 3001) - ${YELLOW}Session preserved${NC}"
echo -e "  • ${GREEN}PostgreSQL${NC} (Port 5432)"
echo -e "  • ${GREEN}Redis${NC} (Port 6379)"
echo -e "  • ${GREEN}Ollama${NC} (Port 11434)"
echo ""
echo -e "${YELLOW}📝 Baileys Session:${NC}"
if [ -d "$BAILEYS_DIR/auth_info" ] && [ -f "$BAILEYS_DIR/auth_info/creds.json" ]; then
    echo -e "  ${GREEN}✅ Session preserved at: $BAILEYS_DIR/auth_info${NC}"
    echo -e "  ${GREEN}✅ Will auto-reconnect on next start${NC}"
else
    echo -e "  ${YELLOW}⚠️  No session found${NC}"
    echo -e "  ${YELLOW}Will need QR scan on next start${NC}"
fi
echo ""
echo -e "${BLUE}🚀 Next Steps:${NC}"
echo -e "  • Start: ${GREEN}./start_all.sh${NC}"
echo -e "  • Status: ${GREEN}./status.sh${NC}"
echo -e "  • Restart Baileys only: ${GREEN}~/TicketBookBot_prereqs/start-baileys.sh${NC}"
echo ""
echo -e "${GREEN}All services stopped successfully! 🎬${NC}"