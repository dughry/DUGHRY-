-- Remove the superseded duplicate insert policy; the publish policy is canonical.
drop policy if exists "Active merchants create own catalog items" on public.provider_catalog_items;
