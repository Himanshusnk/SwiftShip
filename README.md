# SwiftShip Control Center

Flutter Web dashboard for the SwiftShip forward-deployed engineer assignment. It connects ERP orders, carrier tracking webhooks, and billing invoices using a Supabase PostgreSQL backend with row-level security, read-only public reporting RPCs, Supabase Auth for operator routes, and a deterministic local demo mode when build variables are omitted.

## Features

- **Public executive dashboards (no login required):**
  - **Overview (`/`):** KPIs (total exposure, SLA breach rate, billing overcharges, quarantined records), carrier/tier/exception filters, charts, ranked fixes, and clickable exceptions showing ERP, tracking, and invoice records side by side.
  - **Exceptions (`/exceptions`):** Filterable exception queue (type, carrier, customer tier, status) with side-by-side source record inspection.
  - **Reconciliation (`/reconciliation`):** Order-level comparison across ERP, tracking, and billing with carrier, tier, and tracking-status filters plus automatic demo fallback.
  - **Diagnosis (`/diagnosis`):** Plain-English root causes for the top 3 exceptions and 2 ready-to-send emails (carrier dispute notice + customer update) with an automated code-level grounding check and copy-to-clipboard actions.
  - **Quarantine (`/quarantine`) *(Stretch)*:** Inspect, edit JSON payloads inline, and replay malformed, duplicate, or orphan records directly into PostgreSQL (`replay_quarantine_record`).
  - **Audit Log (`/audit-log`) *(Stretch)*:** Live append-only history of `Approve Dispute`, `Mark Resolved`, `Escalate`, quarantine replays, and simulated dirty feeds saved in `public.audit_logs`.
  - **Simulate Dirty Feed *(Stretch)*:** One-click button on Overview pushing a fresh messy batch into PostgreSQL — including a renamed ERP column (`order_ref → external_order_id`), a duplicate webhook (safely ignored), and malformed/orphan rows (safely quarantined).
- **Protected operator route (Supabase Auth required via `/login`):**
  - **Data Ingestion (`/ingestion`):** Local UTF-8 CSV/JSON file validation and 5-row preview (files never leave the browser until a secured ingestion endpoint is deployed).

## Run locally

Requires Flutter `>=3.44.0` (Dart `>=3.12.0`). Copy `.env.example` to `.env` with your public publishable key (`sb_publishable_*`), then run in PowerShell:

```powershell
flutter pub get
flutter run -d chrome --dart-define-from-file=.env
```

Only `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` are allowed in the browser. Never expose a secret or service-role key. `.env` is ignored by Git. Builds without Supabase variables automatically run in labeled synthetic demo mode.

## Supabase status & keep-alive

Project `uciixhxyosxnrqcoiwal` (`https://uciixhxyosxnrqcoiwal.supabase.co`) has the schema, idempotent demo seed (`60` orders, `240` tracking events, `60` invoices, `4` quarantined rows), and both read-only RPCs deployed:

- `public.overview_dashboard()` — returns aggregated exposure, carrier/tier breakdowns, ranked opportunities, and critical exception records.
- `public.reconciliation_dashboard()` — returns order-level ERP/tracking/billing reconciliation totals and variance.

All 10 base tables keep Row Level Security enabled with anonymous reads denied (verified HTTP 404 via PostgREST).

The follow-up migration (`supabase/migrations/20270101000000_opportunity_descriptions_and_auth_notes.sql`) is applied on the live project to provide clear descriptions for ranked improvement opportunities and a covering index on `public.exceptions(tenant_id, invoice_id)`.

To keep the Supabase free-tier project active and prevent 7-day auto-pausing, `.github/workflows/supabase-keepalive.yml` pings the read-only `overview_dashboard` RPC every 3 days using the repository's `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` Actions variables.

## Deployment & verification

```powershell
flutter pub get
dart format .
flutter analyze
flutter test
flutter build web --release --base-href /SwiftShip/ --dart-define-from-file=.env
```

Pushing to `main` deploys to GitHub Pages via `.github/workflows/deploy-pages.yml`. Set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` as GitHub repository Actions **variables** (not secrets, since both are compiled into the public web bundle).

See [CUSTOMER_HANDOVER.md](CUSTOMER_HANDOVER.md) for the VP of Operations handover pack and [ARCHITECTURE.md](ARCHITECTURE.md) for the system and security boundary documentation.
