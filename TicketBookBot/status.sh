#!/bin/bash

# ============================================================
# TicketBookBot - CHECK SERVICE STATUS
# ============================================================

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}📊 TicketBookBot Service Status${NC}"
echo "========================================"

echo ""

# PostgreSQL
echo -n "  PostgreSQL (5432): "
if nc -z localhost 5432 2>/dev/null; then
    echo -e "${GREEN}✅ Running${NC}"
else
    echo -e "${RED}❌ Stopped${NC}"
fi

# Redis
echo -n "  Redis (6379): "
if nc -z localhost 6379 2>/dev/null; then
    echo -e "${GREEN}✅ Running${NC}"
else
    echo -e "${RED}❌ Stopped${NC}"
fi

# Ollama
echo -n "  Ollama (11434): "
if nc -z localhost 11434 2>/dev/null; then
    echo -e "${GREEN}✅ Running${NC}"
else
    echo -e "${RED}❌ Stopped${NC}"
fi

# Baileys
echo -n "  Baileys Gateway (3001): "
if nc -z localhost 3001 2>/dev/null; then
    echo -e "${GREEN}✅ Running${NC}"
else
    echo -e "${RED}❌ Stopped${NC}"
fi

# Django
echo -n "  Django (8000): "
if nc -z localhost 8000 2>/dev/null; then
    echo -e "${GREEN}✅ Running${NC}"
else
    echo -e "${RED}❌ Stopped${NC}"
fi

echo ""
echo -e "${BLUE}📁 Directories:${NC}"
echo "  Project:    ~/TicketBookBot"
echo "  Virtual Env: ~/TicketBookBot_venv"
echo "  Prereqs:    ~/TicketBookBot_prereqs"
echo "  Baileys:    ~/TicketBookBot_prereqs/baileys-gateway"
echo "  Logs:       ~/TicketBookBot/logs"

echo ""
echo -e "${BLUE}🔗 URLs:${NC}"
echo "  • Django Admin: http://localhost:8000/admin/"
echo "  • Baileys QR:   http://localhost:3001/qr"
echo "  • Baileys Status: http://localhost:3001/status"

echo ""
echo -e "${BLUE}🔑 Admin Credentials:${NC}"
echo "  • Username: admin"
echo "  • Password: admin123"