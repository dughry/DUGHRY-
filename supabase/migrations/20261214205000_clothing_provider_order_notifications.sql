-- Email/password clothing providers must be able to read and mark their own
-- clothing order notifications; the generic user policy is Google-only.
drop policy if exists clothing_providers_read_own_order_notifications on public.in_app_notifications;
create policy clothing_providers_read_own_order_notifications
on public.in_app_notifications
for select to authenticated
using (
  audience = 'user'
  and recipient_user_id = (select auth.uid())
  and event_type = 'order_status_update'
  and entity_table = 'customer_orders'
  and coalesce(metadata ->> 'category_id', '') = 'clothing'
  and exists (
    select 1
    from public.registration_requests r
    where r.user_id = (select auth.uid())
      and r.role = 'merchant'
      and (
        coalesce(r.provider_type, '') = 'clothingShopOwner'
        or exists (
          select 1 from public.provider_directory d
          where d.provider_id = r.id and d.category_key = 'clothing'
        )
      )
  )
);

drop policy if exists clothing_providers_mark_own_order_notifications_read on public.in_app_notifications;
create policy clothing_providers_mark_own_order_notifications_read
on public.in_app_notifications
for update to authenticated
using (
  audience = 'user'
  and recipient_user_id = (select auth.uid())
  and event_type = 'order_status_update'
  and entity_table = 'customer_orders'
  and coalesce(metadata ->> 'category_id', '') = 'clothing'
  and exists (
    select 1
    from public.registration_requests r
    where r.user_id = (select auth.uid())
      and r.role = 'merchant'
      and (
        coalesce(r.provider_type, '') = 'clothingShopOwner'
        or exists (
          select 1 from public.provider_directory d
          where d.provider_id = r.id and d.category_key = 'clothing'
        )
      )
  )
)
with check (
  audience = 'user'
  and recipient_user_id = (select auth.uid())
  and event_type = 'order_status_update'
  and entity_table = 'customer_orders'
  and coalesce(metadata ->> 'category_id', '') = 'clothing'
  and exists (
    select 1
    from public.registration_requests r
    where r.user_id = (select auth.uid())
      and r.role = 'merchant'
      and (
        coalesce(r.provider_type, '') = 'clothingShopOwner'
        or exists (
          select 1 from public.provider_directory d
          where d.provider_id = r.id and d.category_key = 'clothing'
        )
      )
  )
);
