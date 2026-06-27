from django.contrib import admin
from django.urls import path, include

urlpatterns = [
    path('admin/', admin.site.urls),
    path('api/whatsapp/', include('apps.whatsapp.urls')),
    path('api/bookings/', include('apps.bookings.urls')),  # Add this line
]