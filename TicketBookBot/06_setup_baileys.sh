#!/bin/bash

# ============================================================
# Script 06: Setup Baileys Gateway (Port 3001)
# ============================================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}📱 Setting up Baileys Gateway (Port 3001)${NC}"
echo "========================================"

INSTALL_DIR="$HOME/TicketBookBot_prereqs"
BAILEYS_DIR="$INSTALL_DIR/baileys-gateway"
PROJECT_DIR="$HOME/TicketBookBot"

# ============================================================
# Step 1: Create directory and check Node.js
# ============================================================

mkdir -p "$BAILEYS_DIR"
cd "$BAILEYS_DIR"

# Check if Node.js is installed
if ! command -v node &> /dev/null; then
    echo -e "${RED}❌ Node.js not found. Please install Node.js first.${NC}"
    echo -e "${YELLOW}Visit: https://nodejs.org/${NC}"
    echo -e "${YELLOW}Or install with: brew install node${NC}"
    exit 1
fi
echo -e "${GREEN}✅ Node.js: $(node --version)${NC}"
echo -e "${GREEN}✅ npm: $(npm --version)${NC}"

# ============================================================
# Step 2: Create package.json
# ============================================================

echo -e "${YELLOW}Creating package.json...${NC}"
cat > package.json << 'EOF'
{
  "name": "whatsapp-gateway",
  "version": "1.0.0",
  "description": "WhatsApp Gateway using Baileys",
  "main": "index.js",
  "scripts": {
    "start": "node index.js",
    "dev": "nodemon index.js"
  },
  "dependencies": {
    "@whiskeysockets/baileys": "^6.7.0",
    "express": "^4.18.2",
    "qrcode-terminal": "^0.12.0",
    "pino": "^8.17.2",
    "cors": "^2.8.5"
  },
  "devDependencies": {
    "nodemon": "^3.0.1"
  }
}
EOF
echo -e "${GREEN}✅ package.json created${NC}"

# ============================================================
# Step 3: Create index.js (with port 3001)
# ============================================================

echo -e "${YELLOW}Creating index.js...${NC}"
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
                console.log(`❌ Connection closed (status: ${statusCode}). Reconnecting...`);
                isConnected = false;
                reconnectAttempts++;
                
                setTimeout(connectToWhatsApp, 5000);
                
                if (reconnectAttempts > MAX_RECONNECT_ATTEMPTS) {
                    console.log('⚠️  Too many reconnect attempts. Please restart and scan new QR.');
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
                } else if (msg.message?.imageMessage?.caption) {
                    messageText = `[Image] ${msg.message.imageMessage.caption}`;
                } else if (msg.message?.videoMessage?.caption) {
                    messageText = `[Video] ${msg.message.videoMessage.caption}`;
                }
                
                if (messageText) {
                    console.log(`📩 Message from ${sender}: ${messageText.substring(0, 50)}${messageText.length > 50 ? '...' : ''}`);
                    
                    try {
                        await fetch(WEBHOOK_URL, {
                            method: 'POST',
                            headers: { 'Content-Type': 'application/json' },
                            body: JSON.stringify({
                                sender: sender,
                                message: messageText,
                                timestamp: msg.messageTimestamp,
                                pushName: msg.pushName || '',
                                messageId: msg.key.id
                            })
                        });
                        console.log('✅ Webhook delivered');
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
    res.json({
        status: 'ok',
        connected: isConnected,
        reconnectAttempts: reconnectAttempts,
        port: PORT,
        service: 'Baileys WhatsApp Gateway'
    });
});

app.get('/qr', (req, res) => {
    if (qrCode) {
        res.json({ 
            qr: qrCode,
            status: 'qr_available',
            message: 'Scan this QR code with WhatsApp'
        });
    } else if (isConnected) {
        res.json({ 
            message: 'Already connected', 
            connected: true,
            status: 'connected'
        });
    } else {
        res.status(404).json({ 
            error: 'QR code not available',
            status: 'not_available'
        });
    }
});

app.get('/status', (req, res) => {
    res.json({
        connected: isConnected,
        qrAvailable: !!qrCode,
        sessionExists: fs.existsSync(path.join(__dirname, 'auth_info', 'creds.json')),
        reconnectAttempts: reconnectAttempts,
        port: PORT
    });
});

app.post('/send', async (req, res) => {
    const { to, message } = req.body;

    if (!to || !message) {
        return res.status(400).json({ 
            error: 'Missing required fields: to, message' 
        });
    }

    if (!sock || !isConnected) {
        return res.status(503).json({ 
            error: 'WhatsApp not connected',
            status: 'disconnected'
        });
    }

    try {
        let jid = to;
        if (!jid.includes('@s.whatsapp.net') && !jid.includes('@g.us')) {
            const cleanNumber = to.replace(/\D/g, '');
            jid = `${cleanNumber}@s.whatsapp.net`;
        }

        await sock.sendMessage(jid, { text: message });
        console.log(`📤 Sent to ${to}: ${message.substring(0, 50)}${message.length > 50 ? '...' : ''}`);
        res.json({ 
            success: true, 
            message: 'Message sent'
        });
    } catch (error) {
        console.error('❌ Send error:', error.message);
        res.status(500).json({ 
            error: error.message,
            success: false
        });
    }
});

app.post('/logout', async (req, res) => {
    try {
        if (sock) {
            await sock.logout();
        }
        isConnected = false;
        res.json({ success: true, message: 'Logged out' });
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
    console.log(`   GET  /health      - Health check`);
    console.log(`   GET  /qr          - Get QR code`);
    console.log(`   GET  /status      - Connection status`);
    console.log(`   POST /send        - Send message`);
    console.log(`   POST /logout      - Logout`);
    console.log('\n' + '='.repeat(50));
});

connectToWhatsApp().catch(console.error);

process.on('SIGINT', async () => {
    console.log('\n🛑 Shutting down gracefully...');
    if (sock) {
        try {
            await sock.logout();
        } catch (e) {}
    }
    process.exit(0);
});
EOF

echo -e "${GREEN}✅ index.js created (port 3001)${NC}"

# ============================================================
# Step 4: Install dependencies
# ============================================================

echo -e "${YELLOW}Installing Node.js dependencies...${NC}"
if [ -d "node_modules" ]; then
    echo -e "${YELLOW}Removing old node_modules...${NC}"
    rm -rf node_modules
fi

npm install

echo -e "${GREEN}✅ Dependencies installed${NC}"

# ============================================================
# Step 5: Create start script
# ============================================================

echo -e "${YELLOW}Creating start-baileys.sh...${NC}"
cat > "$INSTALL_DIR/start-baileys.sh" << EOF
#!/bin/bash
cd "$BAILEYS_DIR"
npm start
EOF

chmod +x "$INSTALL_DIR/start-baileys.sh"
echo -e "${GREEN}✅ start-baileys.sh created${NC}"

# ============================================================
# Step 6: Update Django settings
# ============================================================

echo -e "${YELLOW}Updating Django settings to use port 3001...${NC}"

# Update settings.py
if [ -f "$PROJECT_DIR/core/settings.py" ]; then
    if grep -q "WHATSAPP_GATEWAY_URL" "$PROJECT_DIR/core/settings.py"; then
        sed -i '' 's/WHATSAPP_GATEWAY_URL = os.getenv.*/WHATSAPP_GATEWAY_URL = os.getenv('\''WHATSAPP_GATEWAY_URL'\'', '\''http:\/\/localhost:3001'\'')/g' "$PROJECT_DIR/core/settings.py"
    else
        echo -e "\n# WhatsApp Gateway (Baileys)" >> "$PROJECT_DIR/core/settings.py"
        echo "WHATSAPP_GATEWAY_URL = os.getenv('WHATSAPP_GATEWAY_URL', 'http://localhost:3001')" >> "$PROJECT_DIR/core/settings.py"
    fi
    echo -e "${GREEN}✅ Updated settings.py${NC}"
fi

# Update .env file
if [ -f "$PROJECT_DIR/.env" ]; then
    if grep -q "WHATSAPP_GATEWAY_URL" "$PROJECT_DIR/.env"; then
        sed -i '' 's/WHATSAPP_GATEWAY_URL=.*/WHATSAPP_GATEWAY_URL=http:\/\/localhost:3001/g' "$PROJECT_DIR/.env"
    else
        echo -e "\n# WhatsApp Gateway (Baileys)" >> "$PROJECT_DIR/.env"
        echo "WHATSAPP_GATEWAY_URL=http://localhost:3001" >> "$PROJECT_DIR/.env"
    fi
    echo -e "${GREEN}✅ Updated .env${NC}"
fi

# ============================================================
# Step 7: Update start_all.sh to NOT clear session
# ============================================================

echo -e "${YELLOW}Updating start_all.sh to preserve session...${NC}"

if [ -f "$PROJECT_DIR/start_all.sh" ]; then
    # Check if start_all.sh has the clear session logic
    if grep -q "Clearing Baileys session" "$PROJECT_DIR/start_all.sh"; then
        echo -e "${YELLOW}Removing session clear from start_all.sh...${NC}"
        # Create backup
        cp "$PROJECT_DIR/start_all.sh" "$PROJECT_DIR/start_all.sh.bak"
        # Remove the session clearing section
        sed -i '' '/Clearing Baileys session/d' "$PROJECT_DIR/start_all.sh"
        sed -i '' '/auth_info/d' "$PROJECT_DIR/start_all.sh"
        sed -i '' '/Session cleared/d' "$PROJECT_DIR/start_all.sh"
        echo -e "${GREEN}✅ Updated start_all.sh (session will be preserved)${NC}"
    else
        echo -e "${GREEN}✅ start_all.sh already preserves session${NC}"
    fi
fi

# ============================================================
# Step 8: Create status script
# ============================================================

echo -e "${YELLOW}Creating baileys-status.sh...${NC}"
cat > "$INSTALL_DIR/baileys-status.sh" << 'EOF'
#!/bin/bash
echo "📊 Baileys Status"
echo "================"
curl -s http://localhost:3001/status | python3 -m json.tool 2>/dev/null || echo "Could not get status"
echo ""
echo "📱 QR Code: http://localhost:3001/qr"
EOF

chmod +x "$INSTALL_DIR/baileys-status.sh"
echo -e "${GREEN}✅ baileys-status.sh created${NC}"

# ============================================================
# Step 9: Final summary
# ============================================================

echo -e "\n${GREEN}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              ✅ BAILEYS GATEWAY SETUP COMPLETE                ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}📋 Setup Summary:${NC}"
echo "   • Location: $BAILEYS_DIR"
echo "   • Port: ${GREEN}3001${NC}"
echo "   • Node.js: $(node --version)"
echo "   • npm: $(npm --version)"
echo ""
echo -e "${BLUE}🔗 URLs:${NC}"
echo "   • QR Code:    ${GREEN}http://localhost:3001/qr${NC}"
echo "   • Status:     ${GREEN}http://localhost:3001/status${NC}"
echo "   • Health:     ${GREEN}http://localhost:3001/health${NC}"
echo ""
echo -e "${BLUE}📝 Django Settings:${NC}"
echo "   • Settings: $PROJECT_DIR/core/settings.py"
echo "   • .env:     $PROJECT_DIR/.env"
echo "   • Gateway URL: http://localhost:3001"
echo ""
echo -e "${YELLOW}🚀 NEXT STEPS:${NC}"
echo "   1. Start Baileys: ${GREEN}~/TicketBookBot_prereqs/start-baileys.sh${NC}"
echo "   2. Or with npm: ${GREEN}cd $BAILEYS_DIR && npm start${NC}"
echo "   3. Open QR: ${GREEN}http://localhost:3001/qr${NC}"
echo "   4. Scan with WhatsApp"
echo ""
echo -e "${YELLOW}📊 Check Status:${NC}"
echo "   ${GREEN}~/TicketBookBot_prereqs/baileys-status.sh${NC}"
echo ""