from django.core.management.base import BaseCommand
from django.utils import timezone
from apps.bookings.models import Show
import datetime

class Command(BaseCommand):
    help = 'Seed the database with sample shows'

    def handle(self, *args, **options):
        today = timezone.now().date()
        
        shows_data = [
            {
                "movie_title": "Oppenheimer",
                "theater": "IMAX 1",
                "date": str(today + datetime.timedelta(days=1)),
                "time": "14:00:00",
                "total_seats": 50
            },
            {
                "movie_title": "Oppenheimer",
                "theater": "IMAX 1",
                "date": str(today + datetime.timedelta(days=1)),
                "time": "19:00:00",
                "total_seats": 50
            },
            {
                "movie_title": "Barbie",
                "theater": "Screen 2",
                "date": str(today + datetime.timedelta(days=1)),
                "time": "15:30:00",
                "total_seats": 40
            },
            {
                "movie_title": "Barbie",
                "theater": "Screen 2",
                "date": str(today + datetime.timedelta(days=1)),
                "time": "20:00:00",
                "total_seats": 40
            },
            {
                "movie_title": "Dune: Part Two",
                "theater": "IMAX 1",
                "date": str(today + datetime.timedelta(days=2)),
                "time": "16:00:00",
                "total_seats": 50
            },
            {
                "movie_title": "Dune: Part Two",
                "theater": "IMAX 1",
                "date": str(today + datetime.timedelta(days=2)),
                "time": "20:30:00",
                "total_seats": 50
            },
        ]
        
        for show_data in shows_data:
            show, created = Show.objects.get_or_create(
                movie_title=show_data["movie_title"],
                theater=show_data["theater"],
                date=show_data["date"],
                time=show_data["time"],
                defaults={
                    "total_seats": show_data["total_seats"],
                    "available_seats": show_data["total_seats"]
                }
            )
            
            if created:
                self.stdout.write(f"✅ Created show: {show}")
            else:
                self.stdout.write(f"⏭️  Show already exists: {show}")
        
        self.stdout.write(self.style.SUCCESS("🎉 Seeded shows successfully!"))