"""
Pydantic request/response models for the REST API.
"""

from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from uuid import UUID
from enum import Enum


# ---- Enums ----

class FoodBatchStatus(str, Enum):
    AVAILABLE = "AVAILABLE"
    IN_TRANSIT = "IN_TRANSIT"
    COMPLETED = "COMPLETED"
    EXPIRED = "EXPIRED"


# ---- Request Models ----

class FoodLogRequest(BaseModel):
    """POST /api/food/log — Donor logs a new surplus food batch."""
    donor_id: UUID
    servings: int = Field(..., gt=0, description="Number of servings available")
    expiry_hours: float = Field(
        ..., gt=0, le=24,
        description="Hours from now until the food expires"
    )
    description: Optional[str] = Field(
        None, max_length=500,
        description="E.g. 'Biryani — 30 plates'"
    )


class NGOLocationRequest(BaseModel):
    """POST /api/ngo/location — NGO van sends its live GPS coordinates."""
    ngo_id: UUID
    lat: float = Field(..., ge=-90, le=90)
    lng: float = Field(..., ge=-180, le=180)


# ---- Response Models ----

class FoodBatchResponse(BaseModel):
    id: UUID
    donor_id: UUID
    ngo_id: Optional[UUID] = None
    servings: int
    status: FoodBatchStatus
    description: Optional[str] = None
    pickup_lat: Optional[float] = None
    pickup_lng: Optional[float] = None
    expiry_timestamp: datetime
    created_at: datetime


class NGOLocationResponse(BaseModel):
    ngo_id: UUID
    current_lat: float
    current_lng: float
    last_ping_at: Optional[datetime] = None  # NULL if NGO has never pinged


class DispatchAlert(BaseModel):
    cluster_lat: float
    cluster_lng: float
    total_servings: int
    batch_ids: List[UUID]
    radius_km: float


class ClusterCheckResponse(BaseModel):
    alerts_generated: int
    alerts: List[DispatchAlert]


class DashboardStats(BaseModel):
    active_batches: int
    total_available_servings: int
    completed_rescues: int
    total_servings_rescued: int
    in_transit: int
    active_ngos: int
    registered_donors: int


class HealthResponse(BaseModel):
    status: str
    database: str
    timestamp: datetime
