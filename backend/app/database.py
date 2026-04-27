"""
Async PostgreSQL connection pool using asyncpg.
Interfaces with Google Cloud SQL (PostgreSQL).
"""

import asyncpg
from typing import Optional
from .config import settings

_pool: Optional[asyncpg.Pool] = None


async def get_pool() -> asyncpg.Pool:
    """Return the existing connection pool or raise if not initialized."""
    global _pool
    if _pool is None:
        raise RuntimeError("Database pool not initialized. Call init_db() first.")
    return _pool


async def init_db() -> None:
    """Create the asyncpg connection pool at startup."""
    global _pool
    _pool = await asyncpg.create_pool(
        host=settings.database_host,
        port=settings.database_port,
        database=settings.database_name,
        user=settings.database_user,
        password=settings.database_password,
        min_size=2,
        max_size=10,
        command_timeout=30,
    )


async def close_db() -> None:
    """Close the connection pool at shutdown."""
    global _pool
    if _pool:
        await _pool.close()
        _pool = None
