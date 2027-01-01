-- Stretch demo workflows scoped strictly to the synthetic 'SwiftShip Demo' tenant.
-- All RPCs pin search_path, validate inputs, preserve RLS default-deny on base
-- tables, and record every operator action in public.audit_logs.

-- 1. Update overview_dashboard() to reflect persisted exception statuses from
--    public.exceptions (approved dispute / resolved / escalated).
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
), persisted_status as (
  select e.details->>'exception_key' as exception_key, e.status
  from public.exceptions e
  join demo_tenant t on t.id = e.tenant_id
  where e.details ? 'exception_key'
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
  select coalesce(carrier, 'Unassigned') label, sum(amount) amount from exposure_rows group by carrier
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
        'quarantine_id', q.id,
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
  'critical_exceptions', coalesce((
    select jsonb_agg(
      jsonb_build_object(
        'exception_id', c.external_order_id || ':' || c.category,
        'order_id', c.external_order_id,
        'category', c.category,
        'carrier', c.carrier,
        'status', coalesce(ps.status, 'open'),
        'financial_impact', c.amount,
        'created_at', c.occurred_at,
        'record_details', c.record_details
      ) order by c.amount desc, c.external_order_id
    )
    from critical c
    left join persisted_status ps on ps.exception_key = c.external_order_id || ':' || c.category
  ), '[]'::jsonb),
  'as_of', now()
);
$function$;

revoke all on function public.overview_dashboard() from public;
grant execute on function public.overview_dashboard() to anon, authenticated;

-- 2. Record exception action (approve_dispute, mark_resolved, escalate) and
--    write an append-only audit log entry.
create or replace function public.record_exception_action(
  p_exception_key text,
  p_order_id text,
  p_category text,
  p_action text,
  p_note text default null
)
returns jsonb
language plpgsql security definer
set search_path = pg_catalog, public
as $function$
declare
  v_tenant uuid;
  v_order_uuid uuid;
  v_invoice_uuid uuid;
  v_status text;
  v_exception_id uuid;
  v_now timestamptz := now();
begin
  if p_action not in ('approve_dispute', 'mark_resolved', 'escalate') then
    raise exception 'Unsupported exception action: %', p_action;
  end if;

  select id into v_tenant from public.tenants where name = 'SwiftShip Demo';
  if v_tenant is null then
    raise exception 'SwiftShip Demo tenant not found';
  end if;

  v_status := case p_action
    when 'mark_resolved' then 'resolved'
    else 'in_review'
  end;

  select id into v_order_uuid
  from public.erp_orders
  where tenant_id = v_tenant and external_order_id = p_order_id
  limit 1;

  if v_order_uuid is not null then
    select id into v_invoice_uuid
    from public.invoices
    where tenant_id = v_tenant and erp_order_id = v_order_uuid
    limit 1;
  end if;

  if v_order_uuid is not null or v_invoice_uuid is not null then
    select id into v_exception_id
    from public.exceptions
    where tenant_id = v_tenant and details->>'exception_key' = p_exception_key
    limit 1;

    if v_exception_id is null then
      insert into public.exceptions(
        tenant_id, erp_order_id, invoice_id, category, status,
        detected_at, resolved_at, details, updated_at
      ) values (
        v_tenant, v_order_uuid, v_invoice_uuid, coalesce(nullif(trim(p_category), ''), 'Exception'),
        v_status, v_now,
        case when v_status = 'resolved' then v_now else null end,
        jsonb_build_object(
          'exception_key', p_exception_key,
          'last_action', p_action,
          'note', nullif(trim(coalesce(p_note, '')), '')
        ),
        v_now
      )
      returning id into v_exception_id;
    else
      update public.exceptions
      set status = v_status,
          resolved_at = case when v_status = 'resolved' then v_now else null end,
          details = details || jsonb_build_object(
            'exception_key', p_exception_key,
            'last_action', p_action,
            'note', nullif(trim(coalesce(p_note, '')), '')
          ),
          updated_at = v_now
      where id = v_exception_id;
    end if;
  end if;

  insert into public.audit_logs(
    tenant_id, actor_reference, action, entity_type, entity_id, occurred_at, metadata
  ) values (
    v_tenant,
    'demo-operator',
    p_action,
    'exception',
    v_exception_id,
    v_now,
    jsonb_build_object(
      'exception_key', p_exception_key,
      'order_id', p_order_id,
      'category', p_category,
      'new_status', v_status,
      'note', nullif(trim(coalesce(p_note, '')), '')
    )
  );

  return jsonb_build_object(
    'ok', true,
    'exception_key', p_exception_key,
    'action', p_action,
    'status', v_status,
    'occurred_at', v_now
  );
end;
$function$;

revoke all on function public.record_exception_action(text, text, text, text, text) from public;
grant execute on function public.record_exception_action(text, text, text, text, text) to anon, authenticated;

-- 3. Read-only audit log feed scoped strictly to SwiftShip Demo.
create or replace function public.list_audit_logs()
returns jsonb
language sql stable security definer
set search_path = pg_catalog, public
as $function$
with demo_tenant as (
  select id from public.tenants where name = 'SwiftShip Demo'
)
select coalesce(
  jsonb_agg(
    jsonb_build_object(
      'id', a.id,
      'actor_reference', coalesce(a.actor_reference, 'system'),
      'action', a.action,
      'entity_type', a.entity_type,
      'entity_id', a.entity_id,
      'occurred_at', a.occurred_at,
      'metadata', a.metadata
    ) order by a.occurred_at desc
  ),
  '[]'::jsonb
)
from (
  select l.*
  from public.audit_logs l
  join demo_tenant t on t.id = l.tenant_id
  order by l.occurred_at desc
  limit 100
) a;
$function$;

revoke all on function public.list_audit_logs() from public;
grant execute on function public.list_audit_logs() to anon, authenticated;

-- 4. Quarantine list with raw JSON payload for Edit & Replay.
create or replace function public.list_quarantine_records()
returns jsonb
language sql stable security definer
set search_path = pg_catalog, public
as $function$
with demo_tenant as (
  select id from public.tenants where name = 'SwiftShip Demo'
)
select coalesce(
  jsonb_agg(
    jsonb_build_object(
      'id', q.id,
      'raw_ingestion_record_id', q.raw_ingestion_record_id,
      'source_record_key', coalesce(r.source_record_key, 'QUARANTINE-' || q.id::text),
      'source_system', q.source_system,
      'reason_code', q.reason_code,
      'reason_detail', q.reason_detail,
      'resolution_status', q.resolution_status,
      'resolved_at', q.resolved_at,
      'created_at', q.created_at,
      'payload', coalesce(r.payload, '{}'::jsonb)
    ) order by (q.resolution_status = 'open') desc, q.created_at desc
  ),
  '[]'::jsonb
)
from public.quarantine_records q
join demo_tenant t on t.id = q.tenant_id
left join public.raw_ingestion_records r on r.id = q.raw_ingestion_record_id;
$function$;

revoke all on function public.list_quarantine_records() from public;
grant execute on function public.list_quarantine_records() to anon, authenticated;

-- 5. Edit & replay a quarantined record safely into the normalized pipeline.
create or replace function public.replay_quarantine_record(
  p_quarantine_id uuid,
  p_payload jsonb
)
returns jsonb
language plpgsql security definer
set search_path = pg_catalog, public
as $function$
declare
  v_tenant uuid;
  v_q record;
  v_carrier uuid;
  v_order uuid;
  v_order_key text;
  v_promised_raw text;
  v_promised timestamptz;
  v_currency_raw text;
  v_currency text;
  v_amount_raw text;
  v_amount numeric;
  v_event_id text;
  v_invoice_id text;
  v_entity_id uuid;
  v_now timestamptz := now();
begin
  if jsonb_typeof(p_payload) <> 'object' then
    return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'invalid_payload',
      'message', 'Payload must be a JSON object.');
  end if;

  select id into v_tenant from public.tenants where name = 'SwiftShip Demo';
  select * into v_q from public.quarantine_records where id = p_quarantine_id and tenant_id = v_tenant;
  if not found then
    return jsonb_build_object('ok', false, 'status', 'missing', 'reason_code', 'not_found',
      'message', 'Quarantine record not found in SwiftShip Demo.');
  end if;

  update public.raw_ingestion_records
  set payload = p_payload
  where id = v_q.raw_ingestion_record_id and tenant_id = v_tenant;

  -- Support renamed column order_ref -> order_id across all source systems.
  v_order_key := nullif(trim(coalesce(p_payload->>'order_id', p_payload->>'order_ref', '')), '');

  if v_q.source_system = 'erp_orders' then
    if v_order_key is null then
      update public.quarantine_records
      set reason_code = 'missing_order_id',
          reason_detail = 'Provide order_id (or renamed alias order_ref).'
      where id = v_q.id;
      insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, entity_id, metadata)
      values (v_tenant, 'demo-operator', 'replay_quarantine_failed', 'quarantine', v_q.id,
        jsonb_build_object('reason_code', 'missing_order_id'));
      return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'missing_order_id',
        'message', 'Still quarantined: provide order_id (or order_ref).');
    end if;

    -- Parse promised_at (ISO-8601 or DD/MM/YYYY) if present.
    v_promised_raw := nullif(trim(coalesce(p_payload->>'promised_at', '')), '');
    if v_promised_raw is not null then
      begin
        if v_promised_raw ~ '^\d{2}/\d{2}/\d{4}$' then
          v_promised := to_timestamp(v_promised_raw, 'DD/MM/YYYY');
        else
          v_promised := v_promised_raw::timestamptz;
        end if;
      exception when others then
        update public.quarantine_records
        set reason_code = 'invalid_date',
            reason_detail = 'Use ISO-8601 (e.g. 2026-12-31T00:00:00Z) or DD/MM/YYYY.'
        where id = v_q.id;
        insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, entity_id, metadata)
        values (v_tenant, 'demo-operator', 'replay_quarantine_failed', 'quarantine', v_q.id,
          jsonb_build_object('reason_code', 'invalid_date', 'value', v_promised_raw));
        return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'invalid_date',
          'message', 'Still quarantined: invalid promised_at date.');
      end;
    else
      v_promised := '2026-12-28 00:00:00+00'::timestamptz;
    end if;

    -- Validate ISO currency and numeric amount if provided.
    v_currency_raw := upper(trim(coalesce(p_payload->>'currency', p_payload->>'currency_code', 'USD')));
    if v_currency_raw !~ '^[A-Z]{3}$' then
      update public.quarantine_records
      set reason_code = 'invalid_currency',
          reason_detail = 'Currency must be a 3-letter ISO code such as USD.'
      where id = v_q.id;
      insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, entity_id, metadata)
      values (v_tenant, 'demo-operator', 'replay_quarantine_failed', 'quarantine', v_q.id,
        jsonb_build_object('reason_code', 'invalid_currency', 'value', v_currency_raw));
      return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'invalid_currency',
        'message', 'Still quarantined: currency must be a 3-letter ISO code (e.g. USD).');
    end if;
    v_currency := v_currency_raw;

    v_amount_raw := nullif(replace(replace(trim(coalesce(p_payload->>'amount', p_payload->>'contracted_amount', '')), ',', ''), '$', ''), '');
    if v_amount_raw is not null then
      begin
        v_amount := v_amount_raw::numeric;
        if v_amount < 0 then
          raise exception 'negative amount';
        end if;
      exception when others then
        update public.quarantine_records
        set reason_code = 'invalid_amount',
            reason_detail = 'Amount must be a non-negative decimal number.'
        where id = v_q.id;
        insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, entity_id, metadata)
        values (v_tenant, 'demo-operator', 'replay_quarantine_failed', 'quarantine', v_q.id,
          jsonb_build_object('reason_code', 'invalid_amount', 'value', v_amount_raw));
        return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'invalid_amount',
          'message', 'Still quarantined: amount must be a valid non-negative number.');
      end;
    else
      v_amount := 40;
    end if;

    insert into public.erp_orders(
      tenant_id, external_order_id, ordered_at, promised_delivery_at,
      customer_tier, currency_code, contracted_shipping_amount, updated_at
    ) values (
      v_tenant, v_order_key, least(v_promised - interval '2 days', v_now), v_promised,
      'Standard', v_currency, v_amount, v_now
    )
    on conflict (tenant_id, external_order_id) do update set
      promised_delivery_at = excluded.promised_delivery_at,
      currency_code = excluded.currency_code,
      contracted_shipping_amount = excluded.contracted_shipping_amount,
      updated_at = v_now
    returning id into v_entity_id;

  elsif v_q.source_system = 'carrier_tracking' then
    v_event_id := nullif(trim(coalesce(p_payload->>'event_id', '')), '');
    if v_order_key is null or v_event_id is null then
      update public.quarantine_records
      set reason_code = 'missing_tracking_fields',
          reason_detail = 'Provide both event_id and order_id.'
      where id = v_q.id;
      insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, entity_id, metadata)
      values (v_tenant, 'demo-operator', 'replay_quarantine_failed', 'quarantine', v_q.id,
        jsonb_build_object('reason_code', 'missing_tracking_fields'));
      return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'missing_tracking_fields',
        'message', 'Still quarantined: provide both event_id and an existing order_id.');
    end if;

    select id into v_order from public.erp_orders
    where tenant_id = v_tenant and external_order_id = v_order_key limit 1;
    if v_order is null then
      update public.quarantine_records
      set reason_code = 'orphan_order',
          reason_detail = 'No ERP order matches ' || v_order_key || '.'
      where id = v_q.id;
      insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, entity_id, metadata)
      values (v_tenant, 'demo-operator', 'replay_quarantine_failed', 'quarantine', v_q.id,
        jsonb_build_object('reason_code', 'orphan_order', 'order_id', v_order_key));
      return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'orphan_order',
        'message', 'Still quarantined: no ERP order matches ' || v_order_key || '.');
    end if;

    select id into v_carrier from public.carriers
    where tenant_id = v_tenant order by name limit 1;

    insert into public.tracking_events(
      tenant_id, erp_order_id, carrier_id, external_event_id,
      event_code, event_description, occurred_at, source_payload
    ) values (
      v_tenant, v_order, v_carrier, v_event_id,
      coalesce(nullif(trim(p_payload->>'event_code'), ''), 'in_transit'),
      'Replayed from quarantine queue', v_now, p_payload
    )
    on conflict (tenant_id, carrier_id, external_event_id) do nothing
    returning id into v_entity_id;

    v_entity_id := coalesce(v_entity_id, v_order);

  else
    -- carrier_billing
    v_invoice_id := nullif(trim(coalesce(p_payload->>'invoice_id', '')), '');
    v_currency_raw := upper(trim(coalesce(p_payload->>'currency', p_payload->>'currency_code', 'USD')));
    v_amount_raw := nullif(replace(replace(trim(coalesce(p_payload->>'billed_amount', p_payload->>'amount', '')), ',', ''), '$', ''), '');

    if v_order_key is null or v_invoice_id is null then
      update public.quarantine_records
      set reason_code = 'missing_invoice_fields',
          reason_detail = 'Provide both invoice_id and order_id.'
      where id = v_q.id;
      insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, entity_id, metadata)
      values (v_tenant, 'demo-operator', 'replay_quarantine_failed', 'quarantine', v_q.id,
        jsonb_build_object('reason_code', 'missing_invoice_fields'));
      return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'missing_invoice_fields',
        'message', 'Still quarantined: provide both invoice_id and order_id.');
    end if;

    if v_currency_raw !~ '^[A-Z]{3}$' then
      update public.quarantine_records
      set reason_code = 'invalid_currency',
          reason_detail = 'Currency must be a 3-letter ISO code such as USD.'
      where id = v_q.id;
      insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, entity_id, metadata)
      values (v_tenant, 'demo-operator', 'replay_quarantine_failed', 'quarantine', v_q.id,
        jsonb_build_object('reason_code', 'invalid_currency', 'value', v_currency_raw));
      return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'invalid_currency',
        'message', 'Still quarantined: currency must be a 3-letter ISO code (e.g. USD).');
    end if;

    begin
      v_amount := coalesce(v_amount_raw, '40')::numeric;
      if v_amount < 0 then raise exception 'negative'; end if;
    exception when others then
      update public.quarantine_records
      set reason_code = 'invalid_amount',
          reason_detail = 'Invoice amount must be a valid non-negative decimal.'
      where id = v_q.id;
      insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, entity_id, metadata)
      values (v_tenant, 'demo-operator', 'replay_quarantine_failed', 'quarantine', v_q.id,
        jsonb_build_object('reason_code', 'invalid_amount', 'value', v_amount_raw));
      return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'invalid_amount',
        'message', 'Still quarantined: invoice amount must be a valid non-negative number.');
    end;

    select id into v_order from public.erp_orders
    where tenant_id = v_tenant and external_order_id = v_order_key limit 1;
    if v_order is null then
      update public.quarantine_records
      set reason_code = 'orphan_order',
          reason_detail = 'No ERP order matches ' || v_order_key || '.'
      where id = v_q.id;
      return jsonb_build_object('ok', false, 'status', 'open', 'reason_code', 'orphan_order',
        'message', 'Still quarantined: no ERP order matches ' || v_order_key || '.');
    end if;

    select id into v_carrier from public.carriers
    where tenant_id = v_tenant order by name limit 1;

    insert into public.invoices(
      tenant_id, erp_order_id, carrier_id, external_invoice_id,
      invoice_line_reference, currency_code, billed_amount, invoiced_at, updated_at
    ) values (
      v_tenant, v_order, v_carrier, v_invoice_id,
      'replayed-line-1', v_currency_raw, v_amount, v_now, v_now
    )
    on conflict do nothing
    returning id into v_entity_id;

    v_entity_id := coalesce(v_entity_id, v_order);
  end if;

  update public.raw_ingestion_records
  set processing_status = 'normalized',
      normalized_entity = v_q.source_system,
      normalized_record_id = v_entity_id,
      processed_at = v_now
  where id = v_q.raw_ingestion_record_id and tenant_id = v_tenant;

  update public.quarantine_records
  set resolution_status = 'resolved',
      resolved_at = v_now
  where id = v_q.id and tenant_id = v_tenant;

  insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, entity_id, occurred_at, metadata)
  values (
    v_tenant, 'demo-operator', 'replay_quarantine_resolved', 'quarantine', v_q.id, v_now,
    jsonb_build_object('source_system', v_q.source_system, 'order_id', v_order_key, 'normalized_record_id', v_entity_id)
  );

  return jsonb_build_object(
    'ok', true,
    'status', 'resolved',
    'entity_id', v_entity_id,
    'message', 'Record replayed and normalized into ' || v_q.source_system || ' successfully.'
  );
end;
$function$;

revoke all on function public.replay_quarantine_record(uuid, jsonb) from public;
grant execute on function public.replay_quarantine_record(uuid, jsonb) to anon, authenticated;

-- 6. Simulate dirty feed: injects a renamed-column ERP order (order_ref),
--    a duplicate webhook (deduped safely), a malformed billing row, and an
--    orphan tracking webhook (both quarantined safely).
create or replace function public.simulate_dirty_feed()
returns jsonb
language plpgsql security definer
set search_path = pg_catalog, public
as $function$
declare
  v_tenant uuid;
  v_carrier uuid;
  v_order uuid;
  v_raw uuid;
  v_tag text := to_char(now() at time zone 'UTC', 'HH24MISSMS');
  v_batch_key text := 'sim-batch-' || v_tag;
  v_sim_order_id text := 'SS-SIM-' || v_tag;
  v_dup_count integer := 0;
  v_now timestamptz := now();
begin
  select id into v_tenant from public.tenants where name = 'SwiftShip Demo';
  select id into v_carrier from public.carriers where tenant_id = v_tenant order by name limit 1;

  -- (1) Renamed ERP column: order_ref -> external_order_id
  insert into public.raw_ingestion_records(
    tenant_id, source_system, source_record_key, idempotency_key, row_number,
    payload, processing_status, normalized_entity, processed_at
  ) values (
    v_tenant, 'erp_orders', v_sim_order_id, v_batch_key, 1,
    jsonb_build_object(
      'order_ref', v_sim_order_id,
      'schema_note', 'Renamed column order_ref mapped to external_order_id',
      'promised_at', (v_now - interval '2 days'),
      'currency_code', 'USD',
      'contracted_amount', '48.00'
    ),
    'normalized', 'erp_orders', v_now
  );

  insert into public.erp_orders(
    tenant_id, external_order_id, customer_reference, ordered_at,
    promised_delivery_at, destination_region, customer_tier,
    currency_code, declared_amount, contracted_shipping_amount, source_updated_at
  ) values (
    v_tenant, v_sim_order_id, 'SIM-CUSTOMER-' || v_tag,
    v_now - interval '6 days', v_now - interval '2 days', 'West',
    'Enterprise', 'USD', 180, 48, v_now
  )
  on conflict (tenant_id, external_order_id) do nothing
  returning id into v_order;

  -- Add matching tracking scan & overcharged invoice so live exposure updates cleanly.
  if v_order is not null then
    insert into public.tracking_events(
      tenant_id, erp_order_id, carrier_id, external_event_id, tracking_number,
      event_code, event_description, occurred_at, source_payload
    ) values (
      v_tenant, v_order, v_carrier, 'SS-SIM-EVT-' || v_tag, 'SIM-TRK-' || v_tag,
      'in_transit', 'Simulated stalled scan', v_now - interval '56 hours',
      jsonb_build_object('batch', v_batch_key, 'simulated', true)
    ) on conflict (tenant_id, carrier_id, external_event_id) do nothing;

    insert into public.invoices(
      tenant_id, erp_order_id, carrier_id, external_invoice_id,
      invoice_line_reference, currency_code, billed_amount, invoiced_at
    ) values (
      v_tenant, v_order, v_carrier, 'SS-SIM-INV-' || v_tag, 'line-1',
      'USD', 68.00, v_now - interval '1 day'
    ) on conflict do nothing;
  end if;

  -- (2) Duplicate webhook replay (existing SS-EVT-001-2 -> safely ignored)
  insert into public.tracking_events(
    tenant_id, erp_order_id, carrier_id, external_event_id, tracking_number,
    event_code, occurred_at, source_payload
  )
  select v_tenant, te.erp_order_id, te.carrier_id, te.external_event_id, te.tracking_number,
         te.event_code, te.occurred_at, jsonb_build_object('duplicate_sim', true, 'batch', v_batch_key)
  from public.tracking_events te
  where te.tenant_id = v_tenant and te.external_event_id = 'SS-EVT-001-2'
  limit 1
  on conflict (tenant_id, carrier_id, external_event_id) do nothing;
  get diagnostics v_dup_count = row_count;

  -- (3) Malformed billing row -> quarantined
  insert into public.raw_ingestion_records(
    tenant_id, source_system, source_record_key, idempotency_key, row_number,
    payload, processing_status
  ) values (
    v_tenant, 'carrier_billing', 'SIM-BAD-BILL-' || v_tag, v_batch_key, 2,
    jsonb_build_object(
      'invoice_id', 'SIM-INV-ERR-' || v_tag,
      'order_id', v_sim_order_id,
      'currency', '$USD',
      'billed_amount', 'invalid'
    ),
    'quarantined'
  ) returning id into v_raw;

  insert into public.quarantine_records(
    tenant_id, raw_ingestion_record_id, source_system, reason_code, reason_detail
  ) values (
    v_tenant, v_raw, 'carrier_billing', 'invalid_currency',
    'Simulated messy batch: currency "$USD" and amount "invalid" require cleanup before replay.'
  );

  -- (4) Orphan tracking webhook -> quarantined
  insert into public.raw_ingestion_records(
    tenant_id, source_system, source_record_key, idempotency_key, row_number,
    payload, processing_status
  ) values (
    v_tenant, 'carrier_tracking', 'SIM-ORPHAN-' || v_tag, v_batch_key, 3,
    jsonb_build_object(
      'event_id', 'SIM-ORPHAN-EVT-' || v_tag,
      'order_id', 'NO-SUCH-SIM-ORDER',
      'event_code', 'delayed'
    ),
    'quarantined'
  ) returning id into v_raw;

  insert into public.quarantine_records(
    tenant_id, raw_ingestion_record_id, source_system, reason_code, reason_detail
  ) values (
    v_tenant, v_raw, 'carrier_tracking', 'orphan_order',
    'Simulated messy batch: no ERP order matches NO-SUCH-SIM-ORDER.'
  );

  insert into public.audit_logs(tenant_id, actor_reference, action, entity_type, metadata)
  values (
    v_tenant, 'demo-operator', 'simulate_dirty_feed', 'batch',
    jsonb_build_object(
      'batch_key', v_batch_key,
      'renamed_column_order', v_sim_order_id,
      'renamed_column_mapping', 'order_ref -> external_order_id',
      'duplicate_webhooks_dropped', case when v_dup_count = 0 then 1 else 0 end,
      'quarantined_rows', 2
    )
  );

  return jsonb_build_object(
    'ok', true,
    'batch_key', v_batch_key,
    'normalized_order_id', v_sim_order_id,
    'renamed_column', 'order_ref -> external_order_id',
    'duplicates_ignored', case when v_dup_count = 0 then 1 else 0 end,
    'quarantined_count', 2
  );
end;
$function$;

revoke all on function public.simulate_dirty_feed() from public;
grant execute on function public.simulate_dirty_feed() to anon, authenticated;
