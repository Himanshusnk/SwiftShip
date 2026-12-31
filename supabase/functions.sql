-- Read-only reporting for the explicitly synthetic public assignment dataset.
-- All financial exposure is calculated by PostgreSQL from normalized rows.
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
  'improvement_opportunities', coalesce((select jsonb_agg(jsonb_build_object('title', category, 'description', 'Prioritize records with the largest calculated exposure.', 'estimated_value', amount) order by amount desc) from exception_totals), '[]'::jsonb),
  'critical_exceptions', coalesce((select jsonb_agg(jsonb_build_object('exception_id', external_order_id || ':' || category, 'order_id', external_order_id, 'category', category, 'carrier', carrier, 'status', 'open', 'financial_impact', amount, 'created_at', occurred_at, 'record_details', record_details) order by amount desc) from critical), '[]'::jsonb),
  'as_of', now()
);
$function$;

-- SECURITY DEFINER is narrowly scoped to the synthetic demo tenant above.
revoke all on function public.overview_dashboard() from public;
grant execute on function public.overview_dashboard() to anon, authenticated;


-- Public read contract scoped to the explicitly synthetic SwiftShip Demo tenant.
-- Billing totals and variance are computed in PostgreSQL, never in the client.
create or replace function public.reconciliation_dashboard()
returns jsonb
language sql stable security definer
set search_path = pg_catalog, public
as $function$
with demo_tenant as (
  select id from public.tenants where name = 'SwiftShip Demo'
), invoice_totals as (
  select i.tenant_id, i.erp_order_id,
    count(*)::integer invoice_count,
    sum(i.billed_amount)::numeric billed_amount,
    min(i.currency_code) currency_code
  from public.invoices i
  join demo_tenant t on t.id = i.tenant_id
  group by i.tenant_id, i.erp_order_id
), order_rows as (
  select o.external_order_id, o.ordered_at, o.promised_delivery_at,
    o.customer_tier, o.currency_code, o.contracted_shipping_amount,
    coalesce(it.billed_amount, 0::numeric) billed_amount,
    coalesce(it.invoice_count, 0) invoice_count,
    coalesce(it.currency_code, o.currency_code) invoice_currency_code,
    coalesce(te.event_code, 'not_received') latest_status,
    te.occurred_at latest_event_at, c.name carrier,
    greatest(0::numeric, coalesce(it.billed_amount, 0::numeric) - o.contracted_shipping_amount) billing_variance
  from public.erp_orders o
  join demo_tenant t on t.id = o.tenant_id
  left join invoice_totals it on it.tenant_id = o.tenant_id and it.erp_order_id = o.id
  left join lateral (
    select e.event_code, e.occurred_at, e.carrier_id
    from public.tracking_events e
    where e.tenant_id = o.tenant_id and e.erp_order_id = o.id
    order by e.occurred_at desc, e.received_at desc limit 1
  ) te on true
  left join public.carriers c on c.tenant_id = o.tenant_id and c.id = te.carrier_id
)
select jsonb_build_object(
  'currency_code', coalesce((select min(currency_code) from order_rows), 'USD'),
  'order_count', (select count(*)::integer from order_rows),
  'tracking_linked_count', (select count(*)::integer from order_rows where latest_status <> 'not_received'),
  'tracking_event_count', (select count(*)::integer from public.tracking_events e join demo_tenant t on t.id = e.tenant_id),
  'invoice_count', coalesce((select sum(invoice_count)::integer from order_rows), 0),
  'unbilled_order_count', (select count(*)::integer from order_rows where invoice_count = 0),
  'billing_variance_count', (select count(*)::integer from order_rows where billing_variance > 0),
  'total_billed_amount', coalesce((select sum(billed_amount) from order_rows), 0),
  'total_billing_variance', coalesce((select sum(billing_variance) from order_rows), 0),
  'records', coalesce((select jsonb_agg(jsonb_build_object(
    'order_id', external_order_id, 'carrier', carrier, 'customer_tier', customer_tier,
    'status', latest_status, 'latest_event_at', latest_event_at, 'ordered_at', ordered_at,
    'promised_delivery_at', promised_delivery_at, 'currency_code', currency_code,
    'invoice_currency_code', invoice_currency_code, 'invoice_count', invoice_count,
    'contracted_shipping_amount', contracted_shipping_amount,
    'billed_amount', billed_amount, 'billing_variance', billing_variance
  ) order by external_order_id) from order_rows), '[]'::jsonb),
  'as_of', now()
);
$function$;

revoke all on function public.reconciliation_dashboard() from public;
grant execute on function public.reconciliation_dashboard() to anon, authenticated;
