-- Follow-up migration: improve ranked opportunity descriptions in
-- overview_dashboard() and document role-based RLS pattern for operator auth.
-- Safe to run multiple times (idempotent CREATE OR REPLACE).
-- Does not alter or recreate any existing tables or demo data.

create or replace function public.overview_dashboard()
returns jsonb
language sql stable security definer
set search_path = pg_catalog, public
as $function$
with demo_tenant as (
  select id from public.tenants where name = 'SwiftShip Demo'
), orders as (
  select o.id, o.external_order_id, o.customer_tier, o.promised_delivery_at,
    o.contracted_shipping_amount, c.name carrier, e.event_code latest_status,
    e.occurred_at latest_event_at
  from public.erp_orders o
  join demo_tenant t on t.id = o.tenant_id
  left join lateral (
    select te.carrier_id, te.event_code, te.occurred_at
    from public.tracking_events te
    where te.tenant_id = o.tenant_id and te.erp_order_id = o.id
    order by te.occurred_at desc, te.received_at desc limit 1
  ) e on true
  left join public.carriers c on c.id = e.carrier_id and c.tenant_id = o.tenant_id
), order_risk as (
  select o.*,
    (o.latest_status = 'delivered' and o.latest_event_at > o.promised_delivery_at)
      or (o.latest_status is distinct from 'delivered' and o.promised_delivery_at < now()) as sla_breach,
    case when o.latest_status = 'delivered' and o.latest_event_at > o.promised_delivery_at
      then case when o.customer_tier = 'Enterprise' then 50::numeric else 25::numeric end
      else 0::numeric end as sla_impact
  from orders o
), bills as (
  select o.id, o.external_order_id, o.carrier, o.customer_tier,
    o.promised_delivery_at, o.contracted_shipping_amount, o.latest_status,
    o.latest_event_at, i.external_invoice_id, i.billed_amount, i.invoiced_at,
    greatest(0::numeric, i.billed_amount - o.contracted_shipping_amount) impact
  from order_risk o join public.invoices i on i.erp_order_id = o.id
  join demo_tenant t on t.id = i.tenant_id
), exposure_rows as (
  select 'SLA breach'::text category, carrier, sla_impact amount from order_risk where sla_impact > 0
  union all select 'Billing overcharge', carrier, impact from bills where impact > 0
  union all select 'Stalled shipment', carrier,
    case when customer_tier = 'Enterprise' then 50::numeric else 25::numeric end
    from order_risk where latest_status is distinct from 'delivered'
      and latest_event_at < now() - interval '48 hours'
), exception_totals as (
  select category, sum(amount) amount from exposure_rows group by category
  union all
  select 'Orphan or conflict', 0::numeric
    where exists (
      select 1 from public.quarantine_records q
      join demo_tenant t on t.id = q.tenant_id
      where q.resolution_status = 'open'
    )
), carrier_totals as (
  select carrier label, sum(amount) amount from exposure_rows group by carrier
), tier_totals as (
  select customer_tier label,
    round(100.0 * count(*) filter (where sla_breach) / nullif(count(*), 0), 1) rate
  from order_risk group by customer_tier
), critical as (
  select external_order_id, category, carrier, occurred_at, amount, record_details from (
    select r.external_order_id, 'SLA breach'::text category, r.carrier,
      r.latest_event_at occurred_at, r.sla_impact amount,
      jsonb_build_object(
        'erp', jsonb_build_object('order_id', r.external_order_id, 'customer_tier', r.customer_tier,
          'promised_delivery_at', r.promised_delivery_at, 'contracted_shipping_amount', r.contracted_shipping_amount),
        'tracking', jsonb_build_object('carrier', r.carrier, 'latest_status', r.latest_status,
          'latest_event_at', r.latest_event_at),
        'invoice', jsonb_build_object('invoice_id', b.external_invoice_id, 'currency_code', 'USD',
          'billed_amount', b.billed_amount)
      ) record_details
    from order_risk r join bills b on b.id = r.id where r.sla_impact > 0
    union all
    select b.external_order_id, 'Billing overcharge', b.carrier, b.invoiced_at, b.impact,
      jsonb_build_object(
        'erp', jsonb_build_object('order_id', b.external_order_id, 'customer_tier', b.customer_tier,
          'promised_delivery_at', b.promised_delivery_at, 'contracted_shipping_amount', b.contracted_shipping_amount),
        'tracking', jsonb_build_object('carrier', b.carrier, 'latest_status', b.latest_status,
          'latest_event_at', b.latest_event_at),
        'invoice', jsonb_build_object('invoice_id', b.external_invoice_id, 'currency_code', 'USD',
          'contracted_amount', b.contracted_shipping_amount, 'billed_amount', b.billed_amount)
      )
    from bills b where b.impact > 0
    union all
    select r.external_order_id, 'Stalled shipment', r.carrier, r.latest_event_at,
      case when r.customer_tier = 'Enterprise' then 50::numeric else 25::numeric end,
      jsonb_build_object(
        'erp', jsonb_build_object('order_id', r.external_order_id, 'customer_tier', r.customer_tier,
          'promised_delivery_at', r.promised_delivery_at, 'contracted_shipping_amount', r.contracted_shipping_amount),
        'tracking', jsonb_build_object('carrier', r.carrier, 'latest_status', r.latest_status,
          'latest_event_at', r.latest_event_at),
        'invoice', jsonb_build_object('invoice_id', b.external_invoice_id, 'currency_code', 'USD',
          'billed_amount', b.billed_amount)
      )
    from order_risk r join bills b on b.id = r.id
    where r.latest_status is distinct from 'delivered'
      and r.latest_event_at < now() - interval '48 hours'
    union all
    select coalesce(r.source_record_key, 'QUARANTINE-' || q.id::text),
      'Orphan or conflict', null::text, q.created_at, 0::numeric,
      jsonb_build_object('source_record', jsonb_build_object(
        'source_system', q.source_system,
        'reason_code', q.reason_code,
        'reason_detail', q.reason_detail,
        'payload', r.payload
      ))
    from public.quarantine_records q
    join public.raw_ingestion_records r on r.id = q.raw_ingestion_record_id
    join demo_tenant t on t.id = q.tenant_id
    where q.resolution_status = 'open'
  ) x order by amount desc, external_order_id
)
select jsonb_build_object(
  'currency_code', 'USD',
  'total_financial_exposure', coalesce((select sum(amount) from exposure_rows), 0),
  'sla_breach_rate', coalesce((select round(100.0 * count(*) filter (where sla_breach) / nullif(count(*), 0), 1) from order_risk), 0),
  'billing_overcharges', coalesce((select sum(impact) from bills), 0),
  'quarantined_records', coalesce((select count(*)::integer from public.quarantine_records q join demo_tenant t on t.id = q.tenant_id where q.resolution_status = 'open'), 0),
  'exposure_by_exception_type', coalesce((select jsonb_agg(jsonb_build_object('label', category, 'amount', amount) order by amount desc) from exception_totals), '[]'::jsonb),
  'carrier_exposure', coalesce((select jsonb_agg(jsonb_build_object('label', label, 'amount', amount) order by amount desc) from carrier_totals), '[]'::jsonb),
  'sla_by_customer_tier', coalesce((select jsonb_agg(jsonb_build_object('label', label, 'sla_breach_rate', rate) order by label) from tier_totals), '[]'::jsonb),
  'improvement_opportunities', coalesce((
    select jsonb_agg(
      jsonb_build_object(
        'title', case category
          when 'SLA breach' then 'Reduce late delivery exposure'
          when 'Stalled shipment' then 'Escalate stalled shipments (>48h)'
          when 'Billing overcharge' then 'Recover carrier billing overcharges'
          else 'Resolve quarantined source records'
        end,
        'description', case category
          when 'SLA breach' then 'Prioritize late delivered Enterprise shipments and tighten carrier promise windows.'
          when 'Stalled shipment' then 'Investigate shipments with no tracking scan for more than 48 hours.'
          when 'Billing overcharge' then 'Dispute invoices billed above the contracted shipping rate.'
          else 'Fix malformed dates, currencies, orphan events, and duplicate invoices.'
        end,
        'estimated_value', amount
      ) order by amount desc
    )
    from exception_totals
    where amount > 0
  ), '[]'::jsonb),
  'critical_exceptions', coalesce((select jsonb_agg(jsonb_build_object('exception_id', external_order_id || ':' || category, 'order_id', external_order_id, 'category', category, 'carrier', carrier, 'status', 'open', 'financial_impact', amount, 'created_at', occurred_at, 'record_details', record_details) order by amount desc) from critical), '[]'::jsonb),
  'as_of', now()
);
$function$;

revoke all on function public.overview_dashboard() from public;
grant execute on function public.overview_dashboard() to anon, authenticated;

-- Cover foreign key exceptions_tenant_id_invoice_id_fkey flagged by performance advisor.
create index if not exists exceptions_invoice_idx
  on public.exceptions (tenant_id, invoice_id)
  where invoice_id is not null;

-- Note on operator Auth / RLS for future production write tables:
-- Base operational tables remain default-deny (RLS enabled, revoked from anon/authenticated).
-- When adding tenant-scoped operator policies, always use:
--   TO authenticated
--   USING ( tenant_id = ((select auth.jwt()) -> 'app_metadata' ->> 'tenant_id')::uuid )
-- Never use user_metadata or deprecated auth.role() in RLS policies.
