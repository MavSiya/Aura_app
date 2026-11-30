# Aura iOS — Architecture

Aura is a SwiftUI app (iOS 18, Swift 6). It is built with **MVVM**. The server
(`../backend`) is the source of truth and runs the PAMP-7 model. The app keeps
a SwiftData cache so it still works offline. **The app never computes a risk
itself.**

## Folders

```
Aura/
  App/            AuraApp (@main), RootView (routing), AppState (route + tab),
                  AppDependencies (creates every service once)
  Features/       One folder per screen: <Name>View.swift + <Name>ViewModel.swift
    Auth/         Onboarding, Login, Registration, VerifyEmail, BasicInfoSetup
    Today/        Tomorrow's-risk gauge, metric tiles
    Forecast/     7-day forecast, explanations, custom-trigger status
    Track/        Daily check-in: each of the 18 triggers once (TrackViewModel.Section), weather OK/Edit;
                  also opened as a sheet for past days from the Diary
    Episode/      Log / edit a migraine episode
    Diary/        Episodes + check-in days; tap a calendar day or row to edit it
    Insights/     30-day risk history (server), personal sleep & stress model status (v16),
                  trigger associations (on device)
    Triggers/     Add custom trigger
    Profile/      Profile, Edit personal data, Account settings, Delete account
    Report/       Diary report model, PDF document, exporter, share sheet
    Shared/       Server settings sheet/card
  Components/     Reusable, data-free views (cards, chips, gauge, chart, badges)
  DesignSystem/   Theme tokens (colours, fonts, spacing, radii)
  Models/         SwiftData models + enums (StandardTrigger = the 18 model IDs)
  Networking/     APIClient, DTOs, APIError
  Services/       LocalStore, SyncService, ForecastService, WeatherService,
                  UserSession, NetworkMonitor, TriggerMapper, EpisodeDayResolver,
                  AssociationCalculator, SyncMapping
AuraTests/        XCTest unit tests (TriggerMapper, EpisodeDayResolver, AssociationCalculator,
                  chip cycle / form coverage / v16 DTOs)
```

## MVVM rules used in this project

- **View**: layout only. Holds its ViewModel as
  `@State private var viewModel: XViewModel` and gets it through
  `init(viewModel:)`. Reads `AppDependencies` from the environment only to
  build child ViewModels or to watch `store.revision`.
- **ViewModel**: `@MainActor @Observable final class`. Owns screen state and
  user actions (`save()`, `delete()`, …). Talks to services, never to
  `ModelContext` directly.
- **Services**: shared, long-lived, created once in `AppDependencies`.
- **Components**: no data access; everything comes in as parameters.

Reloading: views attach `.task(id: dependencies.store.revision) { viewModel.load() }`.
`LocalStore.save()` bumps `revision`, so every screen showing that data reloads.

To change a screen's look, edit its `View`. To change what it does, edit
its `ViewModel`. To change the design for every screen, edit `Theme.swift`.

## Data flow

```
 View ──action──▶ ViewModel ──▶ LocalStore (SwiftData, needsSync flags / PendingDeletion)
                                   │
                         SyncService.requestSync()
                                   │  push: deletions → triggers → episodes → diary
                                   │  pull: GET /v1/diary?since=cursor
                                   ▼
                         ForecastService.refresh()  ──▶ GET /v1/forecast
                                   │                     (snapshot cached for offline)
                                   ▼
                         Views re-render (Observation)
```

Sync runs on launch, when the app becomes active, when the network comes back,
and after each save.

## Key rules

- **Unknown is not "no".** Every trigger input is optional. `nil` is never
  sent as `0`. `TriggerMapper` is the only place where form inputs become
  model 0/1 values. A chip answer always overrides a derived value.
- **Migraine per day.** `EpisodeDayResolver` decides it: 1 if an episode
  touches the day, 0 if the user tapped "No migraine today", unknown
  otherwise. Editing an episode re-uploads every day in the old ∪ new range.
- **Weather.** The server suggests a value. It only counts once the user taps
  OK (`auto_confirmed`) or picks an answer (`auto_edited` / `manual`).
- **Bands.** These come from the server: Low < 10 %, Moderate 10–25 %,
  High ≥ 25 %.
- **Disclaimer.** Every screen that shows a probability (Today, 7-day
  forecast, Insights) also shows `ResearchDisclaimer`, because PAMP-7 has
  `clinical_validation = false`. The PDF footer carries the same text.
- **Offline.** If the server can't be reached, the last forecast is shown with
  a "As of <date> · offline" badge (`ForecastStatusBadge`).
- **Privacy.** Diary data and request/response bodies are never logged.

## Auth (mocked)

There are no passwords. `UserSession` keeps a per-device email → user-ID map:
- Logging in with a new email creates a user (`POST /v1/users`).
- **Use demo account** signs in as the seeded user
  `00000000-0000-4000-8000-000000000001` (run `make seed` on the backend).

Signing out wipes the local cache. The data stays on the server.

## Running

```sh
# backend
cd ../backend && make seed && make run        # http://localhost:8000
# app (iPhone 15 Pro sim only has iOS 17.4 here; the app needs iOS 18+)
xcodebuild -project Aura.xcodeproj -scheme Aura \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

To change the server URL, use the gear icon on Onboarding/Login, or go to
Profile → Account Settings.

## Model v16 (personal sleep & stress)

- The 18 binary triggers are still the model input. `raw.sleep_hours` and
  `raw.stress_level` (0–4) are sent too, and the server's personal model
  starts using them once there is enough of the user's own data.
- `GET /v1/forecast` → `numeric_personalization[]` (`learning` / `active` /
  `inactive`) is shown on Insights; Track shows whether exact values are used.
  Explanations can include `sleep_hours` / `stress_level` (`NumericInput`).
- **Chip cycle** (`TriState.nextAnswer`): an answer beats the derived value,
  and every tap changes what the chip shows. With nothing derived:
  unknown → Yes → No → unknown. With a derived value: auto ↔ the opposite.
- **Conflicts**: `PUT` responses carry `applied`. When it is `false` (or the
  server copy is newer), the server version is applied locally and
  `SyncService.lastConflict` shows a dismissible banner on Today / Track.
