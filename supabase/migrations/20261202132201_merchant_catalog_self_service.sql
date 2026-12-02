drop policy if exists "Active merchants create pending catalog items" on public.provider_catalog_items;
create policy "Active merchants create own catalog items"
  on public.provider_catalog_items for insert to authenticated
  with check (status='active' and exists (
    select 1 from public.registration_requests r
    where r.id=provider_catalog_items.provider_id and r.user_id=(select auth.uid())
      and r.role='merchant' and r.status='active'
  ));

drop policy if exists "Merchants update own pending catalog items" on public.provider_catalog_items;
create policy "Merchants update own catalog items"
  on public.provider_catalog_items for update to authenticated
  using (exists (
    select 1 from public.registration_requests r
    where r.id=provider_catalog_items.provider_id and r.user_id=(select auth.uid())
      and r.role='merchant' and r.status='active'
  ))
  with check (exists (
    select 1 from public.registration_requests r
    where r.id=provider_catalog_items.provider_id and r.user_id=(select auth.uid())
      and r.role='merchant' and r.status='active'
  ));

drop policy if exists "Merchants delete own catalog items" on public.provider_catalog_items;
create policy "Merchants delete own catalog items"
  on public.provider_catalog_items for delete to authenticated
  using (exists (
    select 1 from public.registration_requests r
    where r.id=provider_catalog_items.provider_id and r.user_id=(select auth.uid())
      and r.role='merchant' and r.status='active'
  ));
grant select,insert,update,delete on public.provider_catalog_items to authenticated;
