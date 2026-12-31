-- Add the business inputs used by PostgreSQL dashboard reconciliation.
-- Both fields were verified missing from the connected project before applying.
alter table public.erp_orders
  add column if not exists customer_tier text not null default 'Standard'
    check (customer_tier in ('Enterprise', 'Standard'));

alter table public.erp_orders
  add column if not exists contracted_shipping_amount numeric(18, 4) not null default 0
    check (contracted_shipping_amount >= 0);
