# 🍲 Open FoodLoop — Decentralized Food Rescue Platform

> Routes perishable surplus food from commercial donors to NGOs, who distribute it via 1-2 Rs UPI token transactions. Real-time GPS tracking + KNN clustering for route efficiency.

## Project Structure

```
Food_Loop Project/
├── database/                     # Phase 1 — PostgreSQL
│   ├── 001_schema.sql            # Tables, indexes, constraints
│   ├── 002_triggers.sql          # PL/pgSQL triggers & functions
│   ├── 003_seed_data.sql         # Mumbai demo data
│   └── 004_views.sql             # Utility views
├── backend/                      # Phase 2 — FastAPI + ML
│   ├── app/
│   │   ├── main.py               # FastAPI app entry point
│   │   ├── config.py             # Pydantic settings
│   │   ├── database.py           # asyncpg connection pool
│   │   ├── models.py             # Request/response schemas
│   │   ├── routes.py             # All REST endpoints
│   │   ├── clustering.py         # KNN BallTree engine
│   │   └── run.py                # Uvicorn runner
│   ├── requirements.txt
│   └── .env.example
├── frontend_web/                 # Phase 3 — Angular (Donor UI)
│   └── src/app/
│       ├── dashboard/            # Food log form + stats
│       ├── map-tracker/          # Google Maps live NGO tracker
│       └── services/             # API service
└── frontend_mobile/              # Phase 3 — Flutter (NGO UI)
    └── lib/
        ├── main.dart
        ├── screens/tracker_screen.dart
        └── services/
            ├── api_service.dart
            └── location_service.dart
```

## Quick Start

### 1. Database (PostgreSQL)
```bash
# Create database
psql -U postgres -c "CREATE DATABASE foodloop;"

# Run migration scripts in order
psql -U postgres -d foodloop -f database/001_schema.sql
psql -U postgres -d foodloop -f database/002_triggers.sql
psql -U postgres -d foodloop -f database/003_seed_data.sql
psql -U postgres -d foodloop -f database/004_views.sql
```

### 2. Backend (FastAPI)
```bash
cd backend
cp .env.example .env        # Edit with your DB credentials
pip install -r requirements.txt
python -m app.run
# API: http://localhost:8000
# Docs: http://localhost:8000/docs
```

### 3. Angular Web UI
```bash
cd frontend_web
npm install
npx ng serve
# Open: http://localhost:4200
```

### 4. Flutter Mobile UI
```bash
cd frontend_mobile
flutter pub get
flutter run
```

## API Endpoints

| Method | Endpoint               | Description                        |
|--------|------------------------|------------------------------------|
| POST   | `/api/food/log`        | Donor logs a surplus food batch    |
| GET    | `/api/food/available`  | List all available batches         |
| POST   | `/api/ngo/location`    | NGO van sends GPS coordinates      |
| GET    | `/api/ngo/{id}/location` | Get specific NGO's location      |
| GET    | `/api/ngo/all`         | List all active NGO locations      |
| POST   | `/api/dispatch/check`  | Run KNN clustering engine          |
| GET    | `/api/dashboard/stats` | Dashboard aggregate statistics     |
| GET    | `/api/health`          | Health check                       |

## Tech Stack
- **Database**: PostgreSQL (Cloud SQL compatible)
- **Backend**: Python FastAPI + asyncpg
- **ML Engine**: scikit-learn BallTree (haversine KNN)
- **Web UI**: Angular 20 (standalone components)
- **Mobile UI**: Flutter/Dart (geolocator + permission_handler)
