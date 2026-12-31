# SwiftShip Control Center

SwiftShip Control Center is the planned public Flutter Web workspace for logistics operations reconciliation. It will connect ERP orders, carrier tracking events, and billing records so teams can investigate delivery and billing exceptions.

## Technology

- Flutter Web and Dart with Material 3
- Riverpod for application state and `go_router` for deep-linkable navigation
- Supabase hosted PostgreSQL for persisted records and server-side reconciliation results
- Vercel for static web hosting

## Project structure

The codebase uses a feature-first, layered layout. Shared app setup lives in `lib/app`, `lib/config`, and `lib/core`. Feature-specific data, domain, providers, and presentation code live under `lib/features`. Database foundations and architecture notes live in `supabase/` and [ARCHITECTURE.md](ARCHITECTURE.md).

## Development setup

Install a current stable Flutter SDK with Dart 3.12 or newer, then from this directory run:

```sh
flutter pub get
flutter run -d chrome --dart-define-from-file=.env
```

For a web build, run:

```sh
flutter build web --release --dart-define-from-file=.env
```

Flutter Web configuration is compiled into the public client bundle. Use only `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` here. Never put a service-role or secret key in Flutter or Vercel build variables. See [.env.example](.env.example) and the environment section in [ARCHITECTURE.md](ARCHITECTURE.md).

## Current implementation status

The application shell, responsive navigation, persistent light/dark/system theme selection, typed overview data contract, overview KPI and analytics layout, loading/error/empty states, and module-specific backend boundaries are implemented. Data ingestion supports local CSV/JSON validation and preview; no file is sent to a server. `overview_dashboard()` must still be deployed in Supabase; no data is fabricated when it is absent. Feature workflows, reconciliation rules, approved public reporting policies, ingestion writes, and production diagnosis/audit contracts remain unimplemented. Flutter's standard web, Android, and Windows scaffolds are present.

Verification completed with `flutter pub get`, `flutter analyze`, `flutter test`, and `flutter build web --release`. The final test and Web build ran from a clean temporary copy after OneDrive held a generated test-assets directory open in the repository workspace.
