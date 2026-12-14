begin;

drop policy if exists "Dughry admins manage electrical_appliances commission settings" on public.electrical_appliances_commission_settings;
create policy "Dughry admins manage electrical_appliances commission settings" on public.electrical_appliances_commission_settings
for all to authenticated
using (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
)
with check (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
);

drop policy if exists "Dughry admins manage electrical_appliances provider commission rates" on public.electrical_appliances_provider_commission_rates;
create policy "Dughry admins manage electrical_appliances provider commission rates" on public.electrical_appliances_provider_commission_rates
for all to authenticated
using (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
)
with check (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
);

drop policy if exists "Dughry admins manage spare_parts commission settings" on public.spare_parts_commission_settings;
create policy "Dughry admins manage spare_parts commission settings" on public.spare_parts_commission_settings
for all to authenticated
using (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
)
with check (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
);

drop policy if exists "Dughry admins manage spare_parts provider commission rates" on public.spare_parts_provider_commission_rates;
create policy "Dughry admins manage spare_parts provider commission rates" on public.spare_parts_provider_commission_rates
for all to authenticated
using (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
)
with check (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
);

drop policy if exists "Dughry admins manage home_tools commission settings" on public.home_tools_commission_settings;
create policy "Dughry admins manage home_tools commission settings" on public.home_tools_commission_settings
for all to authenticated
using (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
)
with check (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
);

drop policy if exists "Dughry admins manage home_tools provider commission rates" on public.home_tools_provider_commission_rates;
create policy "Dughry admins manage home_tools provider commission rates" on public.home_tools_provider_commission_rates
for all to authenticated
using (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
)
with check (
  coalesce(((select auth.jwt()) -> 'app_metadata' ->> 'role'), '') = 'admin'
  and coalesce((((select auth.jwt()) ->> 'is_anonymous')::boolean), false) = false
  and coalesce((select public.is_dughry_owner_admin()), false)
);
commit;