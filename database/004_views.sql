-- ============================================================
-- Open FoodLoop — Phase 1: Utility Views
-- ============================================================

-- ============================================================
-- VIEW: v_available_batches
-- All food batches that are currently available for pickup
-- with donor name and location included.
-- ============================================================

CREATE OR REPLACE VIEW v_available_batches AS
SELECT
    fb.id              AS batch_id,
    fb.servings,
    fb.description,
    fb.expiry_timestamp,
    fb.pickup_lat,
    fb.pickup_lng,
    fb.created_at      AS listed_at,
    d.id               AS donor_id,
    d.name             AS donor_name,
    d.phone            AS donor_phone,
    -- Time remaining until expiry
    fb.expiry_timestamp - NOW() AS time_remaining
FROM food_batches fb
JOIN donors d ON d.id = fb.donor_id
WHERE fb.status = 'AVAILABLE'
  AND fb.expiry_timestamp > NOW()
ORDER BY fb.expiry_timestamp ASC;

-- ============================================================
-- VIEW: v_active_ngos
-- All NGO partners that are currently active with recent pings
-- ============================================================

CREATE OR REPLACE VIEW v_active_ngos AS
SELECT
    id,
    name,
    driver_name,
    current_lat,
    current_lng,
    last_ping_at,
    NOW() - last_ping_at AS since_last_ping
FROM ngo_partners
WHERE is_active = TRUE
ORDER BY last_ping_at DESC NULLS LAST;

-- ============================================================
-- VIEW: v_dashboard_stats
-- Aggregate stats for the donor dashboard
-- ============================================================

CREATE OR REPLACE VIEW v_dashboard_stats AS
SELECT
    (SELECT COUNT(*) FROM food_batches WHERE status = 'AVAILABLE'
         AND expiry_timestamp > NOW())                          AS active_batches,
    (SELECT COALESCE(SUM(servings), 0) FROM food_batches
         WHERE status = 'AVAILABLE' AND expiry_timestamp > NOW()) AS total_available_servings,
    (SELECT COUNT(*) FROM food_batches WHERE status = 'COMPLETED') AS completed_rescues,
    (SELECT COALESCE(SUM(servings), 0) FROM food_batches
         WHERE status = 'COMPLETED')                            AS total_servings_rescued,
    (SELECT COUNT(*) FROM food_batches WHERE status = 'IN_TRANSIT') AS in_transit,
    (SELECT COUNT(*) FROM ngo_partners WHERE is_active = TRUE)  AS active_ngos,
    (SELECT COUNT(*) FROM donors)                               AS registered_donors;
