-- Allow authenticated active service providers to read only orders assigned to them.
drop policy if exists "Providers read assigned customer orders" on public.customer_orders;
create policy "Providers read assigned customer orders"
  on public.customer_orders for select to authenticated
  using (
    exists (
      select 1 from public.registration_requests r
      where r.id = customer_orders.assigned_provider_id
        and r.user_id = (select auth.uid())
        and r.role in ('merchant','doctor','technician')
        and r.status = 'active'
    )
  );

drop policy if exists "Providers read assigned order items" on public.customer_order_items;
create policy "Providers read assigned order items"
  on public.customer_order_items for select to authenticated
  using (
    exists (
      select 1
      from public.customer_orders o
      join public.registration_requests r on r.id = o.assigned_provider_id
      where o.order_id = customer_order_items.order_id
        and r.user_id = (select auth.uid())
        and r.role in ('merchant','doctor','technician')
        and r.status = 'active'
    )
  );

drop policy if exists "Providers read assigned order events" on public.customer_order_events;
create policy "Providers read assigned order events"
  on public.customer_order_events for select to authenticated
  using (
    exists (
      select 1
      from public.customer_orders o
      join public.registration_requests r on r.id = o.assigned_provider_id
      where o.order_id = customer_order_events.order_id
        and r.user_id = (select auth.uid())
        and r.role in ('merchant','doctor','technician')
        and r.status = 'active'
    )
  );
