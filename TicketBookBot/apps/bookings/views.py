from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_POST
from django.shortcuts import get_object_or_404
from django.utils import timezone
import json
from apps.bookings.models import Show, Booking

# ============================================================
# Health & Status Endpoints
# ============================================================

@require_GET
def api_health(request):
    """Health check endpoint"""
    return JsonResponse({
        'status': 'ok',
        'service': 'Booking API',
        'shows_count': Show.objects.count(),
        'bookings_count': Booking.objects.count(),
        'timestamp': timezone.now().isoformat()
    })

@require_GET
def list_shows(request):
    """List all available shows"""
    shows = Show.objects.filter(
        available_seats__gt=0,
        date__gte=timezone.now().date()
    ).order_by('date', 'time')
    
    data = [{
        'id': show.id,
        'movie_title': show.movie_title,
        'theater': show.theater,
        'date': show.date.isoformat(),
        'time': show.time.isoformat(),
        'available_seats': show.available_seats,
        'total_seats': show.total_seats
    } for show in shows]
    
    return JsonResponse({
        'count': len(data),
        'shows': data
    })

@require_GET
def get_show(request, show_id):
    """Get details of a specific show"""
    show = get_object_or_404(Show, id=show_id)
    
    return JsonResponse({
        'id': show.id,
        'movie_title': show.movie_title,
        'theater': show.theater,
        'date': show.date.isoformat(),
        'time': show.time.isoformat(),
        'available_seats': show.available_seats,
        'total_seats': show.total_seats,
        'bookings': Booking.objects.filter(show=show, is_confirmed=True).count()
    })

@require_GET
def list_bookings(request):
    """List all bookings (admin only - add authentication in production)"""
    bookings = Booking.objects.select_related('show').order_by('-created_at')
    
    data = [{
        'reference': b.booking_reference,
        'user_phone': b.user_phone,
        'movie_title': b.show.movie_title,
        'date': b.show.date.isoformat(),
        'time': b.show.time.isoformat(),
        'quantity': b.quantity,
        'is_confirmed': b.is_confirmed,
        'created_at': b.created_at.isoformat()
    } for b in bookings[:100]]
    
    return JsonResponse({
        'count': len(data),
        'bookings': data
    })

@require_GET
def get_booking(request, reference):
    """Get booking by reference"""
    booking = get_object_or_404(Booking, booking_reference=reference)
    
    return JsonResponse({
        'reference': booking.booking_reference,
        'user_phone': booking.user_phone,
        'show': {
            'movie_title': booking.show.movie_title,
            'theater': booking.show.theater,
            'date': booking.show.date.isoformat(),
            'time': booking.show.time.isoformat()
        },
        'quantity': booking.quantity,
        'is_confirmed': booking.is_confirmed,
        'created_at': booking.created_at.isoformat()
    })

# ============================================================
# Admin Endpoints (Add authentication in production)
# ============================================================

@csrf_exempt
@require_POST
def create_show(request):
    """Create a new show (admin only)"""
    try:
        data = json.loads(request.body)
        
        show = Show.objects.create(
            movie_title=data['movie_title'],
            theater=data['theater'],
            date=data['date'],
            time=data['time'],
            total_seats=data.get('total_seats', 50),
            available_seats=data.get('total_seats', 50)
        )
        
        return JsonResponse({
            'status': 'success',
            'message': 'Show created successfully',
            'show_id': show.id
        }, status=201)
        
    except KeyError as e:
        return JsonResponse({
            'error': f'Missing required field: {e}'
        }, status=400)
    except Exception as e:
        return JsonResponse({
            'error': str(e)
        }, status=500)

@csrf_exempt
@require_POST
def cancel_booking_api(request):
    """Cancel a booking via API"""
    try:
        data = json.loads(request.body)
        reference = data.get('booking_reference')
        
        if not reference:
            return JsonResponse({
                'error': 'Missing booking_reference'
            }, status=400)
        
        booking = get_object_or_404(Booking, booking_reference=reference)
        
        if not booking.is_confirmed:
            return JsonResponse({
                'error': 'Booking already cancelled'
            }, status=400)
        
        # Cancel the booking
        booking.is_confirmed = False
        booking.show.available_seats += booking.quantity
        booking.show.save()
        booking.save()
        
        return JsonResponse({
            'status': 'success',
            'message': f'Booking {reference} cancelled successfully'
        })
        
    except Exception as e:
        return JsonResponse({
            'error': str(e)
        }, status=500)