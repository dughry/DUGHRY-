-- Customer accounts use email/password (and may be non-Google or anonymous).
-- Give them read access only to their own clothing orders, items, events and notifications.
create or replace function public.is_clothing_order(p_order_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.customer_order_items i
    where i.order_id = p_order_id
      and i.category_id = 'clothing'
  );
$function$;

revoke all on function public.is_clothing_order(text) from public, anon;
grant execute on function public.is_clothing_order(text) to authenticated;

drop policy if exists clothing_customers_read_own_orders on public.customer_orders;
create policy clothing_customers_read_own_orders
on public.customer_orders
for select to authenticated
using (
  customer_user_id = (select auth.uid())
  and public.is_clothing_order(order_id)
);

drop policy if exists clothing_customers_read_own_order_items on public.customer_order_items;
create policy clothing_customers_read_own_order_items
on public.customer_order_items
for select to authenticated
using (
  public.is_clothing_order(order_id)
  and exists (
    select 1
    from public.customer_orders o
    where o.order_id = customer_order_items.order_id
      and o.customer_user_id = (select auth.uid())
  )
);

drop policy if exists clothing_customers_read_own_order_events on public.customer_order_events;
create policy clothing_customers_read_own_order_events
on public.customer_order_events
for select to authenticated
using (
  exists (
    select 1
    from public.customer_orders o
    where o.order_id = customer_order_events.order_id
      and o.customer_user_id = (select auth.uid())
      and public.is_clothing_order(o.order_id)
  )
);

drop policy if exists clothing_customers_read_own_order_notifications on public.in_app_notifications;
create policy clothing_customers_read_own_order_notifications
on public.in_app_notifications
for select to authenticated
using (
  audience = 'user'
  and recipient_user_id = (select auth.uid())
  and event_type = 'order_status_update'
  and entity_table = 'customer_orders'
  and coalesce(metadata ->> 'category_id', '') = 'clothing'
  and public.is_clothing_order(entity_id)
);

drop policy if exists clothing_customers_mark_own_order_notifications_read on public.in_app_notifications;
create policy clothing_customers_mark_own_order_notifications_read
on public.in_app_notifications
for update to authenticated
using (
  audience = 'user'
  and recipient_user_id = (select auth.uid())
  and event_type = 'order_status_update'
  and entity_table = 'customer_orders'
  and coalesce(metadata ->> 'category_id', '') = 'clothing'
  and public.is_clothing_order(entity_id)
)
with check (
  audience = 'user'
  and recipient_user_id = (select auth.uid())
  and event_type = 'order_status_update'
  and entity_table = 'customer_orders'
  and coalesce(metadata ->> 'category_id', '') = 'clothing'
  and public.is_clothing_order(entity_id)
);
