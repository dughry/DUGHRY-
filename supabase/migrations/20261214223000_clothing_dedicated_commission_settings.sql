-- Dedicated clothing commission settings and per-store overrides.
-- This department has no dependency on the shared provider commission defaults.

create table if not exists public.clothing_commission_settings (
  singleton boolean primary key default true check (singleton),
  commission_enabled boolean not null default false,
  commission_rate numeric(5,2) not null default 0
    check (commission_rate >= 0 and commission_rate <= 100),
  updated_at timestamptz not null default now(),
  updated_by uuid
);

insert into public.clothing_commission_settings(singleton, commission_enabled, commission_rate)
values (true, false, 0)
on conflict (singleton) do nothing;

create table if not exists public.clothing_provider_commission_rates (
  provider_id text primary key references public.registration_requests(id) on delete cascade,
  commission_enabled boolean not null default false,
  commission_rate numeric(5,2) not null default 0
    check (commission_rate >= 0 and commission_rate <= 100),
  updated_at timestamptz not null default now(),
  updated_by uuid
);

alter table public.clothing_commission_settings enable row level security;
alter table public.clothing_provider_commission_rates enable row level security;

grant select, insert, update, delete on public.clothing_commission_settings to authenticated;
grant select, insert, update, delete on public.clothing_provider_commission_rates to authenticated;

drop policy if exists "Dughry admins manage clothing commission settings"
  on public.clothing_commission_settings;
create policy "Dughry admins manage clothing commission settings"
on public.clothing_commission_settings for all to authenticated
using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false));

drop policy if exists "Dughry admins manage clothing provider commission rates"
  on public.clothing_provider_commission_rates;
create policy "Dughry admins manage clothing provider commission rates"
on public.clothing_provider_commission_rates for all to authenticated
using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false));

create or replace function private.snapshot_provider_commission_rate()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_rate numeric(5,2);
  v_enabled boolean;
  v_category text;
  v_provider_rate numeric(5,2);
  v_provider_enabled boolean;
begin
  if new.assigned_provider_id is null then
    return new;
  end if;

  select d.category_key into v_category
  from public.provider_directory d
  where d.provider_id = new.assigned_provider_id
  limit 1;

  if v_category = 'restaurants' then
    return new;
  elsif v_category = 'supermarkets' then
    select s.commission_enabled, s.commission_rate
      into v_enabled, v_rate
    from public.supermarket_commission_settings s
    where s.singleton = true;

    select p.commission_enabled, p.commission_rate
      into v_provider_enabled, v_provider_rate
    from public.supermarket_provider_commission_rates p
    where p.provider_id = new.assigned_provider_id;

    if found and coalesce(v_provider_enabled, false) then
      v_enabled := true;
      v_rate := v_provider_rate;
    end if;

    new.commission_rate := case when coalesce(v_enabled, false) then coalesce(v_rate, 0) else 0 end;
    new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    return new;
  elsif v_category = 'clothing' then
    select s.commission_enabled, s.commission_rate
      into v_enabled, v_rate
    from public.clothing_commission_settings s
    where s.singleton = true;

    select p.commission_enabled, p.commission_rate
      into v_provider_enabled, v_provider_rate
    from public.clothing_provider_commission_rates p
    where p.provider_id = new.assigned_provider_id;

    if found then
      v_enabled := v_provider_enabled;
      v_rate := v_provider_rate;
    end if;

    new.commission_rate := case when coalesce(v_enabled, false) then coalesce(v_rate, 0) else 0 end;
    new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    return new;
  end if;

  if tg_op = 'INSERT' or old.assigned_provider_id is distinct from new.assigned_provider_id then
    select coalesce(
      (select pr.rate
       from public.provider_commission_rates pr
       where pr.provider_id = new.assigned_provider_id),
      (select cs.default_rate
       from public.dughry_commission_settings cs
       where cs.singleton = true),
      0
    )
    into v_rate;

    new.commission_rate := v_rate;
    new.commission_amount := round(coalesce(new.total_amount, 0) * v_rate / 100, 2);
  end if;

  return new;
end;
$function$;
