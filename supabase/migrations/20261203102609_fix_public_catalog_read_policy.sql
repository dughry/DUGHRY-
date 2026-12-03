-- Public customers may read active catalog items only when the owning
-- merchant has an active, sanitized public directory entry.
-- Do not query registration_requests from this policy: its RLS intentionally
-- prevents customers from reading private provider application records.

drop policy if exists "Public read active provider catalog items"
  on public.provider_catalog_items;

create policy "Public read active provider catalog items"
  on public.provider_catalog_items
  for select
  to anon, authenticated
  using (
    status = 'active'
    and exists (
      select 1
      from public.provider_directory d
      where d.provider_id = provider_catalog_items.provider_id
        and d.role = 'merchant'
        and d.status = 'active'
    )
  );
