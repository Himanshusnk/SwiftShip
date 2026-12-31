-- Architecture phase: no reconciliation or financial business functions yet.
-- Future functions must be SECURITY INVOKER by default, validate tenant scope,
-- and calculate all SLA/billing/exposure values in PostgreSQL.
-- Any SECURITY DEFINER function needs a fixed safe search_path and explicit grants.

-- Client contract reserved by OverviewRepository:
--   overview_dashboard() returns one jsonb document with the following keys:
--   currency_code, total_financial_exposure, sla_breach_rate,
--   billing_overcharges, quarantined_records, exposure_by_exception_type,
--   carrier_exposure, sla_by_customer_tier, improvement_opportunities,
--   critical_exceptions, as_of.
-- Arrays and financial values must be computed from approved persisted data by
-- PostgreSQL. This comment is a contract only; the function is not deployed.

-- Future mutation contracts must be added only after their authorization and
-- idempotency behavior is defined. No public ingestion or audit mutation exists.
