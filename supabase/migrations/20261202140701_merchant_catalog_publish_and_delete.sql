-- Allow approved merchants to publish their own products immediately.
drop policy if exists "Active merchants create pending catalog items" on public.provider_catalog_items;
drop policy if exists "Active merchants create own catalog items" on public.provider_catalog_items;
drop policy if exists "Active merchants publish own catalog items" on public.provider_catalog_items;
create policy "Active merchants publish own catalog items"
  on public.provider_catalog_items for insert to authenticated
  with check (
    status = 'active'
    and exists (
      select 1 from public.registration_requests r
      where r.id = provider_catalog_items.provider_id
        and r.user_id = (select auth.uid())
        and r.role = 'merchant' and r.status = 'active'
    )
  );
