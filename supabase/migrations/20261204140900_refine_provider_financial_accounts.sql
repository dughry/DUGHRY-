-- Refine provider statements: preserve order/customer/item snapshots and
-- align accounting weeks with the agreed Saturday-Friday business week.
begin;

alter table public.provider_financial_ledger
  add column if not exists customer_full_name text not null default '',
  add column if not exists items_snapshot jsonb not null default '[]'::jsonb,
  add column if not exists order_created_at timestamptz;

create or replace function private.capture_provider_financial_ledger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_provider record;
  v_items jsonb;
begin
  if new.customer_received_at is null
     or old.customer_received_at is not null
     or new.delivery_status is distinct from 'delivered'
     or new.assigned_provider_id is null then
    return new;
  end if;

  select
    r.id,
    r.full_name,
    coalesce(nullif(r.provider_type, ''), r.role) as provider_role
  into v_provider
  from public.registration_requests r
  where r.id = new.assigned_provider_id
    and r.role in ('merchant', 'doctor', 'technician')
  limit 1;

  if not found then
    return new;
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'product_name', i.product_name,
        'quantity', i.quantity,
        'unit_price', i.unit_price,
        'line_total', i.line_total
      ) order by i.created_at
    ),
    '[]'::jsonb
  )
  into v_items
  from public.customer_order_items i
  where i.order_id = new.order_id;

  insert into public.provider_financial_ledger (
    order_id, provider_id, provider_name, provider_role,
    service_summary, governorate_ar, service_value,
    dughry_rate, dughry_amount, completed_at,
    customer_full_name, items_snapshot, order_created_at
  ) values (
    new.order_id,
    v_provider.id,
    coalesce(v_provider.full_name, ''),
    coalesce(v_provider.provider_role, 'merchant'),
    coalesce(new.summary_text, ''),
    coalesce(new.governorate_ar, ''),
    new.total_amount,
    new.commission_rate,
    new.commission_amount,
    new.customer_received_at,
    coalesce(new.customer_full_name, ''),
    v_items,
    new.created_at
  )
  on conflict (order_id) do nothing;

  return new;
end;
$function$;

revoke all on function private.capture_provider_financial_ledger()
  from public, anon, authenticated;

create or replace view public.provider_financial_weekly_reports
with (security_invoker = true)
as
select
  provider_id,
  provider_name,
  provider_role,
  (
    date_trunc('week', timezone('Africa/Cairo', completed_at) - interval '5 days')
    + interval '5 days'
  )::date as week_start,
  dughry_rate,
  count(*)::integer as completed_services,
  sum(service_value)::numeric(12,2) as service_value_total,
  sum(dughry_amount)::numeric(12,2) as dughry_amount_total
from public.provider_financial_ledger
group by
  provider_id, provider_name, provider_role,
  (
    date_trunc('week', timezone('Africa/Cairo', completed_at) - interval '5 days')
    + interval '5 days'
  )::date,
  dughry_rate;

comment on table public.provider_financial_ledger is
  'Immutable provider order accounting ledger. dughry_amount is commission owed by the provider to DUGHRY, not a payout to the provider.';
comment on column public.provider_financial_ledger.dughry_amount is
  'Commission amount payable by the provider to DUGHRY for this completed order. No payment settlement is recorded here.';

commit;