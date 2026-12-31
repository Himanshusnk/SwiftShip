-- SwiftShip Control Center: initial relational foundation.
-- No reconciliation calculations or anonymous access policies are defined here.

create extension if not exists pgcrypto;

create table public.tenants (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) > 0),
  created_at timestamptz not null default now(),
  unique (name)
);

create table public.carriers (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete restrict,
  external_carrier_id text not null check (length(trim(external_carrier_id)) > 0),
  name text not null check (length(trim(name)) > 0),
  created_at timestamptz not null default now(),
  unique (tenant_id, id),
  unique (tenant_id, external_carrier_id)
);

create table public.erp_orders (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete restrict,
  external_order_id text not null check (length(trim(external_order_id)) > 0),
  customer_reference text,
  ordered_at timestamptz,
  promised_delivery_at timestamptz,
  destination_region text,
  customer_tier text not null default 'Standard'
    check (customer_tier in ('Enterprise', 'Standard')),
  currency_code text not null check (currency_code ~ '^[A-Z]{3}$'),
  declared_amount numeric(18, 4) check (declared_amount is null or declared_amount >= 0),
  contracted_shipping_amount numeric(18, 4) not null default 0
    check (contracted_shipping_amount >= 0),
  source_updated_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (tenant_id, id),
  unique (tenant_id, external_order_id),
  check (promised_delivery_at is null or ordered_at is null or promised_delivery_at >= ordered_at)
);

create table public.tracking_events (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete restrict,
  erp_order_id uuid,
  carrier_id uuid not null,
  external_event_id text not null check (length(trim(external_event_id)) > 0),
  tracking_number text,
  event_code text not null check (length(trim(event_code)) > 0),
  event_description text,
  occurred_at timestamptz not null,
  received_at timestamptz not null default now(),
  source_payload jsonb,
  created_at timestamptz not null default now(),
  unique (tenant_id, id),
  unique (tenant_id, carrier_id, external_event_id),
  foreign key (tenant_id, erp_order_id)
    references public.erp_orders(tenant_id, id) on delete restrict,
  foreign key (tenant_id, carrier_id)
    references public.carriers(tenant_id, id) on delete restrict
);

create table public.invoices (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete restrict,
  erp_order_id uuid,
  carrier_id uuid not null,
  external_invoice_id text not null check (length(trim(external_invoice_id)) > 0),
  invoice_line_reference text,
  currency_code text not null check (currency_code ~ '^[A-Z]{3}$'),
  billed_amount numeric(18, 4) not null check (billed_amount >= 0),
  invoiced_at timestamptz,
  due_at timestamptz,
  source_updated_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (tenant_id, id),
  foreign key (tenant_id, erp_order_id)
    references public.erp_orders(tenant_id, id) on delete restrict,
  foreign key (tenant_id, carrier_id)
    references public.carriers(tenant_id, id) on delete restrict
);

create unique index invoices_external_identity_idx
  on public.invoices (tenant_id, carrier_id, external_invoice_id,
    coalesce(invoice_line_reference, ''));

create table public.carrier_contracts (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete restrict,
  carrier_id uuid not null,
  external_contract_id text not null check (length(trim(external_contract_id)) > 0),
  valid_from timestamptz not null,
  valid_to timestamptz,
  terms_reference text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (tenant_id, id),
  unique (tenant_id, carrier_id, external_contract_id),
  foreign key (tenant_id, carrier_id)
    references public.carriers(tenant_id, id) on delete restrict,
  check (valid_to is null or valid_to > valid_from)
);

create table public.raw_ingestion_records (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete restrict,
  source_system text not null check (length(trim(source_system)) > 0),
  source_record_key text,
  idempotency_key text not null check (length(trim(idempotency_key)) > 0),
  row_number integer not null check (row_number > 0),
  payload jsonb not null,
  processing_status text not null default 'received'
    check (processing_status in ('received', 'normalized', 'quarantined', 'failed')),
  normalized_entity text,
  normalized_record_id uuid,
  received_at timestamptz not null default now(),
  processed_at timestamptz,
  unique (tenant_id, id),
  unique (tenant_id, source_system, idempotency_key, row_number)
);

create table public.quarantine_records (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete restrict,
  raw_ingestion_record_id uuid,
  source_system text not null,
  reason_code text not null check (length(trim(reason_code)) > 0),
  reason_detail text,
  resolution_status text not null default 'open'
    check (resolution_status in ('open', 'resolved', 'dismissed')),
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (tenant_id, raw_ingestion_record_id)
    references public.raw_ingestion_records(tenant_id, id) on delete restrict,
  unique (tenant_id, raw_ingestion_record_id)
);

create table public.exceptions (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete restrict,
  erp_order_id uuid,
  invoice_id uuid,
  category text not null check (length(trim(category)) > 0),
  status text not null default 'open'
    check (status in ('open', 'in_review', 'resolved', 'dismissed')),
  detected_at timestamptz not null default now(),
  resolved_at timestamptz,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (tenant_id, id),
  foreign key (tenant_id, erp_order_id)
    references public.erp_orders(tenant_id, id) on delete restrict,
  foreign key (tenant_id, invoice_id)
    references public.invoices(tenant_id, id) on delete restrict,
  check (erp_order_id is not null or invoice_id is not null),
  check (resolved_at is null or resolved_at >= detected_at)
);

create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete restrict,
  actor_reference text,
  action text not null check (length(trim(action)) > 0),
  entity_type text not null check (length(trim(entity_type)) > 0),
  entity_id uuid,
  occurred_at timestamptz not null default now(),
  metadata jsonb not null default '{}'::jsonb
);

create index carriers_tenant_name_idx on public.carriers (tenant_id, name);
create index erp_orders_tenant_ordered_idx on public.erp_orders (tenant_id, ordered_at desc);
create index erp_orders_tenant_customer_ref_idx on public.erp_orders (tenant_id, customer_reference);
create index tracking_events_order_time_idx on public.tracking_events (tenant_id, erp_order_id, occurred_at desc);
create index tracking_events_carrier_time_idx on public.tracking_events (tenant_id, carrier_id, occurred_at desc);
create index invoices_order_idx on public.invoices (tenant_id, erp_order_id, invoiced_at desc);
create index invoices_carrier_date_idx on public.invoices (tenant_id, carrier_id, invoiced_at desc);
create index carrier_contracts_validity_idx on public.carrier_contracts (tenant_id, carrier_id, valid_from, valid_to);
create index raw_ingestion_status_idx on public.raw_ingestion_records (tenant_id, processing_status, received_at desc);
create index quarantine_open_idx on public.quarantine_records (tenant_id, created_at desc)
  where resolution_status = 'open';
create index exceptions_queue_idx on public.exceptions (tenant_id, status, detected_at desc);
create index exceptions_order_idx on public.exceptions (tenant_id, erp_order_id) where erp_order_id is not null;
create index audit_logs_tenant_time_idx on public.audit_logs (tenant_id, occurred_at desc);

alter table public.tenants enable row level security;
alter table public.carriers enable row level security;
alter table public.erp_orders enable row level security;
alter table public.tracking_events enable row level security;
alter table public.invoices enable row level security;
alter table public.carrier_contracts enable row level security;
alter table public.raw_ingestion_records enable row level security;
alter table public.quarantine_records enable row level security;
alter table public.exceptions enable row level security;
alter table public.audit_logs enable row level security;

-- RLS is default deny: intentionally no anon/authenticated policies or table grants.
revoke all on public.tenants, public.carriers, public.erp_orders,
  public.tracking_events, public.invoices, public.carrier_contracts,
  public.raw_ingestion_records, public.quarantine_records,
  public.exceptions, public.audit_logs from anon, authenticated;
