# SwiftShip Control Center — Operations Handover

**Prepared for:** SwiftShip VP of Operations  
**Dataset:** Synthetic assignment demonstration, anchored at 31 Dec 2026 00:00 UTC  
**Status:** Schema, idempotent seed, and read-only reporting RPCs (`overview_dashboard`, `reconciliation_dashboard`) are deployed and active on Supabase (`uciixhxyosxnrqcoiwal`). All public dashboard views open without login.

## Diagnosis: where the money is going

The repeatable dataset connects **60 ERP orders**, **240 carrier tracking events**, **60 invoices** ($2,855 total billed), and **4 quarantined source records**. It deliberately includes a repeated webhook ID (`SS-EVT-001-2`), out-of-order tracking scans, mixed date (`31/12/2026`) and currency (`$USD 1,234.50`) formats, an orphan tracking event (`NO-SUCH-ORDER`), and a duplicate invoice (`DUP-INV-1`). Re-running `supabase/seed_demo.sql` creates zero duplicates.

PostgreSQL calculates **$2,200 USD** in sample financial exposure across the batch:

| Ranked fix | Monthly opportunity (sample batch) | Exposure by carrier |
| --- | ---: | --- |
| 1. Late delivered orders (SLA breaches) | **$1,500** | Northstar: **$1,200** |
| 2. Stalled shipments (>48h without scan) | **$500** | Pacific Freight: **$500** |
| 3. Carrier billing overcharges (10 invoices × $20) | **$200** | MetroShip: **$500** |
| 4. Orphan / malformed records in quarantine | **$0** direct (4 records held) | — |

All 60 sample orders are past their promised window at the reporting anchor date (100% SLA breach rate across both Enterprise and Standard tiers). These figures describe the synthetic demonstration batch only and should not be treated as SwiftShip's actual monthly loss.

### Top 3 exceptions (exact database values, tied at $70 each)

| Order | Carrier | Evidence | Calculated exposure |
| --- | --- | --- | ---: |
| SS-ORD-006 | Northstar | Promised 28 Dec 2026 00:00 UTC; delivered 30 Dec 2026 00:00 UTC (48h late); invoice SS-INV-006 billed **$75** vs **$55** contracted | **$70** ($50 SLA + $20 overcharge) |
| SS-ORD-012 | Northstar | Latest scan `in_transit` at 28 Dec 2026 00:00 UTC (72h stalled); invoice SS-INV-012 billed **$75** vs **$55** contracted | **$70** ($50 stalled + $20 overcharge) |
| SS-ORD-018 | Northstar | Promised 28 Dec 2026 00:00 UTC; delivered 30 Dec 2026 00:00 UTC (48h late); invoice SS-INV-018 billed **$75** vs **$55** contracted | **$70** ($50 SLA + $20 overcharge) |

- **SS-ORD-003 (late delivery example):** Promised 28 Dec 2026 00:00 UTC; delivered 30 Dec 2026 00:00 UTC (48h late); invoice SS-INV-003 billed **$40** vs **$40** contracted (**$50** SLA impact).
- **SS-ORD-006 (overcharge example):** Invoice SS-INV-006 billed **$75** vs **$55** contracted (**$20** overcharge).

All root causes and ready-to-send emails are also generated live in the **Diagnosis** screen with an automated check confirming every order ID, invoice ID, and dollar figure matches PostgreSQL.

## Day 1 and the next 30 days

**Day 1 (works today):** Public dashboards (**Overview**, **Exceptions**, **Reconciliation**, **Diagnosis**) open with no login and show server-calculated exposure, carrier/tier/type filters, side-by-side ERP/tracking/invoice records, and verified email drafts. All operational base tables keep Row Level Security enabled with anonymous reads denied. Protected operator routes (**Data Ingestion**, **Quarantine**, **Audit Log**) require Supabase Auth.

**Weeks 2–4 (requires SwiftShip IT & Finance access):** Supply read-only ERP/carrier/billing feed credentials outside Flutter, confirm official rate-card effective dates, exchange-rate source, and promise-time timezone, deploy authenticated server-side ingestion and quarantine replay RPCs, and assign owners for monitoring, backups, and exception disposition thresholds.

## Operations runbook

- **Carrier feed goes down:** Record the carrier name and outage start time, hold the last successful watermark, and never replay partial files as a new batch. Request a bounded time-window export from the carrier. Replay with the original event IDs, confirm zero duplicate inserts, and review the oldest open stalled shipments first.
- **Quarantined records pile up:** Pause only the affected source batch, keep every raw payload and exact reason code intact, group rows by reason code, and fix mappings at the source. Revalidate a small sample before replaying. Never delete a row just to clear the queue; record operator decisions in the audit log.

## 30-day KPIs to prove recovery

1. Week-over-week reduction in open SLA breaches and stalled shipments (>48h without scan).
2. Carrier overcharge dollars recovered (verified by credit memos against invoice IDs).
3. Duplicate webhook inserts maintained at zero; quarantine backlog age tracked by source.
4. Percentage of ERP orders and carrier invoices reconciled against an approved contract and currency.

## Ready-to-send emails (verified against database)

**Carrier dispute notice — Northstar**  
Subject: Dispute of $20 overcharge on invoice SS-INV-006  

Please review invoice SS-INV-006 for order SS-ORD-006. Our contracted shipping rate is $55 and invoice SS-INV-006 was billed at $75, a $20 difference. Please confirm the applicable rate card or issue a $20 credit.

**Customer update — SS-ORD-003**  
Subject: Delivery update for order SS-ORD-003  

Order SS-ORD-003 was promised for 28 Dec 2026 00:00 UTC, and Northstar recorded delivery on 30 Dec 2026 00:00 UTC (48 hours past the promised window). Carrier invoice SS-INV-003 shows $40 against a $40 contracted rate. We are reviewing the service miss with Northstar and will share the outcome once confirmed.
