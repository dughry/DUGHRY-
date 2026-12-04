-- Allow approved provider accounts authenticated with email/password to read
-- only their own assigned orders and the related items/events. This complements
-- the customer Google-authenticated read policies without broadening customer access.
begin;

drop policy if exists provider_email_read_assigned_orders on public.customer_orders;
create policy provider_email_read_assigned_orders
  on public.customer_orders for select to authenticated
  using (exists (
    select 1 from public.registration_requests r
    where r.id = customer_orders.assigned_provider_id
      and r.user_id = (select auth.uid())
      and r.role in ('merchant', 'doctor', 'technician')
      and r.status = 'active'
  ));

drop policy if exists provider_email_read_assigned_order_items on public.customer_order_items;
create policy provider_email_read_assigned_order_items
  on public.customer_order_items for select to authenticated
  using (exists (
    select 1 from public.customer_orders o
    join public.registration_requests r on r.id = o.assigned_provider_id
    where o.order_id = customer_order_items.order_id
      and r.user_id = (select auth.uid())
      and r.role in ('merchant', 'doctor', 'technician')
      and r.status = 'active'
  ));

drop policy if exists provider_email_read_assigned_order_events on public.customer_order_events;
create policy provider_email_read_assigned_order_events
  on public.customer_order_events for select to authenticated
  using (exists (
    select 1 from public.customer_orders o
    join public.registration_requests r on r.id = o.assigned_provider_id
    where o.order_id = customer_order_events.order_id
      and r.user_id = (select auth.uid())
      and r.role in ('merchant', 'doctor', 'technician')
      and r.status = 'active'
  ));

commit;