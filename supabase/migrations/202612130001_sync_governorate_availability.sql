-- Shared governorate and center availability for DUGHRY.
-- Prepared on an isolated work branch; this migration is NOT deployed.
create table if not exists public.dughry_governorate_availability (
  governorate_id text primary key
    check (governorate_id ~ '^[a-z][a-z0-9_]{1,63}$'),
  is_available boolean not null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id) on delete set null
);

create table if not exists public.dughry_center_availability (
  governorate_id text not null
    check (governorate_id ~ '^[a-z][a-z0-9_]{1,63}$'),
  center_name text not null
    check (char_length(btrim(center_name)) between 1 and 120),
  is_available boolean not null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id) on delete set null,
  primary key (governorate_id, center_name)
);

alter table public.dughry_governorate_availability enable row level security;
alter table public.dughry_center_availability enable row level security;

drop policy if exists dughry_governorate_availability_public_read
  on public.dughry_governorate_availability;
create policy dughry_governorate_availability_public_read
  on public.dughry_governorate_availability
  for select to anon, authenticated
  using (true);

drop policy if exists dughry_governorate_availability_admin_write
  on public.dughry_governorate_availability;
create policy dughry_governorate_availability_admin_write
  on public.dughry_governorate_availability
  for all to authenticated
  using ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists dughry_center_availability_public_read
  on public.dughry_center_availability;
create policy dughry_center_availability_public_read
  on public.dughry_center_availability
  for select to anon, authenticated
  using (true);

drop policy if exists dughry_center_availability_admin_write
  on public.dughry_center_availability;
create policy dughry_center_availability_admin_write
  on public.dughry_center_availability
  for all to authenticated
  using ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

-- Preserve the currently approved launch coverage. Minya remains partially
-- available: the governorate is enabled while only El Adwa is enabled by default.
insert into public.dughry_governorate_availability
  (governorate_id, is_available)
values ('cairo', true), ('giza', true), ('minya', true)
on conflict (governorate_id) do nothing;

insert into public.dughry_center_availability
  (governorate_id, center_name, is_available)
values ('minya', 'العدوة', true)
on conflict (governorate_id, center_name) do nothing;

grant select on public.dughry_governorate_availability,
  public.dughry_center_availability to anon, authenticated;
grant insert, update, delete on public.dughry_governorate_availability,
  public.dughry_center_availability to authenticated;
