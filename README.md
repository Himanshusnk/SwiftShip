# SwiftShip Control Center

Flutter Web dashboard for the SwiftShip forward-deployed engineer assignment. It provides a public, login-free overview and a reproducible synthetic dataset for the three source systems: ERP orders, carrier tracking, and invoices.

## Run locally

Install Flutter 3.38 or newer. In PowerShell:

```powershell
flutter pub get
$cfg = Get-Content .env | ConvertFrom-StringData
flutter run -d chrome "--dart-define=SUPABASE_URL=$($cfg.SUPABASE_URL)" "--dart-define=SUPABASE_PUBLISHABLE_KEY=$($cfg.SUPABASE_PUBLISHABLE_KEY)"
```

The public publishable key is the only Supabase key allowed in the browser. `.env` is ignored by Git. A build without Supabase configuration uses labeled local demo metrics; backend errors from a configured client are shown instead of being silently replaced with sample values.

## Prepare the Supabase demo

For a new project, apply the migrations in `supabase/migrations/`, then run these files in order:

1. `supabase/schema.sql`
2. `supabase/seed_demo.sql`
3. `supabase/functions.sql`

The seed is safe to run again. It creates 60 orders, 240 tracking events, 60 invoices, and four retained quarantine examples. The reporting RPC calculates all financial figures in PostgreSQL and is scoped to the synthetic `SwiftShip Demo` tenant. Base tables remain denied to anonymous users; the read-only dashboard RPC is granted to `anon` and returns only the sample reporting contract.

The connected project `uciixhxyosxnrqcoiwal` has the schema, demo seed, and dashboard RPC applied. All operational tables keep RLS enabled and deny anonymous table access; the read-only RPC is granted to `anon` and returns the synthetic dashboard contract. The live demo seed is idempotent.

## Verification

```powershell
flutter analyze
flutter test
flutter build web --release
```

Pushing to `main` runs the GitHub Pages workflow in `.github/workflows/deploy-pages.yml`. The intended public URL is `https://himanshusnk.github.io/SwiftShip/`; GitHub must allow Pages deployments from Actions. The hosted site uses the synthetic fallback unless the public Supabase URL and publishable key are configured as repository Actions variables and the SQL files above have been applied.

The handover, sample root causes, email templates, runbook, and 30-day measures are in [CUSTOMER_HANDOVER.md](CUSTOMER_HANDOVER.md). [ARCHITECTURE.md](ARCHITECTURE.md) documents the app structure and security boundary.

## Assignment scope and limits

Implemented here: the responsive dashboard shell, light/dark/system themes, a deterministic sample reconciliation summary, source-file CSV/JSON preview, an idempotent normalized SQL seed, quarantine sample rows, and a read-only dashboard reporting function.

Still needed before using real customer data: authenticated ingestion endpoints, persisted reconciliation runs, exception and quarantine review actions, audited disposition actions, reviewed carrier contract and FX data, monitoring/backups, and production build variables for the hosting platform. The dashboard currently reports the synthetic assignment dataset. Do not treat synthetic exposure figures as SwiftShip's measured monthly loss. No Android APK is required by the assignment brief.
