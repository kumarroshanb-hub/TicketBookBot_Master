from django.urls import path
from . import views

app_name = 'bookings'

urlpatterns = [
    # Health & Status
    path('health/', views.api_health, name='api_health'),
    path('shows/', views.list_shows, name='list_shows'),
    path('shows/<int:show_id>/', views.get_show, name='get_show'),
    path('bookings/', views.list_bookings, name='list_bookings'),
    path('bookings/<str:reference>/', views.get_booking, name='get_booking'),
    
    # Admin endpoints (add authentication in production)
    path('admin/shows/create/', views.create_show, name='create_show'),
    path('admin/bookings/cancel/', views.cancel_booking_api, name='cancel_booking_api'),
]