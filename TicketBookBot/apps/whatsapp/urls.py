from django.urls import path
from . import views

urlpatterns = [
    path('webhook/', views.webhook_receive, name='webhook_receive'),
    path('webhook/verify/', views.webhook_verify, name='webhook_verify'),
]