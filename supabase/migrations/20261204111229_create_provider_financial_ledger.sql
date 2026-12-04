-- Provider-scoped financial history for completed services.
-- This records service values and DUGHRY's agreed rate snapshot only.
-- It intentionally does not model payouts, balances, collections, or settlements.
begin;

create table if not exists public.provider_financial_ledger (
  id uuid primary key default gen_random_uuid(),
  order_id text not null unique,
  provider_id text not null,
  provider_name text not null,
  provider_role text not null,
  service_summary text not null default '',
  governorate_ar text not null default '',
  service_value numeric(12,2) not null check (service_value >= 0),
  dughry_rate numeric(5,2) not null check (dughry_rate >= 0 and dughry_rate <= 100),
  dughry_amount numeric(12,2) not null check (dughry_amount >= 0),
  completed_at timestamptz not null,
  created_at timestamptz not null default now()
);

create index if not exists provider_financial_ledger_provider_completed_idx
  on public.provider_financial_ledger (provider_id, completed_at desc);
create index if not exists provider_financial_ledger_completed_idx
  on public.provider_financial_ledger (completed_at desc);

alter table public.provider_financial_ledger enable row level security;

revoke all on public.provider_financial_ledger from anon, authenticated;
grant select on public.provider_financial_ledger to authenticated;

drop policy if exists provider_financial_ledger_admin_read on public.provider_financial_ledger;
create policy provider_financial_ledger_admin_read
  on public.provider_financial_ledger
  for select to authenticated
  using (public.is_dughry_owner_admin());

drop policy if exists provider_financial_ledger_provider_read_own on public.provider_financial_ledger;
create policy provider_financial_ledger_provider_read_own
  on public.provider_financial_ledger
  for select to authenticated
  using (
    exists (
      select 1
      from public.registration_requests r
      where r.id = provider_financial_ledger.provider_id
        and r.user_id = auth.uid()
        and r.status = 'active'
        and r.role in ('merchant', 'doctor', 'technician')
    )
  );

drop policy if exists dughry_owner_admin_guard on public.provider_financial_ledger;
create policy dughry_owner_admin_guard
  on public.provider_financial_ledger
  as restrictive
  for all to authenticated
  using (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') <> 'admin'
    or public.is_dughry_owner_admin()
  )
  with check (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') <> 'admin'
    or public.is_dughry_owner_admin()
  );

create or replace function private.capture_provider_financial_ledger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_provider record;
begin
  if new.customer_received_at is null
     or old.customer_received_at is not null
     or new.delivery_status <> 'delivered'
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
    and r.status = 'active'
    and r.role in ('merchant', 'doctor', 'technician')
  limit 1;

  -- Ignore legacy/demo assignments that do not map to an active provider account.
  if not found then
    return new;
  end if;

  insert into public.provider_financial_ledger (
    order_id,
    provider_id,
    provider_name,
    provider_role,
    service_summary,
    governorate_ar,
    service_value,
    dughry_rate,
    dughry_amount,
    completed_at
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
    new.customer_received_at
  )
  on conflict (order_id) do nothing;

  return new;
end;
$function$;

revoke all on function private.capture_provider_financial_ledger() from public, anon, authenticated;

drop trigger if exists customer_order_capture_financial_ledger on public.customer_orders;
create trigger customer_order_capture_financial_ledger
  after update of customer_received_at on public.customer_orders
  for each row
  when (old.customer_received_at is null and new.customer_received_at is not null)
  execute function private.capture_provider_financial_ledger();

create or replace view public.provider_financial_daily_reports
with (security_invoker = true)
as
select
  provider_id,
  provider_name,
  provider_role,
  timezone('Africa/Cairo', completed_at)::date as report_date,
  dughry_rate,
  count(*)::integer as completed_services,
  sum(service_value)::numeric(12,2) as service_value_total,
  sum(dughry_amount)::numeric(12,2) as dughry_amount_total
from public.provider_financial_ledger
group by
  provider_id, provider_name, provider_role,
  timezone('Africa/Cairo', completed_at)::date, dughry_rate;

create or replace view public.provider_financial_weekly_reports
with (security_invoker = true)
as
select
  provider_id,
  provider_name,
  provider_role,
  date_trunc('week', timezone('Africa/Cairo', completed_at))::date as week_start,
  dughry_rate,
  count(*)::integer as completed_services,
  sum(service_value)::numeric(12,2) as service_value_total,
  sum(dughry_amount)::numeric(12,2) as dughry_amount_total
from public.provider_financial_ledger
group by
  provider_id, provider_name, provider_role,
  date_trunc('week', timezone('Africa/Cairo', completed_at))::date, dughry_rate;

grant select on public.provider_financial_daily_reports to authenticated;
grant select on public.provider_financial_weekly_reports to authenticated;

commit;