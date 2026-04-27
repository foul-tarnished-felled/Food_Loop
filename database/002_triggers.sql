-- ============================================================
-- Open FoodLoop — Phase 1: PL/pgSQL Triggers & Functions
-- ============================================================

-- ============================================================
-- FUNCTION: auto_expire_food_batch()
-- Trigger function: On any row-level operation on food_batches,
-- check if expiry_timestamp has passed. If so, force status
-- to 'EXPIRED' regardless of what was inserted/updated.
-- ============================================================

CREATE OR REPLACE FUNCTION auto_expire_food_batch()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.expiry_timestamp <= NOW() AND NEW.status != 'EXPIRED' THEN
        NEW.status := 'EXPIRED';
        RAISE NOTICE 'Batch % auto-expired: expiry_timestamp (%) has passed.',
                      NEW.id, NEW.expiry_timestamp;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_auto_expire_on_upsert ON food_batches;
CREATE TRIGGER trg_auto_expire_on_upsert
    BEFORE INSERT OR UPDATE ON food_batches
    FOR EACH ROW
    EXECUTE FUNCTION auto_expire_food_batch();

-- ============================================================
-- FUNCTION: bulk_expire_stale_batches()
-- Called by a cron job (pg_cron or Cloud Scheduler) to sweep
-- all AVAILABLE batches whose expiry has passed.
-- Returns count of expired rows.
-- ============================================================

CREATE OR REPLACE FUNCTION bulk_expire_stale_batches()
RETURNS INTEGER AS $$
DECLARE
    affected INTEGER;
BEGIN
    UPDATE food_batches
       SET status     = 'EXPIRED',
           updated_at = NOW()
     WHERE status = 'AVAILABLE'
       AND expiry_timestamp <= NOW();

    GET DIAGNOSTICS affected = ROW_COUNT;

    RAISE NOTICE 'bulk_expire_stale_batches: expired % batches.', affected;
    RETURN affected;
END;
$$ LANGUAGE plpgsql;

-- ============================================================
-- FUNCTION: auto_set_updated_at()
-- Generic trigger to keep updated_at columns current.
-- ============================================================

CREATE OR REPLACE FUNCTION auto_set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_donors_updated_at ON donors;
CREATE TRIGGER trg_donors_updated_at
    BEFORE UPDATE ON donors
    FOR EACH ROW EXECUTE FUNCTION auto_set_updated_at();

DROP TRIGGER IF EXISTS trg_ngo_partners_updated_at ON ngo_partners;
CREATE TRIGGER trg_ngo_partners_updated_at
    BEFORE UPDATE ON ngo_partners
    FOR EACH ROW EXECUTE FUNCTION auto_set_updated_at();

DROP TRIGGER IF EXISTS trg_food_batches_updated_at ON food_batches;
CREATE TRIGGER trg_food_batches_updated_at
    BEFORE UPDATE ON food_batches
    FOR EACH ROW EXECUTE FUNCTION auto_set_updated_at();

-- ============================================================
-- FUNCTION: set_pickup_coords_from_donor()
-- Automatically copies the donor's lat/lng to the food batch
-- pickup location if not explicitly provided.
-- ============================================================

CREATE OR REPLACE FUNCTION set_pickup_coords_from_donor()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.pickup_lat IS NULL OR NEW.pickup_lng IS NULL THEN
        SELECT lat, lng
          INTO NEW.pickup_lat, NEW.pickup_lng
          FROM donors
         WHERE id = NEW.donor_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_set_pickup_coords ON food_batches;
CREATE TRIGGER trg_set_pickup_coords
    BEFORE INSERT ON food_batches
    FOR EACH ROW
    EXECUTE FUNCTION set_pickup_coords_from_donor();
