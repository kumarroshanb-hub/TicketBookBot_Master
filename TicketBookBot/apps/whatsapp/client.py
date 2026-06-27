import requests
import logging
from django.conf import settings

logger = logging.getLogger(__name__)

class WhatsAppClient:
    """Baileys Gateway Client"""
    
    GATEWAY_URL = getattr(settings, 'WHATSAPP_GATEWAY_URL', 'http://whatsapp-gateway:3000')
    
    @classmethod
    def send_message(cls, to: str, text: str):
        """Send a message via Baileys gateway"""
        url = f"{cls.GATEWAY_URL}/send"
        
        # Clean phone number
        clean_to = ''.join(filter(str.isdigit, to))
        
        data = {
            "to": clean_to,
            "message": text
        }
        
        try:
            response = requests.post(url, json=data, timeout=30)
            if response.status_code == 200:
                logger.info(f"✅ Message sent to {to}")
                return response.json()
            else:
                logger.error(f"❌ Failed: {response.status_code} - {response.text}")
                return None
        except requests.exceptions.Timeout:
            logger.error(f"⏰ Timeout sending to {to}")
            return None
        except Exception as e:
            logger.error(f"❌ Error: {str(e)}")
            return None

    @classmethod
    def get_status(cls):
        """Get gateway status"""
        try:
            response = requests.get(f"{cls.GATEWAY_URL}/status", timeout=5)
            return response.json() if response.status_code == 200 else None
        except Exception as e:
            logger.error(f"❌ Status check error: {str(e)}")
            return None

    @classmethod
    def get_qr(cls):
        """Get QR code"""
        try:
            response = requests.get(f"{cls.GATEWAY_URL}/qr", timeout=5)
            return response.json() if response.status_code == 200 else None
        except Exception as e:
            logger.error(f"❌ QR error: {str(e)}")
            return None