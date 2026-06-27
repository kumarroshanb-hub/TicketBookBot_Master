import uuid
import logging
from datetime import datetime
from celery import shared_task
from django.core.cache import cache
from django.db import transaction
from django.conf import settings
from apps.bookings.models import Show, Booking
from apps.bookings.agent import process_message
from apps.whatsapp.client import WhatsAppClient

logger = logging.getLogger(__name__)

@shared_task
def process_whatsapp_message(message_data):
    """Process incoming WhatsApp message with AI agent"""
    try:
        sender = message_data.get('sender', '')
        text = message_data.get('message', '')

        if not text or not sender:
            logger.warning("Missing sender or message in webhook data")
            return

        logger.info(f"Processing message from {sender}: {text}")

        state_key = f"booking_state_{sender}"
        state = cache.get(state_key, {})

        intent = process_message(text)

        if intent.intent == "greeting":
            response = (
                "🎬 Welcome to TicketBot! I can help you book movie tickets.\n\n"
                "Try these commands:\n"
                "• 'Book 2 tickets for Oppenheimer tomorrow at 7pm'\n"
                "• 'Cancel TKT-ABCD1234'\n"
                "• 'Check my booking TKT-ABCD1234'\n"
                "• 'Help' for more options"
            )

        elif intent.intent == "book":
            response = handle_booking_flow(sender, intent, state)

        elif intent.intent == "cancel":
            response = handle_cancellation(intent.booking_reference)

        elif intent.intent == "check":
            response = handle_check_booking(intent.booking_reference)

        else:
            response = (
                "🤔 I didn't understand. Please try:\n"
                "- 'Book 2 tickets for Avatar'\n"
                "- 'Cancel TKT-ABC123'\n"
                "- 'Check TKT-ABC123'\n"
                "- 'Help' for examples"
            )

        WhatsAppClient.send_message(sender, response)

    except Exception as e:
        logger.error(f"Error processing message: {str(e)}")

def handle_booking_flow(sender, intent, state):
    if not intent.movie_title:
        cache.set(f"booking_state_{sender}", {"step": "ask_movie"}, timeout=3600)
        return "🎬 Which movie would you like to watch?"

    if not intent.date:
        cache.set(f"booking_state_{sender}", {
            "step": "ask_date",
            "movie": intent.movie_title
        }, timeout=3600)
        return f"📅 What date would you like to see {intent.movie_title}? (e.g., 2026-06-27)"

    if not intent.time:
        cache.set(f"booking_state_{sender}", {
            "step": "ask_time",
            "movie": intent.movie_title,
            "date": intent.date
        }, timeout=3600)
        return f"🕐 What time? (e.g., 19:00 or 7 PM)"

    return book_tickets(sender, intent)

def book_tickets(sender, intent):
    quantity = intent.quantity or 1
    
    with transaction.atomic():
        shows = Show.objects.select_for_update().filter(
            movie_title__icontains=intent.movie_title,
            date=intent.date,
            time__startswith=intent.time,
            available_seats__gte=quantity
        )

        if shows.exists():
            show = shows.first()
            ref = f"TKT-{uuid.uuid4().hex[:8].upper()}"
            
            booking = Booking.objects.create(
                user_phone=sender,
                show=show,
                quantity=quantity,
                booking_reference=ref,
                is_confirmed=True
            )
            
            show.available_seats -= quantity
            show.save()
            
            cache.delete(f"booking_state_{sender}")
            
            return (
                f"✅ Booking confirmed!\n\n"
                f"🎬 Movie: {show.movie_title}\n"
                f"📅 Date: {show.date}\n"
                f"🕐 Time: {show.time}\n"
                f"💺 Seats: {quantity}\n"
                f"🔑 Reference: {ref}\n\n"
                f"Show this reference to cancel or check your booking."
            )
        else:
            return (
                f"❌ Sorry, no seats available for {intent.movie_title} "
                f"on {intent.date} at {intent.time}.\n\n"
                "Please try a different date or time."
            )

def handle_cancellation(reference):
    if not reference:
        return "🔑 Please provide your booking reference (e.g., TKT-ABCD1234)"

    with transaction.atomic():
        booking = Booking.objects.select_for_update().filter(
            booking_reference=reference,
            is_confirmed=True
        ).first()
        
        if booking:
            booking.is_confirmed = False
            booking.show.available_seats += booking.quantity
            booking.show.save()
            booking.save()
            
            return f"✅ Booking {reference} cancelled successfully."

    return f"❌ No confirmed booking found with reference {reference}."

def handle_check_booking(reference):
    if not reference:
        return "🔑 Please provide your booking reference (e.g., TKT-ABCD1234)"

    booking = Booking.objects.filter(booking_reference=reference).first()
    
    if booking:
        if booking.is_confirmed:
            return (
                f"✅ Booking {reference} is CONFIRMED\n\n"
                f"🎬 Movie: {booking.show.movie_title}\n"
                f"📅 Date: {booking.show.date}\n"
                f"🕐 Time: {booking.show.time}\n"
                f"💺 Seats: {booking.quantity}\n"
                f"📍 Theater: {booking.show.theater}\n\n"
                f"To cancel, reply: 'Cancel {reference}'"
            )
        else:
            return f"❌ Booking {reference} has been cancelled."
    
    return f"❌ No booking found with reference {reference}."