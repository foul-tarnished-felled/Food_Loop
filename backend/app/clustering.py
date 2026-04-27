"""
Open FoodLoop — KNN-based Geographical Clustering Engine

Uses scikit-learn's BallTree (haversine) to find clusters of
AVAILABLE food batches where total servings exceed the threshold
within the configured radius. When a qualifying cluster is found,
a dispatch alert is persisted to the database.
"""

import numpy as np
from sklearn.neighbors import BallTree
from typing import List, Tuple
from uuid import UUID
import asyncpg

from .config import settings
from .models import DispatchAlert


# Earth radius in kilometers (for haversine)
EARTH_RADIUS_KM = 6371.0


async def fetch_available_batches(pool: asyncpg.Pool) -> List[dict]:
    """Fetch all AVAILABLE food batches with valid coordinates."""
    rows = await pool.fetch(
        """
        SELECT id, servings, pickup_lat, pickup_lng
          FROM food_batches
         WHERE status = 'AVAILABLE'
           AND expiry_timestamp > NOW()
           AND pickup_lat IS NOT NULL
           AND pickup_lng IS NOT NULL
        """
    )
    return [dict(r) for r in rows]


def find_clusters(
    batches: List[dict],
    radius_km: float = None,
    min_servings: int = None,
) -> List[DispatchAlert]:
    """
    Use BallTree with haversine metric to find geographical clusters.

    Algorithm:
    1. Convert all batch lat/lng to radians.
    2. Build a BallTree for O(n log n) neighbor queries.
    3. For each batch, query all neighbors within `radius_km`.
    4. If a group of neighbors has total servings >= min_servings,
       record it as a dispatch alert.
    5. Deduplicate overlapping clusters by keeping the largest.
    """
    if radius_km is None:
        radius_km = settings.cluster_radius_km
    if min_servings is None:
        min_servings = settings.cluster_min_servings

    if len(batches) < 2:
        return []

    # Prepare data: convert degrees to radians for haversine
    coords_rad = np.array([
        [np.radians(b["pickup_lat"]), np.radians(b["pickup_lng"])]
        for b in batches
    ])

    # BallTree with haversine gives great-circle distances
    tree = BallTree(coords_rad, metric="haversine")

    # Query radius in radians
    radius_rad = radius_km / EARTH_RADIUS_KM

    # Find all neighbors within radius for every point
    indices_list = tree.query_radius(coords_rad, r=radius_rad)

    # Track which batches have already been assigned to a cluster
    clustered: set = set()
    alerts: List[DispatchAlert] = []

    # Sort candidate clusters by total servings (descending) — greedy
    candidates: List[Tuple[int, List[int]]] = []
    for i, neighbors in enumerate(indices_list):
        neighbor_indices = list(neighbors)
        total = sum(batches[j]["servings"] for j in neighbor_indices)
        if total >= min_servings:
            candidates.append((total, neighbor_indices))

    # Greedy: largest clusters first, skip already-claimed batches
    candidates.sort(key=lambda x: x[0], reverse=True)

    for total_servings, neighbor_indices in candidates:
        # Remove already-clustered batches
        unclaimed = [j for j in neighbor_indices if j not in clustered]
        unclaimed_total = sum(batches[j]["servings"] for j in unclaimed)

        if unclaimed_total < min_servings:
            continue

        # Mark as clustered
        for j in unclaimed:
            clustered.add(j)

        # Compute cluster centroid
        lats = [batches[j]["pickup_lat"] for j in unclaimed]
        lngs = [batches[j]["pickup_lng"] for j in unclaimed]
        centroid_lat = sum(lats) / len(lats)
        centroid_lng = sum(lngs) / len(lngs)

        batch_ids = [batches[j]["id"] for j in unclaimed]

        alerts.append(DispatchAlert(
            cluster_lat=round(centroid_lat, 6),
            cluster_lng=round(centroid_lng, 6),
            total_servings=unclaimed_total,
            batch_ids=batch_ids,
            radius_km=radius_km,
        ))

    return alerts


async def persist_alerts(
    pool: asyncpg.Pool,
    alerts: List[DispatchAlert],
) -> int:
    """Write dispatch alerts to the database. Returns count of inserted rows."""
    if not alerts:
        return 0

    async with pool.acquire() as conn:
        stmt = await conn.prepare(
            """
            INSERT INTO dispatch_alerts
                (cluster_lat, cluster_lng, total_servings, batch_ids, radius_km)
            VALUES ($1, $2, $3, $4, $5)
            """
        )
        for alert in alerts:
            await stmt.fetch(
                alert.cluster_lat,
                alert.cluster_lng,
                alert.total_servings,
                alert.batch_ids,
                alert.radius_km,
            )
    return len(alerts)


async def assign_ngos_to_alerts(pool: asyncpg.Pool, alerts: List[DispatchAlert]):
    """Assigns the nearest NGO to each cluster and updates food_batches."""
    if not alerts:
        return

    # Fetch active NGOs
    rows = await pool.fetch(
        """
        SELECT id, current_lat, current_lng
          FROM ngo_partners
         WHERE is_active = TRUE
           AND current_lat IS NOT NULL
           AND current_lng IS NOT NULL
        """
    )
    ngos = [dict(r) for r in rows]
    if not ngos:
        return

    import math

    def haversine(lat1, lon1, lat2, lon2):
        R = 6371.0
        dlat = math.radians(lat2 - lat1)
        dlon = math.radians(lon2 - lon1)
        a = math.sin(dlat / 2)**2 + math.cos(math.radians(lat1)) * math.cos(math.radians(lat2)) * math.sin(dlon / 2)**2
        c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
        return R * c

    async with pool.acquire() as conn:
        for alert in alerts:
            # Find nearest NGO
            nearest_ngo = min(ngos, key=lambda n: haversine(
                alert.cluster_lat, alert.cluster_lng,
                n["current_lat"], n["current_lng"]
            ))
            ngo_id = nearest_ngo["id"]
            
            # Update food_batches to assign the NGO and set status to IN_TRANSIT
            await conn.execute(
                """
                UPDATE food_batches
                   SET ngo_id = $1, status = 'IN_TRANSIT'
                 WHERE id = ANY($2::uuid[])
                """,
                ngo_id, alert.batch_ids
            )


async def run_clustering_pipeline(pool: asyncpg.Pool) -> List[DispatchAlert]:
    """
    Full pipeline:
    1. Fetch available batches
    2. Run KNN clustering
    3. Persist alerts
    4. Assign nearest NGO to the food batches
    5. Return alerts
    """
    batches = await fetch_available_batches(pool)
    alerts = find_clusters(batches)
    await persist_alerts(pool, alerts)
    await assign_ngos_to_alerts(pool, alerts)
    return alerts
