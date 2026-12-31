# SwiftShip Control Center — Operations handover

**Prepared for:** SwiftShip VP of Operations

**Dataset:** synthetic assignment demonstration, anchored at 31 Dec 2026 00:00 UTC

**Status:** dashboard demo and reproducible SQL are in the repository; apply the SQL to the Supabase project before calling the hosted data live.

## What the demonstration shows

The repeatable sample contains 60 ERP orders, 240 carrier events, 60 invoices, and four quarantined source rows. It deliberately includes a repeated webhook ID, late and out-of-order events, mixed date and currency formats, and an orphan event. Re-running `supabase/seed_demo.sql` uses stable identities and does not add a second copy of the batch.

The reporting function calculates a sample exposure of **$2,200 USD**: $1,500 for late delivered orders, $500 for stalled shipments, and $200 for carrier overcharges. All 60 sample orders are past their promised window at the reporting date. These figures describe only the synthetic batch; they are not a forecast or a measured SwiftShip monthly loss.

Three examples from the sample:

| Order | Carrier | Evidence | Calculated exposure |
| --- | --- | --- | ---: |
| SS-ORD-003 | Northstar | promised 28 Dec 2026 00:00 UTC; delivered 30 Dec 2026 00:00 UTC; invoice SS-INV-003 billed $40 against $40 contracted | $50 SLA impact |
| SS-ORD-009 | Northstar | promised 28 Dec 2026 00:00 UTC; delivered 30 Dec 2026 00:00 UTC; invoice SS-INV-009 billed $40 against $40 contracted | $50 SLA impact |
| SS-ORD-012 | Northstar | no event after 28 Dec 2026 00:00 UTC; still in transit after 72 hours. Invoice SS-INV-012 billed $75 against $55 contracted | $50 stalled impact plus $20 billing overcharge |

The root cause for SS-ORD-003 and SS-ORD-009 is a late final delivery event after the promised window, with no sample invoice overcharge. SS-ORD-012 has no newer tracking event after its 72-hour-old in-transit scan, so Operations should ask Northstar to confirm the parcel's location. These are generated examples, not carrier-confirmed real-world causes.

For SS-ORD-006, invoice SS-INV-006 is $75 against a $55 contracted rate. The calculated overcharge is $20.

## Day 1 and next 30 days

**Day 1:** load the approved ERP, carrier, and invoice exports into a restricted staging area. Confirm the carrier/order mappings, contract rates, currency handling, and promise-time timezone with Finance and Operations. Run the sample migration, seed, and reporting function in a non-production Supabase project first. Review quarantined rows before any production write is enabled.

**Weeks 2–4:** SwiftShip IT supplies service credentials, approved source schedules, and least-privilege write access. Operations confirms exception ownership and dispute thresholds. Finance signs off on exchange-rate source and contract-rate effective dates. Then deploy authenticated ingestion, audit logging, and reviewed public aggregates; the browser publishable key must remain read-only.

## Runbook

**Carrier feed unavailable:** record the carrier and outage start time; preserve the last successful watermark; do not replay partial files as a new batch. Ask the carrier for a bounded time-window export. When service returns, replay with the original event IDs, check duplicate counts, then review the oldest open stalled shipments.

**Quarantine grows:** pause only the affected source batch, keep the raw payload and exact reason, group rows by reason code, and correct mappings at the source. Revalidate a small sample before replay. Never delete a row just to clear the queue; record the resolution and operator in the audit log.

## 30-day measures

- Reduce open SLA breaches and stalled shipments week over week.
- Recover carrier overcharges, measured from accepted credits against invoice IDs.
- Keep duplicate webhook inserts at zero and report quarantine volume and age by source.
- Track the share of invoices and orders reconciled with a known contract and currency.

## Customer messages for the sample

**Carrier dispute — Northstar**

Subject: Dispute of $20 overcharge on invoice SS-INV-006

Please review invoice SS-INV-006 for order SS-ORD-006. The sample contract rate is $55 and the invoice is $75, a $20 difference. Please confirm the applicable rate or issue a $20 credit. We have retained the invoice and order references for review.

**Customer update — SS-ORD-003**

Subject: Delivery update for SS-ORD-003

Order SS-ORD-003 was promised for 28 Dec 2026 at 00:00 UTC and the carrier recorded delivery on 30 Dec 2026 at 00:00 UTC, 48 hours after the promise. The sample records show a $40 carrier charge against a $40 contracted amount. We are reviewing the service miss with Northstar and will share the outcome when the carrier responds.

## Known limits and ownership

The assignment records are synthetic. The live Supabase project currently denies anonymous table access, and this repository’s SQL has not been applied there. Do not treat the local fallback or sample figures as live customer reporting. Before a production launch, SwiftShip IT must apply the migration, seed, and `overview_dashboard()` function; review the public response and grants; configure ingestion credentials outside Flutter; and supply monitoring, backup, support, and rollback owners. The dashboard is public and does not require a viewer login.
