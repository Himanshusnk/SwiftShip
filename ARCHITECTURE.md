# SwiftShip Control Center Architecture

## 1. System architecture

SwiftShip is a public Flutter Web client backed by Supabase hosted PostgreSQL. The browser handles presentation, navigation, input validation, and display formatting. PostgreSQL owns durable records, authorization boundaries, normalization constraints, and every reconciliation or financial result. The browser must never derive exposure, penalties, overcharges, carrier losses, exception losses, or improvement rankings.

The architecture is feature-first and layered. A feature owns its UI, state coordination, domain contract, and data adapter. `core/` holds cross-feature primitives; `shared/` holds reusable UI and layouts; `services/` coordinates specialized workflows without taking over persistence or financial rules.

## 2. Frontend architecture

- `app/` owns application composition, central infrastructure providers, and the single router configuration.
- `config/` reads compile-time environment values and defines application constants.
- `core/` owns theme tokens, common exceptions, formatting, validation, and strings.
- `data/` owns the injected Supabase datasource. Feature repository interfaces and implementations stay with their feature.
- `domain/` contains only genuinely shared domain contracts; feature-specific entities and repository interfaces stay inside their feature.
- `features/<name>/` follows `data/`, `domain/`, `providers/`, and `presentation/` boundaries as work is added.
- `shared/` contains navigation and responsive layout primitives shared across modules.
- `services/` is reserved for ingestion, reconciliation, analytics, diagnosis, and email orchestration interfaces/implementations when those workflows are built.

No feature screen should issue Supabase queries. Screens render provider state and send user actions to providers. Providers coordinate asynchronous work through repository interfaces. Repository implementations use the datasource and map transport/database failures into app errors.

## 3. Feature responsibilities

| Feature | Responsibility |
| --- | --- |
| Overview | Display safe operational summary metrics and trends returned by PostgreSQL. |
| Exceptions | Browse and manage reconciliation exceptions under server authorization. |
| Reconciliation | Request or inspect database-owned reconciliation runs and results. |
| Ingestion | Select CSV files, validate file shape, and submit raw rows for idempotent server processing. |
| Quarantine | Review rejected or ambiguous ingestion records and their resolution state. |
| Diagnosis | Present customer/operation diagnosis returned by an authorized server operation. |
| Audit Log | Present append-only audit events permitted for the current public access model. |

The overview screen and its typed repository/provider contract are implemented. Ingestion supports local CSV/JSON file selection, UTF-8 parsing, structural validation, and a five-row browser-only preview. The upload remains disabled until a secured ingestion endpoint exists. Other module routes state their required data boundary and show that the backend contract is unavailable; they do not fabricate records or pretend actions succeeded.

## 4. Riverpod state management

`ProviderScope` is installed once at the application root. `app_providers.dart` composes `AppConfiguration`, the single initialized Supabase client, the datasource, and a disposed-on-shutdown `GoRouter`. It does not contain feature business providers. Each feature owns its repository interface/adapter and async providers; the overview implementation is under `features/overview/`. Repository instances are reused through Riverpod providers, and screens invalidate their feature provider when they request a refresh. Provider errors remain `AsyncError` values and are mapped at the repository boundary.

Application appearance is controlled by `themeModeProvider` and `ThemeModeController`. It starts in system mode, restores the saved `ThemeMode` from browser preferences, and persists explicit user changes. `MaterialApp` owns the light and dark `ThemeData`; `AppPalette` is a `ThemeExtension` for semantic app colors. Widgets read palette tokens from the current theme instead of embedding light-only colors. Theme changes therefore flow through cards, text, charts, tables, dialogs, form controls, navigation, and status indicators. The top navigation menu and Settings route use the same controller.

## 5. Supabase communication flow

The startup path loads compile-time `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` values. When configured, `Supabase.initialize` creates the client once; startup errors are retained as application state so the shell can still render. Data flow is `screen → Riverpod provider → feature repository → injected Supabase datasource → approved PostgreSQL view/RPC/table operation`. The overview repository calls `overview_dashboard()` and maps its response to typed domain values. That security-definer RPC is deployed and granted to `anon`; it is scoped to the synthetic demo tenant. Missing local configuration can use the labeled local sample, while configured backend errors remain visible. No service-role or secret credential belongs in the browser.

The application is specified as public and login-free. Public access must therefore be deliberately narrow: keep base operational tables private to `anon`, enable RLS, and expose only reviewed, non-sensitive aggregate views or narrowly scoped RPCs needed for public pages. Do not expose shipment/customer row details, raw payloads, invoices, or audit details to anonymous users. PostgreSQL views must use invoker security where appropriate, and any security-definer RPC must pin a safe `search_path`, validate inputs, and grant execute only to intended roles. This policy model must be reviewed against the actual data before deployment; the schema foundation creates no broad anonymous policy.

## 6. PostgreSQL reconciliation responsibility

PostgreSQL is the source of truth for the current dashboard reconciliation calculations. `overview_dashboard()` calculates SLA status, SLA exposure, invoice overcharges, stalled shipment exposure, carrier totals, quarantine counts, and the critical exception response from normalized demo rows. Flutter displays returned values and formats them for users. No public views are defined. Persisted reconciliation runs, exception disposition, quarantine review, and customer-data ingestion still need authenticated, audited database contracts before use with real customer data.

## 7. Data ingestion pipeline

CSV/JSON selection and parsing happen in the browser only to inspect encoding, headers/keys, and row shape; files are limited to 10 MB and the UI previews at most five rows. No file bytes leave the browser. A future upload must associate each row with a source and idempotency key and submit raw rows to a restricted ingestion boundary. PostgreSQL stores the original payload in `raw_ingestion_records`, validates and normalizes it into the relevant canonical table, and records rejected or ambiguous rows in quarantine. Unique constraints make retries safe. A database reconciliation operation evaluates normalized records and writes exceptions. The UI then queries authorized results.

```mermaid
flowchart LR
  U[User selects CSV] --> P[Flutter file picker and CSV shape validation]
  P --> R[Restricted ingestion endpoint]
  R --> Raw[(raw_ingestion_records)]
  Raw --> V[PostgreSQL validation and normalization]
  V -->|valid and idempotent| N[(erp_orders / tracking_events / invoices)]
  V -->|invalid or ambiguous| Q[(quarantine_records)]
  N --> F[PostgreSQL reconciliation function]
  F --> E[(exceptions)]
  N --> A[Reviewed aggregate views or RPCs]
  E --> A
  A --> RP[Riverpod repository/provider]
  RP --> UI[Flutter feature UI]
```

## 8. Database structure and integrity

`supabase/schema.sql` establishes tenant-scoped canonical entities and a raw-ingestion boundary; the same initial baseline is versioned as a deployable migration in `supabase/migrations/`. UUID primary keys are used for internal identity; external source identifiers are unique within a tenant/source. Foreign keys connect tracking events and invoices to orders where a reliable link exists, contracts to carriers, and exceptions/quarantine/audit entries to their source records where possible. Check constraints validate positive amounts, supported status values, and valid time intervals. Indexes support tenant-scoped lookups and common chronological queues. Raw JSON is retained separately from normalized columns. Exact mappings and financial rules remain future work.

RLS is enabled on every operational table. The baseline defines no anonymous table-read/write policies. Public data access should be added only through reviewed aggregate contracts after the data classification and deployment model are agreed. The publishable key must never be granted unrestricted write access; production ingestion needs a separately secured server-side boundary.

## 9. Error handling

Datasource errors are translated at repository boundaries into typed app failures. Providers expose loading, empty, data, and error states. The overview presents a database-unavailable notice and missing values without substituting zeros. Shared presentation widgets render loading, empty, and status states consistently. No UI reports success without a committed server response. Retry behavior must respect idempotency keys.

## 10. Environment configuration

Use `.env.example` as a template for a local, ignored `.env` file. Run Flutter with `--dart-define-from-file=.env`; Vercel builds should receive `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` as build-time environment values passed to Flutter's `--dart-define` flags. Flutter Web embeds these values in downloadable assets, so they are public. Use only the publishable key and enforce RLS. Never add a secret/service-role key. `flutter_dotenv` is intentionally omitted because compile-time defines are a better fit for production Flutter Web configuration and avoid shipping a dotenv asset.

## 11. Deployment architecture

Build the Flutter Web release into `build/web` and deploy that directory to Vercel. `vercel.json` rewrites application paths to `index.html`, allowing browser refresh and deep links to resolve through `go_router`. Supabase hosts PostgreSQL and reviewed SQL functions/views. Configure the production URL and publishable key as Vercel build variables, keep database migrations in version control, and apply SQL through a controlled Supabase deployment workflow. No backend service is introduced in this foundation.

## Structural deviations

- `raw_ingestion_records` is added to the requested database entities because preserving raw payloads and making retries idempotent requires an explicit ingestion boundary.
- `domain/` is reserved for contracts shared across features; feature-owned entities and repository interfaces belong in each feature to avoid duplicate ownership.
- `flutter_dotenv` is omitted in favor of Flutter compile-time defines for Web builds.
- The desktop and responsive navigation behavior is implemented in one `ResponsiveLayout` because both are part of the same shell decision; a separate `desktop_layout.dart` would duplicate that responsibility.
- `seed.sql` is omitted because there are no approved reference or business records to seed. No sample operational data is fabricated.
