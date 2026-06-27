from django.contrib import admin
from .models import Show, Booking

@admin.register(Show)
class ShowAdmin(admin.ModelAdmin):
    list_display = ['movie_title', 'theater', 'date', 'time', 'available_seats']
    list_filter = ['date', 'theater']
    search_fields = ['movie_title', 'theater']
    ordering = ['date', 'time']

@admin.register(Booking)
class BookingAdmin(admin.ModelAdmin):
    list_display = ['booking_reference', 'user_phone', 'show', 'quantity', 'is_confirmed']
    list_filter = ['is_confirmed', 'created_at']
    search_fields = ['booking_reference', 'user_phone']
    ordering = ['-created_at']
    actions = ['confirm_bookings']

    def confirm_bookings(self, request, queryset):
        queryset.update(is_confirmed=True)
    confirm_bookings.short_description = "Confirm selected bookings"