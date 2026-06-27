import json
import logging
from django.http import JsonResponse, HttpResponse
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_POST
from apps.bookings.services import process_whatsapp_message

logger = logging.getLogger(__name__)

@csrf_exempt
@require_GET
def webhook_verify(request):
    """Handle webhook verification"""
    return HttpResponse("Webhook configured successfully", status=200)

@csrf_exempt
@require_POST
def webhook_receive(request):
    """Receive incoming WhatsApp messages from Baileys gateway"""
    try:
        data = json.loads(request.body)
        logger.info(f"Received webhook data: {data}")
        
        # Baileys gateway sends data in this format
        if 'sender' in data and 'message' in data:
            process_whatsapp_message.delay({
                'sender': data['sender'],
                'message': data['message']
            })
        elif 'messages' in data:
            for msg in data['messages']:
                sender = msg.get('sender')
                message = msg.get('message')
                if sender and message:
                    process_whatsapp_message.delay({
                        'sender': sender,
                        'message': message
                    })
        
        return JsonResponse({"status": "ok"}, status=200)
        
    except json.JSONDecodeError as e:
        logger.error(f"Invalid JSON: {e}")
        return JsonResponse({"error": "Invalid JSON"}, status=400)
    except Exception as e:
        logger.error(f"Webhook error: {e}")
        return JsonResponse({"error": str(e)}, status=500)