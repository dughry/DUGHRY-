create table if not exists public.customer_orders (
  order_id text primary key,
  created_at timestamptz not null default now(),
  governorate_ar text not null,
  summary_text text not null,
  total_amount numeric(12,2) not null check (total_amount > 0),
  status_text text not null default 'بانتظار الاستلام'
    check (status_text = any (array['بانتظار الاستلام','تم الاستلام','قيد التنفيذ','مكتمل','ملغي'])),
  latitude double precision,
  longitude double precision,
  constraint customer_orders_location_check check (
    (latitude is null and longitude is null) or
    (latitude between -90 and 90 and longitude between -180 and 180)
  ),
  constraint customer_orders_summary_check check (length(trim(summary_text)) between 1 and 300),
  constraint customer_orders_governorate_check check (length(trim(governorate_ar)) between 1 and 120)
);

create index if not exists customer_orders_created_at_idx
  on public.customer_orders (created_at desc);

alter table public.customer_orders enable row level security;

drop policy if exists "Public can submit customer orders" on public.customer_orders;
create policy "Public can submit customer orders"
  on public.customer_orders for insert to anon, authenticated
  with check (
    status_text = 'بانتظار الاستلام'
    and length(trim(order_id)) between 6 and 64
    and total_amount > 0
  );

drop policy if exists "Admins can read customer orders" on public.customer_orders;
create policy "Admins can read customer orders"
  on public.customer_orders for select to authenticated
  using ((select (auth.jwt() -> 'app_metadata' ->> 'role')) = 'admin');

drop policy if exists "Admins can update customer orders" on public.customer_orders;
create policy "Admins can update customer orders"
  on public.customer_orders for update to authenticated
  using ((select (auth.jwt() -> 'app_metadata' ->> 'role')) = 'admin')
  with check ((select (auth.jwt() -> 'app_metadata' ->> 'role')) = 'admin');

grant insert on public.customer_orders to anon, authenticated;
grant select, update on public.customer_orders to authenticated;

alter table public.in_app_notifications
  drop constraint if exists in_app_notifications_event_type_check;
alter table public.in_app_notifications
  add constraint in_app_notifications_event_type_check
  check (event_type = any (array['provider_registration','market_listing_pending','order_pending']));

create or replace function public.create_admin_in_app_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_role text;
  v_title text;
  v_body text;
  v_event_type text;
begin
  if TG_TABLE_NAME = 'registration_requests' then
    v_role := coalesce(to_jsonb(NEW)->>'role', 'مقدم خدمة');
    v_title := 'طلب تسجيل جديد';
    v_body := 'طلب تسجيل جديد (' || v_role || '): ' ||
      coalesce(to_jsonb(NEW)->>'full_name', 'بدون اسم');
    v_event_type := 'provider_registration';
    insert into public.in_app_notifications
      (event_type, title, body, entity_table, entity_id, audience, metadata)
    values
      (v_event_type, v_title, v_body, TG_TABLE_NAME,
       to_jsonb(NEW)->>'id', 'admin',
       jsonb_build_object('role', v_role, 'phone', to_jsonb(NEW)->>'phone'));
  elsif TG_TABLE_NAME = 'market_listings' then
    if coalesce(to_jsonb(NEW)->>'status', '') = 'pending' then
      v_title := 'إعلان جديد يحتاج مراجعة';
      v_body := 'إعلان جديد: ' || coalesce(to_jsonb(NEW)->>'title', 'بدون عنوان');
      v_event_type := 'market_listing_pending';
      insert into public.in_app_notifications
        (event_type, title, body, entity_table, entity_id, audience, metadata)
      values
        (v_event_type, v_title, v_body, TG_TABLE_NAME,
         to_jsonb(NEW)->>'id', 'admin',
         jsonb_build_object('category', to_jsonb(NEW)->>'category',
                            'governorate_ar', to_jsonb(NEW)->>'governorate_ar'));
    end if;
  elsif TG_TABLE_NAME = 'customer_orders' then
    v_title := 'طلب عميل جديد';
    v_body := 'طلب جديد رقم ' || coalesce(to_jsonb(NEW)->>'order_id', '');
    v_event_type := 'order_pending';
    insert into public.in_app_notifications
      (event_type, title, body, entity_table, entity_id, audience, metadata)
    values
      (v_event_type, v_title, v_body, TG_TABLE_NAME,
       to_jsonb(NEW)->>'order_id', 'admin',
       jsonb_build_object('governorate_ar', to_jsonb(NEW)->>'governorate_ar',
                          'total_amount', to_jsonb(NEW)->>'total_amount'));
  end if;
  return NEW;
end;
$function$;

drop trigger if exists customer_orders_admin_notification on public.customer_orders;
create trigger customer_orders_admin_notification
  after insert on public.customer_orders
  for each row execute function public.create_admin_in_app_notification();