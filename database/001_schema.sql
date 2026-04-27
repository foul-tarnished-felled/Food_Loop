-- ============================================================
-- Open FoodLoop — Phase 1: Database Architecture
-- Target: Google Cloud SQL (PostgreSQL 15+)
-- ============================================================

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "cube";
CREATE EXTENSION IF NOT EXISTS "earthdistance";

-- ============================================================
-- ENUM TYPES
-- ============================================================

DO $$ BEGIN
    CREATE TYPE food_batch_status AS ENUM (
        'AVAILABLE',
        'IN_TRANSIT',
        'COMPLETED',
        'EXPIRED'
    );
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

-- ============================================================
-- TABLE: donors
-- Commercial food donors (restaurants, caterers, etc.)
-- ============================================================

CREATE TABLE IF NOT EXISTS donors (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name            VARCHAR(255)     NOT NULL,
    lat             DOUBLE PRECISION NOT NULL
                        CHECK (lat BETWEEN -90 AND 90),
    lng             DOUBLE PRECISION NOT NULL
                        CHECK (lng BETWEEN -180 AND 180),
    auth_token      VARCHAR(512)     NOT NULL UNIQUE,
    phone           VARCHAR(20),
    email           VARCHAR(255),
    created_at      TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ      NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_donors_location
    ON donors USING gist (ll_to_earth(lat, lng));

-- ============================================================
-- TABLE: ngo_partners
-- NGO vans / delivery partners with live tracking
-- ============================================================

CREATE TABLE IF NOT EXISTS ngo_partners (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name            VARCHAR(255)     NOT NULL,
    driver_name     VARCHAR(255)     NOT NULL,
    current_lat     DOUBLE PRECISION NOT NULL DEFAULT 0
                        CHECK (current_lat BETWEEN -90 AND 90),
    current_lng     DOUBLE PRECISION NOT NULL DEFAULT 0
                        CHECK (current_lng BETWEEN -180 AND 180),
    is_active       BOOLEAN          NOT NULL DEFAULT TRUE,
    last_ping_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ      NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ngo_location
    ON ngo_partners USING gist (ll_to_earth(current_lat, current_lng));

-- ============================================================
-- TABLE: food_batches
-- Each surplus food listing from a donor
-- ============================================================

CREATE TABLE IF NOT EXISTS food_batches (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    donor_id            UUID             NOT NULL
                            REFERENCES donors(id) ON DELETE CASCADE,
    ngo_id              UUID
                            REFERENCES ngo_partners(id) ON DELETE SET NULL,
    servings            INTEGER          NOT NULL
                            CHECK (servings > 0),
    status              food_batch_status NOT NULL DEFAULT 'AVAILABLE',
    pickup_lat          DOUBLE PRECISION,
    pickup_lng          DOUBLE PRECISION,
    description         TEXT,
    expiry_timestamp    TIMESTAMPTZ      NOT NULL,
    created_at          TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ      NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_food_batches_status
    ON food_batches (status);
CREATE INDEX IF NOT EXISTS idx_food_batches_expiry
    ON food_batches (expiry_timestamp)
    WHERE status = 'AVAILABLE';
CREATE INDEX IF NOT EXISTS idx_food_batches_donor
    ON food_batches (donor_id);
CREATE INDEX IF NOT EXISTS idx_food_batches_ngo
    ON food_batches (ngo_id);
CREATE INDEX IF NOT EXISTS idx_food_batches_location
    ON food_batches USING gist (ll_to_earth(pickup_lat, pickup_lng))
    WHERE pickup_lat IS NOT NULL AND pickup_lng IS NOT NULL;

-- ============================================================
-- TABLE: transactions
-- Token UPI transactions (1-2 Rs) per food batch
-- ============================================================

CREATE TABLE IF NOT EXISTS transactions (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    batch_id        UUID             NOT NULL
                        REFERENCES food_batches(id) ON DELETE CASCADE,
    upi_ref         VARCHAR(128)     NOT NULL UNIQUE,
    amount          NUMERIC(6, 2)    NOT NULL
                        CHECK (amount >= 0),
    status          VARCHAR(20)      NOT NULL DEFAULT 'SUCCESS'
                        CHECK (status IN ('SUCCESS', 'PENDING', 'FAILED')),
    payer_info      VARCHAR(255),
    created_at      TIMESTAMPTZ      NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_transactions_batch
    ON transactions (batch_id);

-- ============================================================
-- TABLE: dispatch_alerts
-- Generated by the ML clustering engine
-- ============================================================

CREATE TABLE IF NOT EXISTS dispatch_alerts (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    cluster_lat     DOUBLE PRECISION NOT NULL,
    cluster_lng     DOUBLE PRECISION NOT NULL,
    total_servings  INTEGER          NOT NULL,
    batch_ids       UUID[]           NOT NULL,
    assigned_ngo_id UUID
                        REFERENCES ngo_partners(id) ON DELETE SET NULL,
    radius_km       DOUBLE PRECISION NOT NULL DEFAULT 3.0,
    is_acknowledged BOOLEAN          NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ      NOT NULL DEFAULT NOW()
);
