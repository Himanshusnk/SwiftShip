-- Deterministic, safe-to-rerun assignment dataset. All identifiers and values
-- are synthetic. Run after the initial schema migration.
do $seed$
declare
  v_tenant uuid;
  v_carrier uuid;
  v_order uuid;
  v_raw uuid;
  v_i integer;
  v_step integer;
  v_event text;
  v_code text;
  v_when timestamptz;
  v_tier text;
  v_rate numeric;
  v_anchor timestamptz := '2026-12-31 00:00:00+00';
begin
  insert into public.tenants(name) values ('SwiftShip Demo')
  on conflict (name) do update set name = excluded.name
  returning id into v_tenant;

  insert into public.carriers(tenant_id, external_carrier_id, name) values
    (v_tenant, 'DEMO-NORTH', 'Northstar'),
    (v_tenant, 'DEMO-PACIFIC', 'Pacific Freight'),
    (v_tenant, 'DEMO-METRO', 'MetroShip')
  on conflict (tenant_id, external_carrier_id) do update set name = excluded.name;

  for v_i in 1..60 loop
    v_tier := case when v_i % 3 = 0 then 'Enterprise' else 'Standard' end;
    v_rate := case when v_i % 10 = 0 then 62.50 when v_i % 6 = 0 then 55 else 40 end;
    select id into v_carrier from public.carriers
      where tenant_id = v_tenant
        and external_carrier_id = case v_i % 3
          when 0 then 'DEMO-NORTH' when 1 then 'DEMO-PACIFIC' else 'DEMO-METRO' end;
    v_order := md5('swiftship-demo-order-' || v_i)::uuid;
    insert into public.erp_orders(
      id, tenant_id, external_order_id, customer_reference, ordered_at,
      promised_delivery_at, destination_region, customer_tier, currency_code,
      declared_amount, contracted_shipping_amount, source_updated_at
    ) values (
      v_order, v_tenant, 'SS-ORD-' || lpad(v_i::text, 3, '0'),
      'DEMO-CUSTOMER-' || lpad(v_i::text, 3, '0'), v_anchor - interval '8 days',
      v_anchor - interval '3 days', case v_i % 3 when 0 then 'West' when 1 then 'Central' else 'East' end,
      v_tier, 'USD', 100 + v_i * 2, v_rate, v_anchor
    ) on conflict (tenant_id, external_order_id) do update set
      customer_tier = excluded.customer_tier,
      contracted_shipping_amount = excluded.contracted_shipping_amount,
      promised_delivery_at = excluded.promised_delivery_at;

    -- Four events per order (240 total). Some feeds are late, out of order,
    -- or have repeated webhook IDs; the identity constraint makes replay safe.
    for v_step in 1..4 loop
      v_event := case v_step when 1 then 'picked_up' when 2 then 'in_transit'
        when 3 then case when v_i % 4 = 0 then 'delayed' else 'out_for_delivery' end
        else case when v_i % 4 = 0 then 'in_transit' else 'delivered' end end;
      v_code := 'SS-EVT-' || lpad(v_i::text, 3, '0') || '-' || v_step;
      v_when := v_anchor - case v_step
        when 1 then interval '7 days'
        when 2 then case when v_i % 11 = 0 then interval '8 days' else interval '5 days' end
        when 3 then case when v_i % 4 = 0 then interval '4 days' else interval '2 days' end
        else case when v_i % 4 = 0 then interval '72 hours' else interval '1 day' end end;
      insert into public.tracking_events(
        tenant_id, erp_order_id, carrier_id, external_event_id, tracking_number,
        event_code, event_description, occurred_at, source_payload
      ) values (
        v_tenant, v_order, v_carrier, v_code, 'SS-TRACK-' || v_i,
        v_event, 'Synthetic demo event', v_when,
        jsonb_build_object('event_id', v_code, 'timestamp', v_when, 'source', 'demo')
      ) on conflict (tenant_id, carrier_id, external_event_id) do nothing;
    end loop;

    if v_i = 1 then
      insert into public.tracking_events(
        tenant_id, erp_order_id, carrier_id, external_event_id, tracking_number,
        event_code, occurred_at, source_payload
      ) values (
        v_tenant, v_order, v_carrier, 'SS-EVT-001-2', 'SS-TRACK-1',
        'in_transit', v_anchor - interval '5 days', '{"duplicate_webhook":true}'::jsonb
      ) on conflict (tenant_id, carrier_id, external_event_id) do nothing;
    end if;

    insert into public.invoices(
      tenant_id, erp_order_id, carrier_id, external_invoice_id,
      invoice_line_reference, currency_code, billed_amount, invoiced_at
    ) values (
      v_tenant, v_order, v_carrier, 'SS-INV-' || lpad(v_i::text, 3, '0'), 'line-1', 'USD',
      v_rate + case when v_i % 6 = 0 then 20 else 0 end, v_anchor - interval '1 day'
    ) on conflict do nothing;
  end loop;

  -- Malformed currency/date and orphan source rows are retained with reasons.
  for v_i in 1..4 loop
    insert into public.raw_ingestion_records(
      tenant_id, source_system, source_record_key, idempotency_key, row_number,
      payload, processing_status
    ) values (
      v_tenant, case when v_i = 3 then 'carrier_tracking' when v_i = 4 then 'carrier_billing' else 'erp_orders' end,
      'DEMO-FAULT-' || v_i, 'swiftship-demo-faults-v1', v_i,
      case v_i
        when 1 then '{"order_id":"SS-ORD-001","promised_at":"31/12/2026","fault":"mixed date format"}'::jsonb
        when 2 then '{"order_id":"SS-ORD-002","currency":"$USD","amount":"1,234.50","fault":"mixed currency format"}'::jsonb
        when 3 then '{"event_id":"ORPHAN-EVENT-1","order_id":"NO-SUCH-ORDER","fault":"orphan tracking event"}'::jsonb
        else '{"invoice_id":"DUP-INV-1","order_id":"SS-ORD-003","fault":"duplicate invoice identity"}'::jsonb
      end, 'quarantined'
    ) on conflict (tenant_id, source_system, idempotency_key, row_number) do nothing
    returning id into v_raw;
    if v_raw is not null then
      insert into public.quarantine_records(
        tenant_id, raw_ingestion_record_id, source_system, reason_code, reason_detail
      ) values (
        v_tenant, v_raw,
        case when v_i = 3 then 'carrier_tracking' when v_i = 4 then 'carrier_billing' else 'erp_orders' end,
        case v_i when 1 then 'invalid_date' when 2 then 'invalid_currency'
          when 3 then 'orphan_order' else 'duplicate_invoice' end,
        case v_i when 1 then 'Date uses an unsupported day/month/year format.'
          when 2 then 'Currency and amount are not normalized to ISO code and decimal form.'
          when 3 then 'No ERP order matches NO-SUCH-ORDER.'
          else 'Invoice identity was already received in this batch.' end
      ) on conflict (tenant_id, raw_ingestion_record_id) do nothing;
    end if;
    v_raw := null;
  end loop;
end;
$seed$;
