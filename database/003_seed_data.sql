-- ============================================================
-- Open FoodLoop — Phase 1: Seed Data for Hackathon Demo
-- Coordinates centered around Mumbai, India
-- ============================================================

-- ---- Donors (restaurants / caterers in Mumbai) ----
INSERT INTO donors (id, name, lat, lng, auth_token, phone, email)
VALUES
    ('a1b2c3d4-0001-4000-8000-000000000001',
     'Taj Catering Services', 19.0760, 72.8777,
     'donor_tok_taj_001', '+919876543210', 'taj@foodloop.in'),

    ('a1b2c3d4-0002-4000-8000-000000000002',
     'Annapurna Meals', 19.0330, 73.0297,
     'donor_tok_anna_002', '+919876543211', 'annapurna@foodloop.in'),

    ('a1b2c3d4-0003-4000-8000-000000000003',
     'Green Kitchen Co-op', 19.1136, 72.8697,
     'donor_tok_green_003', '+919876543212', 'green@foodloop.in'),

    ('a1b2c3d4-0004-4000-8000-000000000004',
     'Bombay Tiffin Hub', 19.0176, 72.8562,
     'donor_tok_bombay_004', '+919876543213', 'tiffin@foodloop.in'),

    ('a1b2c3d4-0005-4000-8000-000000000005',
     'Sai Prasad Kitchen', 19.0596, 72.8295,
     'donor_tok_sai_005', '+919876543214', 'sai@foodloop.in')
ON CONFLICT DO NOTHING;

-- ---- NGO Partners (vans on the road) ----
INSERT INTO ngo_partners (id, name, driver_name, current_lat, current_lng, is_active)
VALUES
    ('b2c3d4e5-0001-4000-8000-000000000001',
     'Feeding India Foundation', 'Ramesh Patil', 19.0650, 72.8700, TRUE),

    ('b2c3d4e5-0002-4000-8000-000000000002',
     'Robin Hood Army Mumbai', 'Suresh Sharma', 19.0400, 73.0100, TRUE),

    ('b2c3d4e5-0003-4000-8000-000000000003',
     'Roti Bank NGO', 'Priya Desai', 19.1000, 72.8800, TRUE)
ON CONFLICT DO NOTHING;

-- ---- Food Batches ----
-- Cluster 1: ~Colaba area (~2km radius, >50 servings total) — will trigger dispatch
INSERT INTO food_batches (donor_id, servings, status, expiry_timestamp, description)
VALUES
    ('a1b2c3d4-0001-4000-8000-000000000001', 30, 'AVAILABLE',
     NOW() + INTERVAL '4 hours', 'Biryani — 30 plates'),
    ('a1b2c3d4-0004-4000-8000-000000000004', 25, 'AVAILABLE',
     NOW() + INTERVAL '3 hours', 'Dal Chawal — 25 plates'),
    ('a1b2c3d4-0005-4000-8000-000000000005', 20, 'AVAILABLE',
     NOW() + INTERVAL '5 hours', 'Pav Bhaji — 20 plates');

-- Scattered batch (won't cluster)
INSERT INTO food_batches (donor_id, servings, status, expiry_timestamp, description)
VALUES
    ('a1b2c3d4-0002-4000-8000-000000000002', 15, 'AVAILABLE',
     NOW() + INTERVAL '2 hours', 'Idli Sambar — 15 plates');

-- Already completed batch
INSERT INTO food_batches (donor_id, ngo_id, servings, status, expiry_timestamp, description)
VALUES
    ('a1b2c3d4-0003-4000-8000-000000000003',
     'b2c3d4e5-0001-4000-8000-000000000001',
     40, 'COMPLETED',
     NOW() - INTERVAL '1 hour', 'Pulao — 40 plates (delivered)');

-- ---- Transactions ----
INSERT INTO transactions (batch_id, upi_ref, amount, payer_info)
SELECT fb.id, 'UPI-REF-DEMO-001', 2.00, 'demo_beneficiary@upi'
  FROM food_batches fb
 WHERE fb.status = 'COMPLETED'
 LIMIT 1
ON CONFLICT DO NOTHING;
