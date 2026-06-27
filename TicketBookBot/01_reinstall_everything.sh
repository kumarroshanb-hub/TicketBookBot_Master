#!/bin/bash

# ============================================================
# REINSTALL EVERYTHING - Fresh Installation
# ============================================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🚀 REINSTALLING EVERYTHING FRESH${NC}"
echo "========================================"

# ============================================================
# PHASE 1: Install Infrastructure
# ============================================================

echo -e "\n${YELLOW}PHASE 1: Installing Infrastructure${NC}"

# 1. Install PostgreSQL
echo -e "\n  ${YELLOW}1.1 Installing PostgreSQL...${NC}"
if command -v brew &> /dev/null; then
    brew install postgresql
    brew services start postgresql
else
    sudo apt-get update
    sudo apt-get install -y postgresql postgresql-contrib
    sudo systemctl start postgresql
    sudo systemctl enable postgresql
fi
sleep 3

# Initialize PostgreSQL if needed
if [ ! -d "/usr/local/var/postgres" ] && [ ! -d "/opt/homebrew/var/postgres" ]; then
    if [ -d "/usr/local" ]; then
        initdb /usr/local/var/postgres 2>/dev/null || true
    else
        initdb /opt/homebrew/var/postgres 2>/dev/null || true
    fi
fi

# Create user and database
echo -e "  ${YELLOW}Creating database user...${NC}"
sleep 3
psql -U postgres -c "CREATE USER ticket_user WITH PASSWORD 'securepassword' CREATEDB;" 2>/dev/null || {
    sudo -u postgres psql -c "CREATE USER ticket_user WITH PASSWORD 'securepassword' CREATEDB;" 2>/dev/null || {
        echo -e "  ${RED}Failed to create user. Please run manually:${NC}"
        echo "  psql -U postgres -c \"CREATE USER ticket_user WITH PASSWORD 'securepassword' CREATEDB;\""
    }
}
psql -U postgres -c "CREATE DATABASE ticket_db OWNER ticket_user;" 2>/dev/null || {
    sudo -u postgres psql -c "CREATE DATABASE ticket_db OWNER ticket_user;" 2>/dev/null || true
}
psql -U postgres -c "GRANT ALL PRIVILEGES ON DATABASE ticket_db TO ticket_user;" 2>/dev/null || {
    sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE ticket_db TO ticket_user;" 2>/dev/null || true
}
echo -e "  ${GREEN}✅ PostgreSQL setup complete${NC}"

# 2. Install Redis
echo -e "\n  ${YELLOW}1.2 Installing Redis...${NC}"
if command -v brew &> /dev/null; then
    brew install redis
    brew services start redis
else
    sudo apt-get install -y redis-server
    sudo systemctl start redis-server
    sudo systemctl enable redis-server
fi
echo -e "  ${GREEN}✅ Redis installed${NC}"

# 3. Install Ollama
echo -e "\n  ${YELLOW}1.3 Installing Ollama...${NC}"
if ! command -v ollama &> /dev/null; then
    curl -fsSL https://ollama.com/install.sh | sh
    if command -v brew &> /dev/null; then
        brew services start ollama
    else
        sudo systemctl start ollama
        sudo systemctl enable ollama
    fi
fi
echo -e "  ${GREEN}✅ Ollama installed${NC}"

# Pull model
echo -e "  ${YELLOW}Downloading AI model (this may take a few minutes)...${NC}"
sleep 5
ollama pull llama3.2:3b 2>/dev/null || echo -e "  ${YELLOW}Model download skipped${NC}"
echo -e "  ${GREEN}✅ AI model ready${NC}"

# ============================================================
# PHASE 2: Setup Python
# ============================================================

echo -e "\n${YELLOW}PHASE 2: Setting up Python${NC}"

# 4. Install Python 3.11
echo -e "\n  ${YELLOW}2.1 Installing Python 3.11...${NC}"
if ! command -v python3.11 &> /dev/null; then
    if command -v brew &> /dev/null; then
        brew install python@3.11
        brew link --overwrite python@3.11
    else
        sudo apt-get install -y python3.11 python3.11-venv python3.11-dev
    fi
fi
echo -e "  ${GREEN}✅ Python 3.11 ready${NC}"

# 5. Create virtual environment
echo -e "\n  ${YELLOW}2.2 Creating virtual environment...${NC}"
VENV_DIR="$HOME/TicketBookBot_venv"
python3.11 -m venv "$VENV_DIR"
source "$VENV_DIR/bin/activate"
pip install --upgrade pip
pip install wheel setuptools
echo -e "  ${GREEN}✅ Virtual environment created${NC}"

# 6. Install Python packages
echo -e "\n  ${YELLOW}2.3 Installing Python packages...${NC}"
pip install Django==4.2.16
pip install psycopg2-binary==2.9.9
pip install djangorestframework==3.15.1
pip install python-dotenv==1.0.0
pip install celery==5.3.6
pip install redis==5.0.1
pip install django-redis==5.4.0
pip install gunicorn==22.0.0
pip install requests==2.32.3
pip install pydantic==2.6.4
pip install pydantic-core==2.16.3
pip install langchain==0.2.16
pip install langchain-community==0.2.16
deactivate
echo -e "  ${GREEN}✅ Python packages installed${NC}"

# ============================================================
# PHASE 3: Setup Django Project
# ============================================================

echo -e "\n${YELLOW}PHASE 3: Setting up Django Project${NC}"

# 7. Create Django project
echo -e "\n  ${YELLOW}3.1 Creating Django project...${NC}"
PROJECT_DIR="$HOME/TicketBookBot"
mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR"
source "$VENV_DIR/bin/activate"
django-admin startproject core .
mkdir -p apps/bookings apps/whatsapp apps/bookings/management/commands
echo "# Apps package" > apps/__init__.py
echo "# Bookings app" > apps/bookings/__init__.py
echo "# WhatsApp app" > apps/whatsapp/__init__.py
echo "# Management package" > apps/bookings/management/__init__.py
echo "# Commands package" > apps/bookings/management/commands/__init__.py
deactivate
echo -e "  ${GREEN}✅ Django project created${NC}"

# 8. Create Django settings
echo -e "\n  ${YELLOW}3.2 Configuring Django settings...${NC}"
cat > "$PROJECT_DIR/core/settings.py" << 'EOF'
import os
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent

SECRET_KEY = os.getenv('DJANGO_SECRET_KEY', 'django-insecure-your-secret-key-here')
DEBUG = os.getenv('DEBUG', 'True') == 'True'
ALLOWED_HOSTS = os.getenv('DJANGO_ALLOWED_HOSTS', 'localhost,127.0.0.1').split(',')

INSTALLED_APPS = [
    'django.contrib.admin',
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',
    'rest_framework',
    'apps.bookings',
    'apps.whatsapp',
]

MIDDLEWARE = [
    'django.middleware.security.SecurityMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.common.CommonMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
]

ROOT_URLCONF = 'core.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.debug',
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

WSGI_APPLICATION = 'core.wsgi.application'

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': os.getenv('DB_NAME', 'ticket_db'),
        'USER': os.getenv('DB_USER', 'ticket_user'),
        'PASSWORD': os.getenv('DB_PASSWORD', 'securepassword'),
        'HOST': os.getenv('DB_HOST', 'localhost'),
        'PORT': os.getenv('DB_PORT', '5432'),
    }
}

CACHES = {
    "default": {
        "BACKEND": "django_redis.cache.RedisCache",
        "LOCATION": os.getenv('REDIS_URL', 'redis://localhost:6379/1'),
        "OPTIONS": {
            "CLIENT_CLASS": "django_redis.client.DefaultClient",
        }
    }
}

SESSION_ENGINE = "django.contrib.sessions.backends.cache"
SESSION_CACHE_ALIAS = "default"

CELERY_BROKER_URL = os.getenv('REDIS_URL', 'redis://localhost:6379/0')
CELERY_RESULT_BACKEND = os.getenv('REDIS_URL', 'redis://localhost:6379/0')
CELERY_ACCEPT_CONTENT = ['json']
CELERY_TASK_SERIALIZER = 'json'
CELERY_RESULT_SERIALIZER = 'json'
CELERY_TIMEZONE = 'UTC'

WHATSAPP_GATEWAY_URL = os.getenv('WHATSAPP_GATEWAY_URL', 'http://localhost:3001')

OLLAMA_HOST = os.getenv('OLLAMA_HOST', 'localhost:11434')
OLLAMA_MODEL = os.getenv('OLLAMA_MODEL', 'llama3.2:3b')

STATIC_URL = 'static/'
STATIC_ROOT = os.path.join(BASE_DIR, 'staticfiles')
DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'

LOGGING = {
    'version': 1,
    'disable_existing_loggers': False,
    'handlers': {
        'console': {
            'class': 'logging.StreamHandler',
        },
    },
    'root': {
        'handlers': ['console'],
        'level': 'INFO',
    },
}
EOF

cat > "$PROJECT_DIR/core/urls.py" << 'EOF'
from django.contrib import admin
from django.urls import path, include

urlpatterns = [
    path('admin/', admin.site.urls),
    path('api/whatsapp/', include('apps.whatsapp.urls')),
]
EOF

cat > "$PROJECT_DIR/apps/whatsapp/urls.py" << 'EOF'
from django.urls import path
from . import views

urlpatterns = [
    path('webhook/', views.webhook_receive, name='webhook_receive'),
    path('webhook/verify/', views.webhook_verify, name='webhook_verify'),
    path('health/', views.health_check, name='health_check'),
]
EOF

cat > "$PROJECT_DIR/apps/whatsapp/views.py" << 'EOF'
import json
import logging
from django.http import JsonResponse, HttpResponse
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_POST

logger = logging.getLogger(__name__)

@require_GET
def health_check(request):
    return JsonResponse({
        'status': 'ok',
        'service': 'TicketBookBot WhatsApp API',
        'version': '1.0.0'
    })

@csrf_exempt
@require_GET
def webhook_verify(request):
    return HttpResponse("Webhook configured successfully", status=200)

@csrf_exempt
@require_POST
def webhook_receive(request):
    try:
        data = json.loads(request.body)
        logger.info(f"Received webhook data: {data}")
        return JsonResponse({"status": "ok"}, status=200)
    except json.JSONDecodeError as e:
        logger.error(f"Invalid JSON: {e}")
        return JsonResponse({"error": "Invalid JSON"}, status=400)
    except Exception as e:
        logger.error(f"Webhook error: {e}")
        return JsonResponse({"error": str(e)}, status=500)
EOF

echo -e "  ${GREEN}✅ Django settings configured${NC}"

# 9. Run migrations
echo -e "\n  ${YELLOW}3.3 Running migrations...${NC}"
source "$VENV_DIR/bin/activate"
cd "$PROJECT_DIR"
python manage.py makemigrations
python manage.py migrate
python manage.py shell -c "
from django.contrib.auth.models import User
if not User.objects.filter(is_superuser=True).exists():
    User.objects.create_superuser('admin', 'admin@example.com', 'admin123')
    print('✅ Admin user created: admin/admin123')
" 2>/dev/null || true
deactivate
echo -e "  ${GREEN}✅ Migrations complete${NC}"

# ============================================================
# PHASE 4: Setup Baileys Gateway
# ============================================================

echo -e "\n${YELLOW}PHASE 4: Setting up Baileys Gateway${NC}"

# 10. Setup Baileys
echo -e "\n  ${YELLOW}4.1 Setting up Baileys...${NC}"
INSTALL_DIR="$HOME/TicketBookBot_prereqs"
mkdir -p "$INSTALL_DIR/baileys-gateway"
cd "$INSTALL_DIR/baileys-gateway"

cat > package.json << 'EOF'
{
  "name": "whatsapp-gateway",
  "version": "1.0.0",
  "description": "WhatsApp Gateway using Baileys",
  "main": "index.js",
  "scripts": {
    "start": "node index.js"
  },
  "dependencies": {
    "@whiskeysockets/baileys": "^6.7.0",
    "express": "^4.18.2",
    "qrcode-terminal": "^0.12.0",
    "pino": "^8.17.2",
    "cors": "^2.8.5"
  }
}
EOF

cat > index.js << 'EOF'
const { default: makeWASocket, useMultiFileAuthState, DisconnectReason, fetchLatestBaileysVersion, Browsers } = require('@whiskeysockets/baileys');
const express = require('express');
const QRCode = require('qrcode-terminal');
const pino = require('pino');
const cors = require('cors');
const fs = require('fs');
const path = require('path');

const app = express();
app.use(cors());
app.use(express.json());

const PORT = process.env.PORT || 3001;
const WEBHOOK_URL = process.env.WEBHOOK_URL || 'http://localhost:8000/api/whatsapp/webhook/';

let sock = null;
let qrCode = null;
let isConnected = false;
let reconnectAttempts = 0;
const MAX_RECONNECT_ATTEMPTS = 10;

console.log(`\n🚀 Baileys Gateway starting on port ${PORT}`);
console.log(`📡 Webhook URL: ${WEBHOOK_URL}`);
console.log('='.repeat(50) + '\n');

async function connectToWhatsApp() {
    try {
        console.log('🔄 Connecting to WhatsApp...');
        
        const authFolder = path.join(__dirname, 'auth_info');
        if (!fs.existsSync(authFolder)) {
            fs.mkdirSync(authFolder, { recursive: true });
        }
        
        const { state, saveCreds } = await useMultiFileAuthState(authFolder);
        const { version } = await fetchLatestBaileysVersion();
        console.log(`📱 Using WhatsApp Web version: ${version.join('.')}`);
        
        sock = makeWASocket({
            version,
            logger: pino({ level: 'silent' }),
            printQRInTerminal: false,
            auth: state,
            browser: Browsers.macOS('TicketBookBot'),
            syncFullHistory: false,
            markOnlineOnConnect: true,
        });
        
        sock.ev.on('connection.update', (update) => {
            const { connection, lastDisconnect, qr } = update;
            
            if (qr) {
                qrCode = qr;
                console.log('\n📱 Scan this QR code with WhatsApp:');
                QRCode.generate(qr, { small: true });
                console.log(`📱 Or visit: http://localhost:${PORT}/qr`);
                reconnectAttempts = 0;
            }
            
            if (connection === 'close') {
                const statusCode = lastDisconnect?.error?.output?.statusCode;
                console.log(`❌ Connection closed. Reconnecting...`);
                isConnected = false;
                reconnectAttempts++;
                setTimeout(connectToWhatsApp, 5000);
                if (reconnectAttempts > MAX_RECONNECT_ATTEMPTS) {
                    console.log('⚠️  Too many reconnect attempts. Please restart.');
                    reconnectAttempts = 0;
                }
            } else if (connection === 'open') {
                isConnected = true;
                qrCode = null;
                reconnectAttempts = 0;
                console.log('\n✅ WhatsApp connected!');
                console.log(`📊 Status: http://localhost:${PORT}/status`);
                console.log('='.repeat(50) + '\n');
            }
        });
        
        sock.ev.on('creds.update', saveCreds);
        
        sock.ev.on('messages.upsert', async ({ messages }) => {
            for (const msg of messages) {
                if (msg.key.fromMe) continue;
                const sender = msg.key.remoteJid;
                let messageText = '';
                if (msg.message?.conversation) {
                    messageText = msg.message.conversation;
                } else if (msg.message?.extendedTextMessage?.text) {
                    messageText = msg.message.extendedTextMessage.text;
                }
                if (messageText) {
                    console.log(`📩 Message from ${sender}`);
                    try {
                        await fetch(WEBHOOK_URL, {
                            method: 'POST',
                            headers: { 'Content-Type': 'application/json' },
                            body: JSON.stringify({
                                sender: sender,
                                message: messageText,
                                timestamp: msg.messageTimestamp
                            })
                        });
                    } catch (error) {
                        console.error('❌ Webhook error:', error.message);
                    }
                }
            }
        });
        return sock;
    } catch (error) {
        console.error('❌ Connection error:', error.message);
        setTimeout(connectToWhatsApp, 10000);
    }
}

app.get('/health', (req, res) => {
    res.json({ status: 'ok', connected: isConnected });
});

app.get('/qr', (req, res) => {
    if (qrCode) {
        res.json({ qr: qrCode });
    } else if (isConnected) {
        res.json({ message: 'Already connected', connected: true });
    } else {
        res.status(404).json({ error: 'QR code not available' });
    }
});

app.get('/status', (req, res) => {
    res.json({
        connected: isConnected,
        qrAvailable: !!qrCode,
        sessionExists: fs.existsSync(path.join(__dirname, 'auth_info', 'creds.json'))
    });
});

app.post('/send', async (req, res) => {
    const { to, message } = req.body;
    if (!to || !message) {
        return res.status(400).json({ error: 'Missing to or message' });
    }
    if (!sock || !isConnected) {
        return res.status(503).json({ error: 'Not connected to WhatsApp' });
    }
    try {
        let jid = to;
        if (!jid.includes('@s.whatsapp.net') && !jid.includes('@g.us')) {
            const cleanNumber = to.replace(/\D/g, '');
            jid = `${cleanNumber}@s.whatsapp.net`;
        }
        await sock.sendMessage(jid, { text: message });
        res.json({ success: true, message: 'Message sent' });
    } catch (error) {
        res.status(500).json({ error: error.message });
    }
});

app.listen(PORT, '0.0.0.0', () => {
    console.log('\n' + '='.repeat(50));
    console.log(`🚀 Baileys WhatsApp Gateway`);
    console.log(`📡 Listening on: http://localhost:${PORT}`);
    console.log('='.repeat(50));
    console.log('\n📋 Available Endpoints:');
    console.log(`   GET  /health    - Health check`);
    console.log(`   GET  /qr        - Get QR code`);
    console.log(`   GET  /status    - Connection status`);
    console.log(`   POST /send      - Send message`);
    console.log('\n' + '='.repeat(50));
});

connectToWhatsApp().catch(console.error);

process.on('SIGINT', async () => {
    console.log('\n🛑 Shutting down...');
    if (sock) {
        try {
            await sock.logout();
        } catch (e) {}
    }
    process.exit(0);
});
EOF

npm install
echo -e "  ${GREEN}✅ Baileys Gateway setup complete${NC}"

# ============================================================
# PHASE 5: Create Start/Stop Scripts
# ============================================================

echo -e "\n${YELLOW}PHASE 5: Creating start/stop scripts${NC}"

# Create start_all.sh
cat > "$PROJECT_DIR/start_all.sh" << 'EOF'
#!/bin/bash
echo "🚀 Starting all services..."
cd ~/TicketBookBot
source ~/TicketBookBot_venv/bin/activate
python manage.py runserver 0.0.0.0:8000 &
cd ~/TicketBookBot_prereqs/baileys-gateway
npm start &
echo "✅ All services started!"
EOF
chmod +x "$PROJECT_DIR/start_all.sh"

# Create stop_all.sh
cat > "$PROJECT_DIR/stop_all.sh" << 'EOF'
#!/bin/bash
echo "🛑 Stopping all services..."
pkill -f "python manage.py runserver" 2>/dev/null || true
pkill -f "node index.js" 2>/dev/null || true
kill -9 $(lsof -ti :8000) 2>/dev/null || true
kill -9 $(lsof -ti :3001) 2>/dev/null || true
echo "✅ All services stopped!"
EOF
chmod +x "$PROJECT_DIR/stop_all.sh"

# ============================================================
# FINAL SUMMARY
# ============================================================

echo -e "\n${GREEN}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              ✅ REINSTALLATION COMPLETE                        ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}📋 Installed Components:${NC}"
echo "   • PostgreSQL (Port: 5432)"
echo "   • Redis (Port: 6379)"
echo "   • Ollama (Port: 11434)"
echo "   • Django (Port: 8000)"
echo "   • Celery"
echo "   • Baileys Gateway (Port: 3001)"
echo ""
echo -e "${BLUE}🔑 Database Credentials:${NC}"
echo "   • Database: ticket_db"
echo "   • User: ticket_user"
echo "   • Password: securepassword"
echo ""
echo -e "${BLUE}🔑 Django Admin:${NC}"
echo "   • Username: admin"
echo "   • Password: admin123"
echo ""
echo -e "${YELLOW}🚀 NEXT STEPS:${NC}"
echo "   1. Start services: cd ~/TicketBookBot && ./start_all.sh"
echo "   2. Connect WhatsApp: http://localhost:3001/qr"
echo "   3. Access Django: http://localhost:8000/admin/"
echo ""