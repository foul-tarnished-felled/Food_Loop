"""
Open FoodLoop — Uvicorn runner
Start with: python -m app.run
"""

import uvicorn
from .config import settings

if __name__ == "__main__":
    uvicorn.run(
        "app.main:app",
        host=settings.api_host,
        port=settings.api_port,
        reload=True,
        log_level="info",
    )
