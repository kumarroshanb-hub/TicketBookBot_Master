const { 
  default: makeWASocket, 
  useMultiFileAuthState, 
  DisconnectReason,
  fetchLatestBaileysVersion,
  Browsers
} = require('@whiskeysockets/baileys');
const express = require('express');
const QRCode = require('qrcode-terminal');
const pino = require('pino');
const cors = require('cors');
const fs = require('fs');
const path = require('path');

const app = express();
app.use(cors());
app.use(express.json());

const PORT = process.env.PORT || 3000;
const WEBHOOK_URL = process.env.WEBHOOK_URL || 'http://web:8000/api/whatsapp/webhook/';

let sock = null;
let qrCode = null;
let isConnected = false;
let connectionStatus = 'disconnected';

async function connectToWhatsApp() {
  try {
    console.log('\n🔄 Connecting to WhatsApp...');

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
      browser: Browsers.macOS('TicketBookingBot'),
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
        connectionStatus = 'qr_required';
      }

      if (connection === 'close') {
        const statusCode = lastDisconnect?.error?.output?.statusCode;
        const shouldReconnect = statusCode !== DisconnectReason.loggedOut;

        console.log(`❌ Connection closed. Reconnecting: ${shouldReconnect}`);

        if (shouldReconnect) {
          connectionStatus = 'reconnecting';
          setTimeout(connectToWhatsApp, 5000);
        } else {
          console.log('🔒 Logged out.');
          connectionStatus = 'logged_out';
          isConnected = false;
        }
      } else if (connection === 'open') {
        isConnected = true;
        connectionStatus = 'connected';
        qrCode = null;
        console.log('\n✅ WhatsApp connected!');
        console.log(`📊 Status: http://localhost:${PORT}/status`);
        console.log(`📤 Send messages: POST http://localhost:${PORT}/send`);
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
    connectionStatus = 'error';
    setTimeout(connectToWhatsApp, 10000);
  }
}

app.get('/health', (req, res) => {
  res.json({
    status: 'ok',
    connected: isConnected,
    connectionStatus: connectionStatus,
    service: 'Baileys WhatsApp Gateway'
  });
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
    connectionStatus: connectionStatus,
    qrAvailable: !!qrCode,
    sessionExists: fs.existsSync(path.join(__dirname, 'auth_info', 'creds.json'))
  });
});

app.post('/send', async (req, res) => {
  const { to, message } = req.body;

  if (!to || !message) {
    return res.status(400).json({ error: 'Missing required fields: to, message' });
  }

  if (!sock || !isConnected) {
    return res.status(503).json({ error: 'WhatsApp not connected', status: connectionStatus });
  }

  try {
    let jid = to;
    if (!jid.includes('@s.whatsapp.net') && !jid.includes('@g.us')) {
      const cleanNumber = to.replace(/\D/g, '');
      jid = `${cleanNumber}@s.whatsapp.net`;
    }

    await sock.sendMessage(jid, { text: message });
    console.log(`📤 Sent to ${to}: ${message.substring(0, 50)}${message.length > 50 ? '...' : ''}`);
    res.json({ success: true, message: 'Message sent' });
  } catch (error) {
    console.error('❌ Send error:', error.message);
    res.status(500).json({ error: error.message, success: false });
  }
});

app.post('/logout', async (req, res) => {
  try {
    if (sock) {
      await sock.logout();
    }
    isConnected = false;
    connectionStatus = 'logged_out';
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
  console.log(`   GET  /health    - Health check`);
  console.log(`   GET  /qr        - Get QR code (JSON)`);
  console.log(`   GET  /status    - Connection status`);
  console.log(`   POST /send      - Send message`);
  console.log(`   POST /logout    - Logout`);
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