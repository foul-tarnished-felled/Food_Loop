"""
Open FoodLoop — FastAPI Application Entry Point
"""

from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .config import settings
from .database import init_db, close_db
from .routes import router


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Manage startup/shutdown: DB pool init and teardown."""
    await init_db()
    yield
    await close_db()


app = FastAPI(
    title="Open FoodLoop API",
    description="Decentralized food rescue platform — routes surplus food to NGOs.",
    version="1.0.0-mvp",
    lifespan=lifespan,
)

# CORS — allow Angular dev server and Flutter web
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Mount all routes
app.include_router(router)
