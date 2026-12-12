-- Restaurant department administrator isolation.
-- Department admins are assigned later by the Dughry owner; no accounts are created here.
-- All row checks are category-scoped. Transportation and other departments remain owner-only.

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create or replace function private.is_department_admin(p_department_key text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select coalesce(
    auth.uid() is not null
    and (
      public.is_dughry_owner_admin()
      or (
        coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'department_admin'
        and exists (
          select 1
          from public.department_admin_assignments a
          where a.user_id = auth.uid()
            and a.department_key = p_department_key
            and a.is_active = true
        )
      )
    ),
    false
  );
$function$;
revoke all on function private.is_department_admin(text) from public, anon;
grant execute on function private.is_department_admin(text) to authenticated;

-- Keep the existing public compatibility helper, but remove SECURITY DEFINER.
create or replace function public.is_dughry_department_admin(p_department_key text)
returns boolean
language sql
stable
security invoker
set search_path = ''
as $function$
  select coalesce(private.is_department_admin(p_department_key), false);
$function$;
revoke all on function public.is_dughry_department_admin(text) from public, anon;
grant execute on function public.is_dughry_department_admin(text) to authenticated;

-- Providers: the directory carries the authoritative category key.
drop policy if exists dughry_owner_admin_guard on public.provider_directory;
create policy dughry_owner_admin_guard
on public.provider_directory as restrictive
for all to authenticated
using (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and category_key = 'restaurants'
  )
)
with check (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and category_key = 'restaurants'
  )
);

-- Dedicated department_admin claim does not satisfy legacy global-admin policies.
-- These permissive policies grant only the restaurant rows checked again by the restrictive guards.
drop policy if exists restaurant_department_admin_manage_directory on public.provider_directory;
create policy restaurant_department_admin_manage_directory
on public.provider_directory for all to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and category_key = 'restaurants'
)
with check (
  coalesce((select private.is_department_admin('restaurants')), false)
  and category_key = 'restaurants'
);

-- Applications are linked one-to-one to provider_directory by id/provider_id.
drop policy if exists dughry_owner_admin_guard on public.registration_requests;
create policy dughry_owner_admin_guard
on public.registration_requests as restrictive
for all to authenticated
using (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and exists (
      select 1 from public.provider_directory d
      where d.provider_id = registration_requests.id
        and d.category_key = 'restaurants'
    )
  )
)
with check (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and exists (
      select 1 from public.provider_directory d
      where d.provider_id = registration_requests.id
        and d.category_key = 'restaurants'
    )
  )
);

drop policy if exists restaurant_department_admin_manage_applications on public.registration_requests;
create policy restaurant_department_admin_manage_applications
on public.registration_requests for all to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and exists (
    select 1 from public.provider_directory d
    where d.provider_id = registration_requests.id
      and d.category_key = 'restaurants'
  )
)
with check (
  coalesce((select private.is_department_admin('restaurants')), false)
  and exists (
    select 1 from public.provider_directory d
    where d.provider_id = registration_requests.id
      and d.category_key = 'restaurants'
  )
);

-- Restaurant catalog items only; a manager cannot reclassify an item into another department.
drop policy if exists dughry_owner_admin_guard on public.provider_catalog_items;
create policy dughry_owner_admin_guard
on public.provider_catalog_items as restrictive
for all to authenticated
using (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and category_key = 'restaurants'
    and exists (
      select 1 from public.provider_directory d
      where d.provider_id = provider_catalog_items.provider_id
        and d.category_key = 'restaurants'
    )
  )
)
with check (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and category_key = 'restaurants'
    and exists (
      select 1 from public.provider_directory d
      where d.provider_id = provider_catalog_items.provider_id
        and d.category_key = 'restaurants'
    )
  )
);

drop policy if exists restaurant_department_admin_manage_catalog on public.provider_catalog_items;
create policy restaurant_department_admin_manage_catalog
on public.provider_catalog_items for all to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and category_key = 'restaurants'
  and exists (
    select 1 from public.provider_directory d
    where d.provider_id = provider_catalog_items.provider_id
      and d.category_key = 'restaurants'
  )
)
with check (
  coalesce((select private.is_department_admin('restaurants')), false)
  and category_key = 'restaurants'
  and exists (
    select 1 from public.provider_directory d
    where d.provider_id = provider_catalog_items.provider_id
      and d.category_key = 'restaurants'
  )
);

-- Orders: restaurant managers can monitor only. Order acceptance/rejection remains with the restaurant.
drop policy if exists dughry_owner_admin_guard on public.customer_orders;
create policy dughry_owner_admin_guard
on public.customer_orders as restrictive
for select to authenticated
using (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and exists (
      select 1 from public.provider_directory d
      where d.provider_id = customer_orders.assigned_provider_id
        and d.category_key = 'restaurants'
    )
  )
);
create policy customer_orders_owner_only_admin_write_update
on public.customer_orders as restrictive
for update to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy customer_orders_owner_only_admin_write_insert
on public.customer_orders as restrictive
for insert to authenticated
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy customer_orders_owner_only_admin_write_delete
on public.customer_orders as restrictive
for delete to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));

drop policy if exists restaurant_department_admin_read_orders on public.customer_orders;
create policy restaurant_department_admin_read_orders
on public.customer_orders for select to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and exists (
    select 1 from public.provider_directory d
    where d.provider_id = customer_orders.assigned_provider_id
      and d.category_key = 'restaurants'
  )
);

-- Child order records inherit department scope through the parent order.
drop policy if exists dughry_owner_admin_guard on public.customer_order_items;
create policy dughry_owner_admin_guard
on public.customer_order_items as restrictive
for select to authenticated
using (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and exists (
      select 1 from public.customer_orders o
      join public.provider_directory d on d.provider_id = o.assigned_provider_id
      where o.order_id = customer_order_items.order_id
        and d.category_key = 'restaurants'
    )
  )
);
create policy customer_order_items_owner_only_admin_write_update
on public.customer_order_items as restrictive
for update to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy customer_order_items_owner_only_admin_write_insert
on public.customer_order_items as restrictive
for insert to authenticated
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy customer_order_items_owner_only_admin_write_delete
on public.customer_order_items as restrictive
for delete to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));

drop policy if exists restaurant_department_admin_read_order_items on public.customer_order_items;
create policy restaurant_department_admin_read_order_items
on public.customer_order_items for select to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and exists (
    select 1 from public.customer_orders o
    join public.provider_directory d on d.provider_id = o.assigned_provider_id
    where o.order_id = customer_order_items.order_id
      and d.category_key = 'restaurants'
  )
);

drop policy if exists dughry_owner_admin_guard on public.customer_order_events;
create policy dughry_owner_admin_guard
on public.customer_order_events as restrictive
for select to authenticated
using (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and exists (
      select 1 from public.customer_orders o
      join public.provider_directory d on d.provider_id = o.assigned_provider_id
      where o.order_id = customer_order_events.order_id
        and d.category_key = 'restaurants'
    )
  )
);
create policy customer_order_events_owner_only_admin_write_update
on public.customer_order_events as restrictive
for update to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy customer_order_events_owner_only_admin_write_insert
on public.customer_order_events as restrictive
for insert to authenticated
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy customer_order_events_owner_only_admin_write_delete
on public.customer_order_events as restrictive
for delete to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));

drop policy if exists restaurant_department_admin_read_order_events on public.customer_order_events;
create policy restaurant_department_admin_read_order_events
on public.customer_order_events for select to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and exists (
    select 1 from public.customer_orders o
    join public.provider_directory d on d.provider_id = o.assigned_provider_id
    where o.order_id = customer_order_events.order_id
      and d.category_key = 'restaurants'
  )
);

drop policy if exists dughry_owner_admin_guard on public.customer_order_reviews;
create policy dughry_owner_admin_guard
on public.customer_order_reviews as restrictive
for select to authenticated
using (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and exists (
      select 1 from public.provider_directory d
      where d.provider_id = customer_order_reviews.provider_id
        and d.category_key = 'restaurants'
    )
  )
);
create policy customer_order_reviews_owner_only_admin_write_update
on public.customer_order_reviews as restrictive
for update to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy customer_order_reviews_owner_only_admin_write_insert
on public.customer_order_reviews as restrictive
for insert to authenticated
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy customer_order_reviews_owner_only_admin_write_delete
on public.customer_order_reviews as restrictive
for delete to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));

drop policy if exists restaurant_department_admin_read_reviews on public.customer_order_reviews;
create policy restaurant_department_admin_read_reviews
on public.customer_order_reviews for select to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and exists (
    select 1 from public.provider_directory d
    where d.provider_id = customer_order_reviews.provider_id
      and d.category_key = 'restaurants'
  )
);

-- Provider profile change requests may be reviewed only for restaurant providers.
drop policy if exists dughry_owner_admin_guard on public.provider_profile_change_requests;
create policy dughry_owner_admin_guard
on public.provider_profile_change_requests as restrictive
for all to authenticated
using (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and exists (
      select 1 from public.provider_directory d
      where d.provider_id = provider_profile_change_requests.provider_request_id
        and d.category_key = 'restaurants'
    )
  )
)
with check (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and exists (
      select 1 from public.provider_directory d
      where d.provider_id = provider_profile_change_requests.provider_request_id
        and d.category_key = 'restaurants'
    )
  )
);

-- Explicit permissive read grant for the restaurant manager; the restrictive guard above
-- still limits these rows to restaurant providers only.
drop policy if exists provider_financial_ledger_read_restaurant_admin
  on public.provider_financial_ledger;
create policy provider_financial_ledger_read_restaurant_admin
on public.provider_financial_ledger
for select to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and exists (
    select 1 from public.provider_directory d
    where d.provider_id = provider_financial_ledger.provider_id
      and d.category_key = 'restaurants'
  )
);

drop policy if exists restaurant_department_admin_review_profile_changes
  on public.provider_profile_change_requests;
create policy restaurant_department_admin_review_profile_changes
on public.provider_profile_change_requests for all to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and exists (
    select 1 from public.provider_directory d
    where d.provider_id = provider_profile_change_requests.provider_request_id
      and d.category_key = 'restaurants'
  )
)
with check (
  coalesce((select private.is_department_admin('restaurants')), false)
  and exists (
    select 1 from public.provider_directory d
    where d.provider_id = provider_profile_change_requests.provider_request_id
      and d.category_key = 'restaurants'
  )
);

-- Finance: restaurant manager may view restaurant ledger/closures, but cannot write or close accounts.
drop policy if exists dughry_owner_admin_guard on public.provider_financial_ledger;
create policy dughry_owner_admin_guard
on public.provider_financial_ledger as restrictive
for select to authenticated
using (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and exists (
      select 1 from public.provider_directory d
      where d.provider_id = provider_financial_ledger.provider_id
        and d.category_key = 'restaurants'
    )
  )
);
create policy provider_financial_ledger_owner_only_admin_write_update
on public.provider_financial_ledger as restrictive
for update to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy provider_financial_ledger_owner_only_admin_write_insert
on public.provider_financial_ledger as restrictive
for insert to authenticated
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy provider_financial_ledger_owner_only_admin_write_delete
on public.provider_financial_ledger as restrictive
for delete to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));

drop policy if exists provider_financial_closings_read_restaurant_admin
  on public.provider_financial_closings;
create policy provider_financial_closings_read_restaurant_admin
on public.provider_financial_closings
for select to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and exists (
    select 1 from public.provider_directory d
    where d.provider_id = provider_financial_closings.provider_id
      and d.category_key = 'restaurants'
  )
);

drop policy if exists restaurant_department_admin_read_notifications
  on public.in_app_notifications;
create policy restaurant_department_admin_read_notifications
on public.in_app_notifications for select to authenticated
using (
  coalesce((select private.is_department_admin('restaurants')), false)
  and audience = 'admin'
  and (
    coalesce(metadata ->> 'category_id', '') = 'restaurants'
    or (
      entity_table = 'customer_orders'
      and exists (
        select 1 from public.customer_orders o
        join public.provider_directory d on d.provider_id = o.assigned_provider_id
        where o.order_id = in_app_notifications.entity_id
          and d.category_key = 'restaurants'
      )
    )
  )
);

-- Admin inbox notifications: department admins only see restaurant-tagged notices.
drop policy if exists dughry_owner_admin_guard on public.in_app_notifications;
create policy dughry_owner_admin_guard
on public.in_app_notifications as restrictive
for select to authenticated
using (
  coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin')
  or coalesce((select public.is_dughry_owner_admin()), false)
  or (
    coalesce((select private.is_department_admin('restaurants')), false)
    and audience = 'admin'
    and (
      coalesce(metadata ->> 'category_id', '') = 'restaurants'
      or (
        entity_table = 'customer_orders'
        and exists (
          select 1 from public.provider_directory d
          where d.provider_id = (
            select o.assigned_provider_id from public.customer_orders o
            where o.order_id = in_app_notifications.entity_id
          )
          and d.category_key = 'restaurants'
        )
      )
    )
  )
);
create policy in_app_notifications_owner_only_admin_write_update
on public.in_app_notifications as restrictive
for update to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy in_app_notifications_owner_only_admin_write_insert
on public.in_app_notifications as restrictive
for insert to authenticated
with check (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
create policy in_app_notifications_owner_only_admin_write_delete
on public.in_app_notifications as restrictive
for delete to authenticated
using (coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') not in ('admin', 'department_admin') or coalesce((select public.is_dughry_owner_admin()), false));
