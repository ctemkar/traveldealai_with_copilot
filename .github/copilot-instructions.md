# TravelDealAI - AI Agent Instructions

## Architecture Overview

**Dual-Service Architecture**: Flutter frontend + Node.js backend with event-driven pricing pipeline

### Data Flow Pattern
1. **Flutter App** → calls `BackendService.initiateSearch()` → **Backend** `/api/search`
2. **Backend** → calls Amadeus API → publishes events to Kafka (`flight_price_updates` topic)
3. **Kafka Consumer** → reads events → scores with Gemini AI → stores in `dealsStore` Map
4. **Flutter App** → can fetch scored deals via `/api/deals` endpoint

**Critical**: The backend acts as a proxy/orchestrator. Direct Amadeus calls from Flutter are fallback-only when backend fails (see `FlightProvider.searchAllClasses()`).

## Key Services & Integration Points

### Backend Services (`backend/`)
- `amadeusClient.js`: Wraps Amadeus SDK for flight search
- `geminiClient.js`: AI-powered deal scoring (returns `{score, label, aiExplanation}`)
- `confluentClient.js`: Kafka producer/consumer for price event streaming
- `index.js`: Express server with `/api/search` (sync) and `/api/deals` (async scored results)

### Flutter Services (`lib/services/`)
- `BackendService`: Primary HTTP client to Node backend (`BACKEND_BASE_URL` env var)
- `AmadeusService`: Direct Amadeus API fallback with OAuth2 token management
- `BookingService`: Deep linking to Amadeus booking via `url_launcher`

### State Management
**Provider pattern** with `FlightProvider` as the single source of truth:
- Manages loading states separately: `_isLoading` (search) vs `_isGridLoading` (flexible dates grid)
- Implements sequential search pattern to avoid rate limits: Economy → Premium Economy → Business (300ms delays)
- Currency persisted via `SharedPreferences`

## Development Workflows

### Running the App
```bash
# Flutter app (from root)
flutter run
# or use VS Code task: "Run Flutter App"

# Backend server (from backend/)
cd backend && npm start
# Runs on PORT 3000 by default
```

### Environment Configuration
**Two `.env` files required**:

1. **Root `.env`** (Flutter):
   ```
   AMADEUS_API_KEY=your_key
   AMADEUS_API_SECRET=your_secret
   AMADEUS_BASE_URL=https://test.api.amadeus.com
   BACKEND_BASE_URL=http://localhost:3000
   ```

2. **`backend/.env`** (Node):
   ```
   AMADEUS_CLIENT_ID=your_key
   AMADEUS_CLIENT_SECRET=your_secret
   CONFLUENT_BOOTSTRAP_SERVER=pkc-xxx.confluent.cloud:9092
   CONFLUENT_API_KEY=your_kafka_key
   CONFLUENT_API_SECRET=your_kafka_secret
   GOOGLE_PROJECT_ID=your_gcp_project
   GOOGLE_LOCATION=us-central1
   ```

**Graceful degradation**: Missing Kafka/Gemini credentials will skip consumer/AI features but allow basic search.

### Testing External APIs
- Amadeus: Test mode uses `test.api.amadeus.com` (free tier, limited data)
- Mock scoring in `geminiClient.js` when `GOOGLE_PROJECT_ID` contains `your_`
- Use `test_url.dart`/`test_url.js` for quick API verification

## Project-Specific Conventions

### Error Handling Pattern
**Retry with Fallback**: Flutter provider tries backend first, falls back to direct Amadeus, displays user-friendly errors:
```dart
try {
  offers = await _backendService.initiateSearch(...);
} catch (e) {
  debugPrint('Backend failed: $e');
  try {
    offers = await _amadeusService.searchFlights(...);
  } catch (ae) {
    _error = 'Search failed: $ae';
  }
}
```

### Model Conventions
- All API models in `lib/models/flight_model.dart` match Amadeus JSON structure exactly
- AI scoring fields (`score`, `label`, `aiExplanation`) are optional extensions added by backend
- Use `cabinName` getter for display-friendly cabin class names

### Travel Class Naming
**Always use Amadeus enum values**:
- `ECONOMY`, `PREMIUM_ECONOMY`, `BUSINESS`, `FIRST` (not "eco", "business class", etc.)
- Display values derived via `FlightOffer.cabinName` getter

### Data Persistence
- `SharedPreferences` for user currency selection only
- No local flight data caching (always fetch fresh from APIs)
- Backend `dealsStore` is in-memory Map (top 10 deals per route/date)

## Critical Code Locations

### Flexible Date Grid Logic
`lib/widgets/flexible_dates_grid.dart` + `FlightProvider.fetchFlexiblePrices()`:
- Generates 7x7 grid (±3 days from selected date)
- Makes 49 parallel backend searches (handles rate limits internally)
- Displays best price for each date combination

### Airport/Airline Data
Static reference data in `lib/data/`:
- `airports.dart`: IATA codes → names (used by typeahead search)
- `airlines.dart`: Carrier codes → full names

### Platform-Specific Builds
Standard Flutter multi-platform setup. No custom native code. Tested platforms: iOS, Android, Web.

## Common Tasks

**Add new search filter**: Modify `BackendService.initiateSearch()` params → update `backend/index.js` `/api/search` endpoint → pass to `amadeusClient.searchFlights()`

**Change deal scoring logic**: Edit `backend/geminiClient.js` prompt or mock scoring formula

**Update UI theme**: All in `lib/main.dart` `ThemeData` (Material 3, blue/green color scheme)

**Debug backend issues**: Check `flutter_XX.log` files for backend connection errors (auto-generated logs in root)
