-- Allow the Dughry owner to publish restaurant-wide commission notices,
-- and let each restaurant account read its own notice even when it uses email auth.
grant insert on public.in_app_notifications to authenticated;

drop policy if exists "Dughry owner publishes restaurant commission notices"
  on public.in_app_notifications;
create policy "Dughry owner publishes restaurant commission notices"
  on public.in_app_notifications
  for insert
  to authenticated
  with check (
    audience = 'user'
    and recipient_user_id is not null
    and event_type = 'order_status_update'
    and entity_table = 'restaurant_commission_settings'
    and entity_id = 'global'
    and coalesce(metadata ->> 'category_id', '') = 'restaurants'
    and coalesce(public.is_dughry_owner_admin(), false)
  );

drop policy if exists "Users read own restaurant commission notices"
  on public.in_app_notifications;
create policy "Users read own restaurant commission notices"
  on public.in_app_notifications
  for select
  to authenticated
  using (
    audience = 'user'
    and recipient_user_id = (select auth.uid())
    and event_type = 'order_status_update'
    and entity_table = 'restaurant_commission_settings'
    and entity_id = 'global'
    and coalesce(metadata ->> 'category_id', '') = 'restaurants'
  );
