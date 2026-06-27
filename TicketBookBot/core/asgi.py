import os
import importlib

# Import dynamically to avoid static-analysis import resolution issues in some tools
get_asgi_application = getattr(importlib.import_module('django.core.asgi'), 'get_asgi_application')

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'core.settings')
application = get_asgi_application()