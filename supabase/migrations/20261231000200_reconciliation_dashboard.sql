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
