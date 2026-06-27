#!/bin/bash

# ============================================================
# Script 05: Setup Django Project and Install Packages
# ============================================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}📝 Setting up Django Project${NC}"
echo "========================================"

PROJECT_DIR="$HOME/TicketBookBot"
VENV_DIR="$HOME/TicketBookBot_venv"

# Create project directory
mkdir -p "$PROJECT_DIR"
mkdir -p "$PROJECT_DIR/logs"
mkdir -p "$PROJECT_DIR/apps/bookings/management/commands"
mkdir -p "$PROJECT_DIR/apps/whatsapp"

# Activate virtual environment
echo -e "${YELLOW}Activating virtual environment...${NC}"
source "$VENV_DIR/bin/activate"

# Install Python packages
echo -e "${YELLOW}Installing Django and packages...${NC}"
pip install --upgrade pip
pip install wheel setuptools

pip install Django==4.2.16
pip install psycopg2-binary==2.9.9
pip install djangorestframework==3.15.1
pip install python-dotenv==1.0.0
pip install gunicorn==22.0.0
pip install requests==2.32.3
pip install celery==5.3.6
pip install redis==5.0.1
pip install django-redis==5.4.0
pip install pydantic==2.6.4
pip install pydantic-core==2.16.3
pip install langchain-core==0.2.43
pip install langchain-text-splitters==0.2.4
pip install langchain==0.2.16
pip install langchain-community==0.2.16

# Verify Django
if python -c "import django; print(django.get_version())" 2>/dev/null; then
    DJANGO_VERSION=$(python -c "import django; print(django.get_version())")
    echo -e "${GREEN}✅ Django $DJANGO_VERSION installed${NC}"
else
    echo -e "${RED}❌ Django installation failed${NC}"
    deactivate
    exit 1
fi

# Create Django project
cd "$PROJECT_DIR"
echo -e "${YELLOW}Creating Django project...${NC}"

# Remove old files
rm -f manage.py 2>/dev/null || true
rm -rf core 2>/dev/null || true

# Create project
django-admin startproject core .

# Create apps
echo -e "${YELLOW}Creating apps...${NC}"
mkdir -p apps/bookings apps/whatsapp apps/bookings/management/commands

# Create __init__.py files
echo "# Apps package" > apps/__init__.py
echo "# Bookings app" > apps/bookings/__init__.py
echo "# WhatsApp app" > apps/whatsapp/__init__.py
echo "# Management package" > apps/bookings/management/__init__.py
echo "# Commands package" > apps/bookings/management/commands/__init__.py

# Create settings.py
cat > core/settings.py << 'EOF'
import os
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent

SECRET_KEY = os.getenv('DJANGO_SECRET_KEY', 'django-insecure-your-secret-key-here')
DEBUG = os.getenv('DEBUG', 'True') == 'True'
ALLOWED_HOSTS = os.getenv('DJANGO_ALLOWED_HOSTS', 'localhost,127.0.0.1').split(',')

INSTALLED_APPS = [
    'django.contrib.admin',
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',
    'rest_framework',
    'apps.bookings',
    'apps.whatsapp',
]

MIDDLEWARE = [
    'django.middleware.security.SecurityMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.common.CommonMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
]

ROOT_URLCONF = 'core.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.debug',
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

WSGI_APPLICATION = 'core.wsgi.application'

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': os.getenv('DB_NAME', 'ticket_db'),
        'USER': os.getenv('DB_USER', 'ticket_user'),
        'PASSWORD': os.getenv('DB_PASSWORD', 'securepassword'),
        'HOST': os.getenv('DB_HOST', 'localhost'),
        'PORT': os.getenv('DB_PORT', '5432'),
    }
}

CACHES = {
    "default": {
        "BACKEND": "django_redis.cache.RedisCache",
        "LOCATION": os.getenv('REDIS_URL', 'redis://localhost:6379/1'),
        "OPTIONS": {
            "CLIENT_CLASS": "django_redis.client.DefaultClient",
        }
    }
}

SESSION_ENGINE = "django.contrib.sessions.backends.cache"
SESSION_CACHE_ALIAS = "default"

CELERY_BROKER_URL = os.getenv('REDIS_URL', 'redis://localhost:6379/0')
CELERY_RESULT_BACKEND = os.getenv('REDIS_URL', 'redis://localhost:6379/0')
CELERY_ACCEPT_CONTENT = ['json']
CELERY_TASK_SERIALIZER = 'json'
CELERY_RESULT_SERIALIZER = 'json'
CELERY_TIMEZONE = 'UTC'

WHATSAPP_GATEWAY_URL = os.getenv('WHATSAPP_GATEWAY_URL', 'http://localhost:3000')

OLLAMA_HOST = os.getenv('OLLAMA_HOST', 'localhost:11434')
OLLAMA_MODEL = os.getenv('OLLAMA_MODEL', 'llama3.2:3b')

STATIC_URL = 'static/'
STATIC_ROOT = os.path.join(BASE_DIR, 'staticfiles')
DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'

LOGGING = {
    'version': 1,
    'disable_existing_loggers': False,
    'handlers': {
        'console': {
            'class': 'logging.StreamHandler',
        },
    },
    'root': {
        'handlers': ['console'],
        'level': 'INFO',
    },
}
EOF

# Create urls.py
cat > core/urls.py << 'EOF'
from django.contrib import admin
from django.urls import path, include

urlpatterns = [
    path('admin/', admin.site.urls),
    path('api/whatsapp/', include('apps.whatsapp.urls')),
]
EOF

# Create WhatsApp app files
cat > apps/whatsapp/urls.py << 'EOF'
from django.urls import path
from . import views

urlpatterns = [
    path('webhook/', views.webhook_receive, name='webhook_receive'),
    path('webhook/verify/', views.webhook_verify, name='webhook_verify'),
    path('health/', views.health_check, name='health_check'),
]
EOF

cat > apps/whatsapp/views.py << 'EOF'
import json
import logging
from django.http import JsonResponse, HttpResponse
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_POST

logger = logging.getLogger(__name__)

@require_GET
def health_check(request):
    return JsonResponse({
        'status': 'ok',
        'service': 'TicketBookBot WhatsApp API',
        'version': '1.0.0'
    })

@csrf_exempt
@require_GET
def webhook_verify(request):
    return HttpResponse("Webhook configured successfully", status=200)

@csrf_exempt
@require_POST
def webhook_receive(request):
    try:
        data = json.loads(request.body)
        logger.info(f"Received webhook data: {data}")
        return JsonResponse({"status": "ok"}, status=200)
    except json.JSONDecodeError as e:
        logger.error(f"Invalid JSON: {e}")
        return JsonResponse({"error": "Invalid JSON"}, status=400)
    except Exception as e:
        logger.error(f"Webhook error: {e}")
        return JsonResponse({"error": str(e)}, status=500)
EOF

# Create .env file
cat > .env << 'EOF'
# Django
DJANGO_SECRET_KEY=django-insecure-your-secret-key-here
DEBUG=True
DJANGO_ALLOWED_HOSTS=localhost,127.0.0.1

# Database
DB_NAME=ticket_db
DB_USER=ticket_user
DB_PASSWORD=securepassword
DB_HOST=localhost
DB_PORT=5432

# Redis
REDIS_URL=redis://localhost:6379/0

# WhatsApp Gateway
WHATSAPP_GATEWAY_URL=http://localhost:3000

# Ollama
OLLAMA_HOST=localhost:11434
OLLAMA_MODEL=llama3.2:3b
EOF

# Create wsgi.py and asgi.py if they don't exist
if [ ! -f core/wsgi.py ]; then
    cat > core/wsgi.py << 'EOF'
import os
from django.core.wsgi import get_wsgi_application

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'core.settings')
application = get_wsgi_application()
EOF
fi

if [ ! -f core/asgi.py ]; then
    cat > core/asgi.py << 'EOF'
import os
from django.core.asgi import get_asgi_application

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'core.settings')
application = get_asgi_application()
EOF
fi

if [ ! -f core/__init__.py ]; then
    touch core/__init__.py
fi

deactivate

echo -e "\n${GREEN}✅ Django project setup complete!${NC}"
echo -e "${BLUE}📁 Project directory: $PROJECT_DIR${NC}"
echo -e "${YELLOW}Next: Run 06_setup_baileys.sh${NC}"