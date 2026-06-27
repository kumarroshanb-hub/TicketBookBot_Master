from django.db import models
import uuid

class Show(models.Model):
    movie_title = models.CharField(max_length=255)
    theater = models.CharField(max_length=255)
    date = models.DateField()
    time = models.TimeField()
    total_seats = models.IntegerField(default=50)
    available_seats = models.IntegerField(default=50)

    def __str__(self):
        return f"{self.movie_title} - {self.date} {self.time}"

    class Meta:
        ordering = ['date', 'time']

class Booking(models.Model):
    user_phone = models.CharField(max_length=20)
    show = models.ForeignKey(Show, on_delete=models.CASCADE)
    quantity = models.IntegerField()
    booking_reference = models.CharField(
        max_length=20,
        unique=True,
        default=lambda: f"TKT-{uuid.uuid4().hex[:8].upper()}"
    )
    is_confirmed = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return f"{self.booking_reference} - {self.user_phone}"

    class Meta:
        ordering = ['-created_at']