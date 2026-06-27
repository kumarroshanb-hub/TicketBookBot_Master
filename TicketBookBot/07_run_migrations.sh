#!/bin/bash

# ============================================================
# Script 07: Run Django Migrations and Create Superuser
# ============================================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🔄 Running Django Migrations${NC}"
echo "========================================"

PROJECT_DIR="$HOME/TicketBookBot"
VENV_DIR="$HOME/TicketBookBot_venv"

# Check if PostgreSQL is running
echo -e "${YELLOW}Checking PostgreSQL status...${NC}"
if ! pg_isready -h localhost -p 5432 > /dev/null 2>&1; then
    echo -e "${RED}❌ PostgreSQL is not running${NC}"
    echo -e "${YELLOW}Please start it first: brew services start postgresql${NC}"
    exit 1
fi
echo -e "${GREEN}✅ PostgreSQL is running${NC}"

# Create database if it doesn't exist
echo -e "${YELLOW}Checking if database exists...${NC}"
DB_EXISTS=$(psql -U postgres -tAc "SELECT 1 FROM pg_database WHERE datname='ticket_db'" 2>/dev/null || echo "0")

if [ "$DB_EXISTS" = "1" ]; then
    echo -e "${GREEN}✅ Database 'ticket_db' already exists${NC}"
else
    echo -e "${YELLOW}Creating database 'ticket_db'...${NC}"
    psql -U postgres -c "CREATE DATABASE ticket_db OWNER ticket_user;" 2>/dev/null || {
        sudo -u postgres psql -c "CREATE DATABASE ticket_db OWNER ticket_user;" 2>/dev/null || {
            echo -e "${RED}❌ Failed to create database${NC}"
            echo -e "${YELLOW}Please create manually: psql -U postgres -c \"CREATE DATABASE ticket_db OWNER ticket_user;\"${NC}"
            exit 1
        }
    }
    psql -U postgres -c "GRANT ALL PRIVILEGES ON DATABASE ticket_db TO ticket_user;" 2>/dev/null || true
    echo -e "${GREEN}✅ Database created${NC}"
fi

# Activate virtual environment
echo -e "${YELLOW}Activating virtual environment...${NC}"
source "$VENV_DIR/bin/activate"

cd "$PROJECT_DIR"

# Run migrations
echo -e "${YELLOW}Running migrations...${NC}"
python manage.py makemigrations
python manage.py migrate

# Create superuser
echo -e "${YELLOW}Creating superuser...${NC}"
python manage.py shell -c "
from django.contrib.auth.models import User
if not User.objects.filter(is_superuser=True).exists():
    User.objects.create_superuser('admin', 'admin@example.com', 'admin123')
    print('✅ Admin user created: admin/admin123')
" 2>/dev/null || {
    echo -e "${YELLOW}Superuser creation failed. Run manually:${NC}"
    echo -e "  python manage.py createsuperuser"
}

deactivate

echo -e "\n${GREEN}✅ Migrations complete!${NC}"
echo -e "${BLUE}🔑 Admin Credentials:${NC}"
echo "   • Username: admin"
echo "   • Password: admin123"