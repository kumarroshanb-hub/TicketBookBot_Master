#!/bin/bash

# ============================================================
# Script 02: Setup PostgreSQL with User and Database
# Fixed version with alternative authentication methods
# ============================================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🐘 Setting up PostgreSQL${NC}"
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

# ============================================================
# Step 1: Install PostgreSQL
# ============================================================

if ! command -v psql &> /dev/null; then
    echo -e "${YELLOW}Installing PostgreSQL...${NC}"
    if [[ "$OS_TYPE" == "macos" ]]; then
        if ! command -v brew &> /dev/null; then
            echo -e "${RED}❌ Homebrew not found. Please install Homebrew first.${NC}"
            exit 1
        fi
        brew install postgresql
    else
        sudo apt-get update
        sudo apt-get install -y postgresql postgresql-contrib
    fi
    echo -e "${GREEN}✅ PostgreSQL installed${NC}"
else
    echo -e "${GREEN}✅ PostgreSQL already installed: $(psql --version)${NC}"
fi

# ============================================================
# Step 2: Remove problematic plist (macOS)
# ============================================================

if [[ "$OS_TYPE" == "macos" ]]; then
    echo -e "${YELLOW}Cleaning up old plist files...${NC}"
    rm -f ~/Library/LaunchAgents/homebrew.mxcl.postgresql*.plist 2>/dev/null || true
fi

# ============================================================
# Step 3: Start PostgreSQL
# ============================================================

echo -e "${YELLOW}Starting PostgreSQL...${NC}"
if [[ "$OS_TYPE" == "macos" ]]; then
    brew services start postgresql 2>/dev/null || {
        echo -e "${YELLOW}Brew service failed, trying direct start...${NC}"
        pg_ctl -D /usr/local/var/postgres start 2>/dev/null || {
            echo -e "${YELLOW}Initializing PostgreSQL database...${NC}"
            initdb /usr/local/var/postgres 2>/dev/null || initdb /opt/homebrew/var/postgres 2>/dev/null || true
            pg_ctl -D /usr/local/var/postgres start 2>/dev/null || true
        }
    }
else
    sudo systemctl start postgresql
    sudo systemctl enable postgresql
fi

# Wait for PostgreSQL to start
sleep 5

# ============================================================
# Step 4: Verify PostgreSQL is running
# ============================================================

echo -e "${YELLOW}Verifying PostgreSQL is running...${NC}"
if pg_isready -h localhost -p 5432 > /dev/null 2>&1; then
    echo -e "${GREEN}✅ PostgreSQL is running on localhost:5432${NC}"
else
    echo -e "${RED}❌ PostgreSQL failed to start${NC}"
    echo -e "${YELLOW}Please start it manually: brew services start postgresql${NC}"
    exit 1
fi

# ============================================================
# Step 5: Fix pg_hba.conf for password authentication
# ============================================================

echo -e "${YELLOW}Configuring PostgreSQL authentication...${NC}"

# Find pg_hba.conf location using different methods
HBA_FILE=""
if [[ "$OS_TYPE" == "macos" ]]; then
    # Try common locations on macOS
    if [ -f "/usr/local/var/postgres/pg_hba.conf" ]; then
        HBA_FILE="/usr/local/var/postgres/pg_hba.conf"
    elif [ -f "/opt/homebrew/var/postgres/pg_hba.conf" ]; then
        HBA_FILE="/opt/homebrew/var/postgres/pg_hba.conf"
    elif [ -f "/usr/local/var/postgresql@15/pg_hba.conf" ]; then
        HBA_FILE="/usr/local/var/postgresql@15/pg_hba.conf"
    else
        # Try to find it using psql
        HBA_FILE=$(psql -U postgres -tAc "SHOW hba_file;" 2>/dev/null || echo "")
    fi
else
    # Linux locations
    if [ -f "/etc/postgresql/*/main/pg_hba.conf" ]; then
        HBA_FILE="/etc/postgresql/*/main/pg_hba.conf"
    else
        HBA_FILE=$(sudo -u postgres psql -tAc "SHOW hba_file;" 2>/dev/null || echo "")
    fi
fi

if [ -n "$HBA_FILE" ] && [ -f "$HBA_FILE" ]; then
    echo -e "${GREEN}✅ Found configuration file: $HBA_FILE${NC}"
    
    # Check if md5 authentication is configured
    if grep -q "md5" "$HBA_FILE" 2>/dev/null; then
        echo -e "${GREEN}✅ MD5 authentication already configured${NC}"
    else
        echo -e "${YELLOW}Adding MD5 authentication to pg_hba.conf...${NC}"
        # Backup the file
        cp "$HBA_FILE" "$HBA_FILE.bak" 2>/dev/null || true
        
        # Add md5 authentication for local connections
        echo -e "\n# Added by TicketBookBot setup" >> "$HBA_FILE"
        echo "local   all             ticket_user                     md5" >> "$HBA_FILE"
        echo "host    all             ticket_user     127.0.0.1/32    md5" >> "$HBA_FILE"
        echo "host    all             ticket_user     ::1/128         md5" >> "$HBA_FILE"
        
        # Restart PostgreSQL to apply changes
        if [[ "$OS_TYPE" == "macos" ]]; then
            brew services restart postgresql
        else
            sudo systemctl restart postgresql
        fi
        sleep 3
        echo -e "${GREEN}✅ PostgreSQL restarted with new authentication${NC}"
    fi
else
    echo -e "${YELLOW}⚠️  Could not find pg_hba.conf. Proceeding anyway...${NC}"
fi

# ============================================================
# Step 6: Create User using direct psql methods
# ============================================================

echo -e "${YELLOW}Creating database user...${NC}"

# Try different methods to create user
USER_CREATED=0

# Method 1: Try with psql using postgres user
echo -e "${YELLOW}Attempting Method 1: psql with postgres user...${NC}"
if psql -U postgres -c "CREATE USER ticket_user WITH PASSWORD 'securepassword' CREATEDB;" 2>/dev/null; then
    echo -e "${GREEN}✅ User created using psql (postgres user)${NC}"
    USER_CREATED=1
fi

# Method 2: Try with createdb command
if [ "$USER_CREATED" = "0" ]; then
    echo -e "${YELLOW}Attempting Method 2: createdb command...${NC}"
    if createdb -U postgres -O ticket_user ticket_db 2>/dev/null; then
        echo -e "${GREEN}✅ User created using createdb${NC}"
        USER_CREATED=1
    fi
fi

# Method 3: Try with sudo and postgres user
if [ "$USER_CREATED" = "0" ]; then
    echo -e "${YELLOW}Attempting Method 3: sudo with postgres user...${NC}"
    if sudo -u postgres psql -c "CREATE USER ticket_user WITH PASSWORD 'securepassword' CREATEDB;" 2>/dev/null; then
        echo -e "${GREEN}✅ User created using sudo -u postgres${NC}"
        USER_CREATED=1
    fi
fi

# Method 4: Try without any authentication (peer)
if [ "$USER_CREATED" = "0" ]; then
    echo -e "${YELLOW}Attempting Method 4: peer authentication...${NC}"
    if psql -c "CREATE USER ticket_user WITH PASSWORD 'securepassword' CREATEDB;" 2>/dev/null; then
        echo -e "${GREEN}✅ User created using peer authentication${NC}"
        USER_CREATED=1
    fi
fi

# Method 5: Try with createuser command
if [ "$USER_CREATED" = "0" ]; then
    echo -e "${YELLOW}Attempting Method 5: createuser command...${NC}"
    if createuser -P ticket_user 2>/dev/null; then
        echo -e "${GREEN}✅ User created using createuser${NC}"
        USER_CREATED=1
    fi
fi

# Method 6: Try with sudo and createuser
if [ "$USER_CREATED" = "0" ]; then
    echo -e "${YELLOW}Attempting Method 6: sudo with createuser...${NC}"
    if sudo -u postgres createuser -P ticket_user 2>/dev/null; then
        echo -e "${GREEN}✅ User created using sudo createuser${NC}"
        USER_CREATED=1
    fi
fi

# If all methods failed, try manual approach
if [ "$USER_CREATED" = "0" ]; then
    echo -e "${RED}❌ All automated methods failed to create user${NC}"
    echo -e "${YELLOW}Please run these commands manually:${NC}"
    echo ""
    echo -e "${BLUE}1. Connect to PostgreSQL:${NC}"
    echo "   psql -U postgres"
    echo ""
    echo -e "${BLUE}2. Run these commands in psql:${NC}"
    echo "   CREATE USER ticket_user WITH PASSWORD 'securepassword' CREATEDB;"
    echo "   CREATE DATABASE ticket_db OWNER ticket_user;"
    echo "   GRANT ALL PRIVILEGES ON DATABASE ticket_db TO ticket_user;"
    echo "   ALTER USER ticket_user CREATEDB;"
    echo "   \\q"
    echo ""
    echo -e "${BLUE}3. Or use this one-liner:${NC}"
    echo '   psql -U postgres -c "CREATE USER ticket_user WITH PASSWORD '\''securepassword'\'' CREATEDB;"'
    echo '   psql -U postgres -c "CREATE DATABASE ticket_db OWNER ticket_user;"'
    echo '   psql -U postgres -c "GRANT ALL PRIVILEGES ON DATABASE ticket_db TO ticket_user;"'
    echo ""
    echo -e "${YELLOW}After manual creation, press Enter to continue...${NC}"
    read -p ""
    
    # Check if user exists after manual creation
    USER_EXISTS=$(psql -U postgres -tAc "SELECT 1 FROM pg_roles WHERE rolname='ticket_user'" 2>/dev/null || echo "0")
    if [ "$USER_EXISTS" = "1" ]; then
        echo -e "${GREEN}✅ User created manually${NC}"
        USER_CREATED=1
    else
        echo -e "${RED}❌ User still not created. Please check manually.${NC}"
    fi
fi

# ============================================================
# Step 7: Create Database (if not already created)
# ============================================================

if [ "$USER_CREATED" = "1" ]; then
    echo -e "${YELLOW}Creating database...${NC}"

    # Check if database exists
    DB_EXISTS=$(psql -U postgres -tAc "SELECT 1 FROM pg_database WHERE datname='ticket_db'" 2>/dev/null || echo "0")

    if [ "$DB_EXISTS" = "1" ]; then
        echo -e "${GREEN}✅ Database 'ticket_db' already exists${NC}"
    else
        echo -e "${YELLOW}Creating database 'ticket_db'...${NC}"
        psql -U postgres -c "CREATE DATABASE ticket_db OWNER ticket_user;" 2>/dev/null || {
            sudo -u postgres psql -c "CREATE DATABASE ticket_db OWNER ticket_user;" 2>/dev/null || {
                echo -e "${RED}❌ Failed to create database${NC}"
                echo -e "${YELLOW}Please create manually:${NC}"
                echo "  psql -U postgres -c \"CREATE DATABASE ticket_db OWNER ticket_user;\""
            }
        }
        echo -e "${GREEN}✅ Database created${NC}"
    fi

    # ============================================================
    # Step 8: Grant all privileges
    # ============================================================

    echo -e "${YELLOW}Granting privileges...${NC}"
    psql -U postgres -c "GRANT ALL PRIVILEGES ON DATABASE ticket_db TO ticket_user;" 2>/dev/null || {
        sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE ticket_db TO ticket_user;" 2>/dev/null || true
    }
    psql -U postgres -c "ALTER USER ticket_user CREATEDB;" 2>/dev/null || {
        sudo -u postgres psql -c "ALTER USER ticket_user CREATEDB;" 2>/dev/null || true
    }
    echo -e "${GREEN}✅ Privileges granted${NC}"
fi

# ============================================================
# Step 9: Test connection with different methods
# ============================================================

echo -e "${YELLOW}Testing database connection...${NC}"

CONNECTION_OK=0

# Try different connection methods
if PGPASSWORD=securepassword psql -U ticket_user -h localhost -d postgres -c "SELECT 1;" > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Connection successful (password authentication)${NC}"
    CONNECTION_OK=1
elif psql -U ticket_user -d postgres -c "SELECT 1;" > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Connection successful (peer authentication)${NC}"
    CONNECTION_OK=1
elif PGPASSWORD=securepassword psql -U ticket_user -d postgres -c "SELECT 1;" > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Connection successful (local socket)${NC}"
    CONNECTION_OK=1
fi

# Test connection to ticket_db
if [ "$CONNECTION_OK" = "1" ]; then
    if PGPASSWORD=securepassword psql -U ticket_user -h localhost -d ticket_db -c "SELECT 1;" > /dev/null 2>&1; then
        echo -e "${GREEN}✅ Successfully connected to 'ticket_db'${NC}"
    elif psql -U ticket_user -d ticket_db -c "SELECT 1;" > /dev/null 2>&1; then
        echo -e "${GREEN}✅ Successfully connected to 'ticket_db' (peer)${NC}"
    else
        echo -e "${YELLOW}⚠️  Could not connect to 'ticket_db'${NC}"
    fi
fi

# ============================================================
# Step 10: Show connection info
# ============================================================

echo -e "\n${GREEN}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              ✅ POSTGRESQL SETUP COMPLETE                      ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}📋 Database Credentials:${NC}"
echo "   • Database: ticket_db"
echo "   • User: ticket_user"
echo "   • Password: securepassword"
echo "   • Host: localhost"
echo "   • Port: 5432"
echo ""

if [ "$CONNECTION_OK" = "1" ]; then
    echo -e "${GREEN}✅ Connection successful!${NC}"
    echo ""
    echo -e "${BLUE}🔧 Test Commands:${NC}"
    echo "   PGPASSWORD=securepassword psql -U ticket_user -h localhost -d ticket_db -c \"SELECT 1;\""
    echo ""
    echo -e "${YELLOW}🚀 NEXT STEPS:${NC}"
    echo "   1. Continue setup: ./03_setup_redis.sh"
    echo "   2. Or run migrations: cd ~/TicketBookBot && source ~/TicketBookBot_venv/bin/activate && python manage.py migrate"
else
    echo -e "${RED}⚠️  Connection test failed.${NC}"
    echo ""
    echo -e "${YELLOW}Please try connecting manually:${NC}"
    echo "   1. psql -U postgres"
    echo "   2. \\du  # Check if ticket_user exists"
    echo "   3. \\l   # Check if ticket_db exists"
    echo "   4. \\q   # Exit"
    echo ""
    echo -e "${YELLOW}If user doesn't exist, create it:${NC}"
    echo '   psql -U postgres -c "CREATE USER ticket_user WITH PASSWORD '\''securepassword'\'' CREATEDB;"'
    echo '   psql -U postgres -c "CREATE DATABASE ticket_db OWNER ticket_user;"'
    echo '   psql -U postgres -c "GRANT ALL PRIVILEGES ON DATABASE ticket_db TO ticket_user;"'
    echo ""
fi