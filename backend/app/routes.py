"""
Open FoodLoop — API Route Definitions

All REST endpoints for the food rescue platform.
"""

from fastapi import APIRouter, HTTPException, status
from datetime import datetime, timedelta, timezone
from uuid import UUID
from typing import List

from .database import get_pool
from .clustering import run_clustering_pipeline
from .models import (
    FoodLogRequest,
    FoodBatchResponse,
    NGOLocationRequest,
    NGOLocationResponse,
    ClusterCheckResponse,
    DashboardStats,
    HealthResponse,
)

router = APIRouter(prefix="/api", tags=["FoodLoop API"])


# ============================================================
# HEALTH CHECK
# ============================================================

@router.get("/health", response_model=HealthResponse)
async def health_check():
    """Verify API and database connectivity."""
    pool = await get_pool()
    try:
        async with pool.acquire() as conn:
            await conn.fetchval("SELECT 1")
        db_status = "connected"
    except Exception:
        db_status = "disconnected"

    return HealthResponse(
        status="ok",
        database=db_status,
        timestamp=datetime.now(timezone.utc),
    )


# ============================================================
# FOOD BATCH ENDPOINTS
# ============================================================

@router.post(
    "/food/log",
    response_model=FoodBatchResponse,
    status_code=status.HTTP_201_CREATED,
)
async def log_food_batch(req: FoodLogRequest):
    """
    Donor logs a new surplus food batch.
    Computes expiry_timestamp from current time + expiry_hours.
    Pickup coordinates are auto-filled from donor's location via DB trigger.
    """
    pool = await get_pool()

    # Validate donor exists
    async with pool.acquire() as conn:
        donor = await conn.fetchrow(
            "SELECT id, lat, lng FROM donors WHERE id = $1", req.donor_id
        )
        if not donor:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Donor {req.donor_id} not found.",
            )

        expiry_ts = datetime.now(timezone.utc) + timedelta(hours=req.expiry_hours)

        row = await conn.fetchrow(
            """
            INSERT INTO food_batches (donor_id, servings, expiry_timestamp, description)
            VALUES ($1, $2, $3, $4)
            RETURNING id, donor_id, ngo_id, servings, status,
                      description, pickup_lat, pickup_lng,
                      expiry_timestamp, created_at
            """,
            req.donor_id,
            req.servings,
            expiry_ts,
            req.description,
        )

    # 2. THE FIX: Immediately trigger the ML engine to find the closest NGO
    # This detects clusters and creates dispatch alerts.
    await run_clustering_pipeline(pool)

    return FoodBatchResponse(**dict(row))


@router.get("/food/available", response_model=List[FoodBatchResponse])
async def list_available_batches():
    """Fetch all currently available (non-expired) food batches."""
    pool = await get_pool()
    async with pool.acquire() as conn:
        rows = await conn.fetch(
            """
            SELECT id, donor_id, ngo_id, servings, status,
                   description, pickup_lat, pickup_lng,
                   expiry_timestamp, created_at
              FROM food_batches
             WHERE status IN ('AVAILABLE', 'IN_TRANSIT')
               AND expiry_timestamp > NOW()
             ORDER BY expiry_timestamp ASC
            """
        )
    return [FoodBatchResponse(**dict(r)) for r in rows]


# ============================================================
# NGO LOCATION ENDPOINTS
# ============================================================

@router.post("/ngo/location", response_model=NGOLocationResponse)
async def update_ngo_location(req: NGOLocationRequest):
    """
    NGO van sends its live GPS coordinates.
    Updates the partner record and records the ping timestamp.
    """
    pool = await get_pool()
    async with pool.acquire() as conn:
        row = await conn.fetchrow(
            """
            UPDATE ngo_partners
               SET current_lat  = $2,
                   current_lng  = $3,
                   last_ping_at = NOW()
             WHERE id = $1
            RETURNING id AS ngo_id, current_lat, current_lng, last_ping_at
            """,
            req.ngo_id,
            req.lat,
            req.lng,
        )
        if not row:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"NGO partner {req.ngo_id} not found.",
            )

    return NGOLocationResponse(**dict(row))


# NOTE: /ngo/all MUST be defined before /ngo/{ngo_id}/location so FastAPI
# does not match the literal string "all" against the UUID path parameter.
@router.get("/ngo/all", response_model=List[NGOLocationResponse])
async def list_all_ngos():
    """Fetch locations of all active NGO partners."""
    pool = await get_pool()
    async with pool.acquire() as conn:
        rows = await conn.fetch(
            """
            SELECT id AS ngo_id, current_lat, current_lng, last_ping_at
              FROM ngo_partners
             WHERE is_active = TRUE
             ORDER BY last_ping_at DESC NULLS LAST
            """
        )
    return [NGOLocationResponse(**dict(r)) for r in rows]


@router.get("/ngo/{ngo_id}/location", response_model=NGOLocationResponse)
async def get_ngo_location(ngo_id: UUID):
    """Fetch the current location of a specific NGO partner."""
    pool = await get_pool()
    async with pool.acquire() as conn:
        row = await conn.fetchrow(
            """
            SELECT id AS ngo_id, current_lat, current_lng, last_ping_at
              FROM ngo_partners
             WHERE id = $1
            """,
            ngo_id,
        )
        if not row:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"NGO partner {ngo_id} not found.",
            )

    return NGOLocationResponse(**dict(row))


# ============================================================
# CLUSTERING / DISPATCH
# ============================================================

@router.post("/dispatch/check", response_model=ClusterCheckResponse)
async def check_clusters():
    """
    Run the KNN clustering engine.
    Detects clusters of >50 servings within 3km and creates dispatch alerts.
    """
    pool = await get_pool()
    alerts = await run_clustering_pipeline(pool)
    return ClusterCheckResponse(
        alerts_generated=len(alerts),
        alerts=alerts,
    )


# ============================================================
# DASHBOARD
# ============================================================

@router.get("/dashboard/stats", response_model=DashboardStats)
async def get_dashboard_stats():
    """Aggregate statistics for the donor/admin dashboard."""
    pool = await get_pool()
    async with pool.acquire() as conn:
        row = await conn.fetchrow("SELECT * FROM v_dashboard_stats")
        if not row:
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Dashboard stats view returned no data.",oegmgmggjdf
            )
    return DashboardStats(**dict(row))
