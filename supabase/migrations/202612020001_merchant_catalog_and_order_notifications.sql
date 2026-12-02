-- Merchant catalog ownership and durable order notification foundation.
-- This migration is applied to Supabase project spgeybmfbxoswauxlboa.

create table if not exists public.provider_catalog_items (
  id uuid primary key default gen_random_uuid(),
  provider_id text not null references public.registration_requests(id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 180),
  description text not null default '',
  category_key text not null,
  price numeric(12,2) not null check (price > 0),
  unit_label text not null default 'لكل قطعة',
  image_url text,
  status text not null default 'pending'
    check (status in ('pending','active','rejected','sold','suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists provider_catalog_items_provider_status_idx
  on public.provider_catalog_items(provider_id, status, created_at desc);
create index if not exists provider_catalog_items_category_idx
  on public.provider_catalog_items(category_key, status);

alter table public.provider_catalog_items enable row level security;

drop policy if exists "Public read active provider catalog items" on public.provider_catalog_items;
create policy "Public read active provider catalog items"
  on public.provider_catalog_items for select to anon, authenticated
  using (
    status = 'active'
    and exists (
      select 1 from public.registration_requests r
      join public.provider_directory d on d.provider_id = r.id
      where r.id = provider_catalog_items.provider_id
        and r.role = 'merchant' and r.status = 'active' and d.status = 'active'
    )
  );

drop policy if exists "Providers read own catalog items" on public.provider_catalog_items;
create policy "Providers read own catalog items"
  on public.provider_catalog_items for select to authenticated
  using (
    exists (
      select 1 from public.registration_requests r
      where r.id = provider_catalog_items.provider_id and r.user_id = (select auth.uid())
    )
    or (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
  );

drop policy if exists "Active merchants create pending catalog items" on public.provider_catalog_items;
create policy "Active merchants create pending catalog items"
  on public.provider_catalog_items for insert to authenticated
  with check (
    status = 'pending'
    and exists (
      select 1 from public.registration_requests r
      where r.id = provider_catalog_items.provider_id
        and r.user_id = (select auth.uid())
        and r.role = 'merchant' and r.status = 'active'
    )
  );

drop policy if exists "Merchants update own pending catalog items" on public.provider_catalog_items;
create policy "Merchants update own pending catalog items"
  on public.provider_catalog_items for update to authenticated
  using (
    status in ('pending','rejected')
    and exists (
      select 1 from public.registration_requests r
      where r.id = provider_catalog_items.provider_id
        and r.user_id = (select auth.uid())
        and r.role = 'merchant' and r.status = 'active'
    )
  )
  with check (
    status in ('pending','rejected')
    and exists (
      select 1 from public.registration_requests r
      where r.id = provider_catalog_items.provider_id
        and r.user_id = (select auth.uid())
        and r.role = 'merchant' and r.status = 'active'
    )
  );

drop policy if exists "Admins manage provider catalog items" on public.provider_catalog_items;
create policy "Admins manage provider catalog items"
  on public.provider_catalog_items for all to authenticated
  using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

grant select on public.provider_catalog_items to anon, authenticated;
grant insert, update, delete on public.provider_catalog_items to authenticated;

alter table public.in_app_notifications
  drop constraint if exists in_app_notifications_event_type_check;
alter table public.in_app_notifications
  add constraint in_app_notifications_event_type_check
  check (event_type in ('provider_registration','market_listing_pending','order_pending','merchant_new_order','order_status_update'));

create schema if not exists private;

create or replace function private.notify_merchant_new_order()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_provider_user_id uuid;
begin
  if new.assigned_provider_id is null then
    return new;
  end if;

  if tg_op = 'UPDATE'
     and old.assigned_provider_id is not distinct from new.assigned_provider_id then
    return new;
  end if;

  select r.user_id into v_provider_user_id
  from public.registration_requests r
  where r.id = new.assigned_provider_id
    and r.role = 'merchant'
    and r.status = 'active'
    and r.user_id is not null;

  if v_provider_user_id is null then
    return new;
  end if;

  insert into public.in_app_notifications (
    event_type, title, body, entity_table, entity_id,
    audience, recipient_user_id, metadata
  ) values (
    'merchant_new_order',
    'طلب جديد من دوجري',
    'وصلك طلب جديد، افتح قائمة الطلبات لمراجعته.',
    'customer_orders',
    new.order_id,
    'user',
    v_provider_user_id,
    jsonb_build_object('order_id', new.order_id, 'total_amount', new.total_amount)
  );

  return new;
end;
$$;

revoke all on function private.notify_merchant_new_order() from public, anon, authenticated;

drop trigger if exists customer_order_notify_merchant on public.customer_orders;
create trigger customer_order_notify_merchant
  after insert or update of assigned_provider_id on public.customer_orders
  for each row execute function private.notify_merchant_new_order();
