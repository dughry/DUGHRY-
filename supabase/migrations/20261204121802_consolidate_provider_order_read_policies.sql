begin;
-- Replace Google-only provider read policies with owner checks for all authenticated provider accounts.
drop policy if exists provider_email_read_assigned_orders on public.customer_orders;
drop policy if exists "Providers read assigned customer orders" on public.customer_orders;
create policy "Providers read assigned customer orders" on public.customer_orders
  for select to authenticated using (exists (
    select 1 from public.registration_requests r
    where r.id=customer_orders.assigned_provider_id
      and r.user_id=(select auth.uid())
      and r.role in ('merchant','doctor','technician') and r.status='active'
  ));

drop policy if exists provider_email_read_assigned_order_items on public.customer_order_items;
drop policy if exists "Providers read assigned order items" on public.customer_order_items;
create policy "Providers read assigned order items" on public.customer_order_items
  for select to authenticated using (exists (
    select 1 from public.customer_orders o
    join public.registration_requests r on r.id=o.assigned_provider_id
    where o.order_id=customer_order_items.order_id
      and r.user_id=(select auth.uid())
      and r.role in ('merchant','doctor','technician') and r.status='active'
  ));

drop policy if exists provider_email_read_assigned_order_events on public.customer_order_events;
drop policy if exists "Providers read assigned order events" on public.customer_order_events;
create policy "Providers read assigned order events" on public.customer_order_events
  for select to authenticated using (exists (
    select 1 from public.customer_orders o
    join public.registration_requests r on r.id=o.assigned_provider_id
    where o.order_id=customer_order_events.order_id
      and r.user_id=(select auth.uid())
      and r.role in ('merchant','doctor','technician') and r.status='active'
  ));

drop policy if exists provider_email_read_own_application on public.registration_requests;
drop policy if exists "Providers can read own application" on public.registration_requests;
create policy "Providers can read own application" on public.registration_requests
  for select to authenticated using (
    (select auth.uid()) is not null
    and user_id=(select auth.uid())
    and role in ('merchant','doctor','technician')
  );

drop policy if exists provider_financial_ledger_admin_read on public.provider_financial_ledger;
drop policy if exists provider_financial_ledger_provider_read_own on public.provider_financial_ledger;
drop policy if exists provider_financial_ledger_read_account on public.provider_financial_ledger;
create policy provider_financial_ledger_read_account on public.provider_financial_ledger
  for select to authenticated using (
    public.is_dughry_owner_admin()
    or exists (
      select 1 from public.registration_requests r
      where r.id=provider_financial_ledger.provider_id
        and r.user_id=(select auth.uid())
        and r.role in ('merchant','doctor','technician')
    )
  );
commit;