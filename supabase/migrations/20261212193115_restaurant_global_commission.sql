-- Restaurant-only commission policy. Other provider categories keep the existing
-- global/provider-specific commission configuration.
create table if not exists public.restaurant_commission_settings (
  singleton boolean primary key default true check (singleton),
  commission_enabled boolean not null default false,
  commission_rate numeric(5,2) not null default 0
    check (commission_rate >= 0 and commission_rate <= 100),
  effective_at timestamptz,
  updated_at timestamptz not null default now(),
  updated_by uuid
);

insert into public.restaurant_commission_settings(singleton, commission_enabled, commission_rate)
values (true, false, 0)
on conflict (singleton) do nothing;

create table if not exists public.restaurant_commission_history (
  id bigint generated always as identity primary key,
  commission_enabled boolean not null,
  commission_rate numeric(5,2) not null
    check (commission_rate >= 0 and commission_rate <= 100),
  effective_at timestamptz,
  changed_at timestamptz not null default now(),
  changed_by uuid,
  note text
);

alter table public.restaurant_commission_settings enable row level security;
alter table public.restaurant_commission_history enable row level security;
grant select, insert, update, delete on public.restaurant_commission_settings to authenticated;
grant select, insert on public.restaurant_commission_history to authenticated;
grant usage, select on sequence public.restaurant_commission_history_id_seq to authenticated;

drop policy if exists "Dughry admins manage restaurant commission settings" on public.restaurant_commission_settings;
create policy "Dughry admins manage restaurant commission settings"
on public.restaurant_commission_settings for all to authenticated
using (
  coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false)
)
with check (
  coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false)
);

drop policy if exists "Dughry admins read restaurant commission history" on public.restaurant_commission_history;
create policy "Dughry admins read restaurant commission history"
on public.restaurant_commission_history for select to authenticated
using (
  coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false)
);

drop policy if exists "Dughry admins add restaurant commission history" on public.restaurant_commission_history;
create policy "Dughry admins add restaurant commission history"
on public.restaurant_commission_history for insert to authenticated
with check (
  coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false)
);

-- The checkout RPC stores the restaurant-wide rate snapshot on each new order.
create or replace function private.create_customer_orders_for_providers(
  p_order_id_prefix text,
  p_governorate_ar text,
  p_latitude double precision,
  p_longitude double precision,
  p_address_text text,
  p_items jsonb
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_profile public.customer_profiles%rowtype;
  v_group record;
  v_order_id text;
  v_count integer;
  v_total numeric(14,2);
  v_rate numeric(5,2);
  v_orders jsonb := '[]'::jsonb;
  v_now timestamptz := now();
begin
  if v_user_id is null then raise exception 'سجل الدخول بحساب العميل قبل تأكيد الطلب.'; end if;
  select * into v_profile from public.customer_profiles where user_id = v_user_id;
  if not found or v_profile.account_status = 'suspended' then raise exception 'حساب العميل غير متاح لإتمام الطلب.'; end if;
  if coalesce(btrim(p_order_id_prefix), '') = '' or coalesce(btrim(p_governorate_ar), '') = ''
     or char_length(p_governorate_ar) > 120 or coalesce(btrim(p_address_text), '') = '' then
    raise exception 'بيانات عنوان الطلب غير مكتملة.';
  end if;
  if (p_latitude is null) <> (p_longitude is null)
     or (p_latitude is not null and (p_latitude < -90 or p_latitude > 90 or p_longitude < -180 or p_longitude > 180)) then
    raise exception 'إحداثيات العنوان غير صحيحة.';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'الطلب لا يحتوي على منتجات.';
  end if;
  if exists (select 1 from jsonb_array_elements(p_items) e
    where coalesce(e->>'product_id','') = '' or coalesce((e->>'quantity')::integer, 0) < 1) then
    raise exception 'بيانات أحد المنتجات غير صحيحة.';
  end if;
  if exists (select 1 from jsonb_array_elements(p_items) e
    group by e->>'product_id' having count(*) > 1) then
    raise exception 'يوجد منتج مكرر في بيانات السلة.';
  end if;
  if (select count(*) from jsonb_array_elements(p_items) e
    join public.provider_catalog_items p on p.id = (e->>'product_id')::uuid and p.status = 'active'
    join public.registration_requests r on r.id = p.provider_id and r.role = 'merchant' and r.status = 'active'
    join public.provider_directory d on d.provider_id = r.id and d.status = 'active'
  ) <> jsonb_array_length(p_items) then
    raise exception 'أحد المنتجات لم يعد متاحًا أو أن التاجر غير نشط.';
  end if;

  for v_group in
    select p.provider_id, count(*)::integer as item_count,
      sum(p.price * (e->>'quantity')::integer)::numeric(14,2) as group_total,
      bool_and(p.category_key = 'restaurants') as is_restaurant_group
    from jsonb_array_elements(p_items) e
    join public.provider_catalog_items p on p.id = (e->>'product_id')::uuid and p.status = 'active'
    group by p.provider_id order by p.provider_id
  loop
    v_order_id := p_order_id_prefix || '-' || substr(md5(v_group.provider_id), 1, 8);
    v_count := v_group.item_count;
    v_total := v_group.group_total;

    if coalesce(v_group.is_restaurant_group, false) then
      select case
        when s.commission_enabled
          and s.effective_at is not null
          and v_now >= s.effective_at
        then s.commission_rate else 0 end
      into v_rate
      from public.restaurant_commission_settings s
      where s.singleton = true;
      v_rate := coalesce(v_rate, 0);
    else
      select coalesce(
        (select pr.rate from public.provider_commission_rates pr where pr.provider_id = v_group.provider_id),
        (select cs.default_rate from public.dughry_commission_settings cs where cs.singleton = true),
        0
      ) into v_rate;
    end if;

    insert into public.customer_orders (
      order_id, governorate_ar, summary_text, total_amount, status_text,
      latitude, longitude, customer_user_id, customer_full_name,
      customer_phone, address_text, admin_approval_status,
      assigned_provider_id, provider_confirmation_status,
      commission_rate, commission_amount
    ) values (
      v_order_id, p_governorate_ar,
      'طلب يحتوي على ' || v_count || ' صنف من دوجري',
      v_total, 'بانتظار الاستلام', p_latitude, p_longitude,
      v_user_id, v_profile.full_name, v_profile.phone, p_address_text,
      'pending', v_group.provider_id, 'pending',
      v_rate, round(v_total * v_rate / 100, 2)
    );

    insert into public.customer_order_items (
      order_id, product_id, product_name, category_id, unit_price, quantity, assigned_provider_id
    )
    select v_order_id, p.id::text, p.name, p.category_key, p.price,
      (e->>'quantity')::integer, p.provider_id
    from jsonb_array_elements(p_items) e
    join public.provider_catalog_items p
      on p.id = (e->>'product_id')::uuid and p.provider_id = v_group.provider_id and p.status = 'active';

    insert into public.customer_order_events (
      order_id, actor_user_id, actor_role, event_type, old_values, new_values, note
    ) values (
      v_order_id, v_user_id, 'customer', 'order_created', '{}'::jsonb,
      jsonb_build_object('status_text','بانتظار الاستلام','provider_id',v_group.provider_id,
        'total_amount',v_total,'commission_rate',v_rate,'commission_amount',round(v_total*v_rate/100,2)),
      'تم إنشاء الطلب وإرساله إلى التاجر.'
    );
    v_orders := v_orders || jsonb_build_array(jsonb_build_object(
      'order_id',v_order_id,'provider_id',v_group.provider_id,
      'items_count',v_count,'total_amount',v_total,'created_at',v_now,
      'commission_rate',v_rate,'commission_amount',round(v_total*v_rate/100,2)
    ));
  end loop;

  update public.customer_addresses set is_default=false,updated_at=v_now
    where user_id=v_user_id and is_default=true;
  insert into public.customer_addresses (
    user_id,label,governorate_ar,center_ar,address_text,latitude,longitude,is_default
  ) values (
    v_user_id,'عنوان طلب دوجري',p_governorate_ar,
    coalesce(nullif(btrim(v_profile.center_ar),''),'غير محدد'),
    p_address_text,p_latitude,p_longitude,true
  )
  on conflict (user_id,address_text) do update set
    governorate_ar=excluded.governorate_ar,center_ar=excluded.center_ar,
    latitude=excluded.latitude,longitude=excluded.longitude,is_default=true,updated_at=v_now;
  return jsonb_build_object('orders',v_orders,'orders_count',jsonb_array_length(v_orders));
end;
$function$;

revoke all on function private.create_customer_orders_for_providers(text,text,double precision,double precision,text,jsonb) from public,anon;
grant execute on function private.create_customer_orders_for_providers(text,text,double precision,double precision,text,jsonb) to authenticated;

-- Defense in depth: every restaurant line item refreshes its parent order's
-- rate snapshot from the single restaurant-wide policy, never provider overrides.
create or replace function private.apply_restaurant_commission_to_order_item()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_rate numeric(5,2) := 0;
begin
  if new.category_id <> 'restaurants' then
    return new;
  end if;

  select case
    when s.commission_enabled
      and s.effective_at is not null
      and now() >= s.effective_at
    then s.commission_rate else 0 end
  into v_rate
  from public.restaurant_commission_settings s
  where s.singleton = true;

  update public.customer_orders
  set commission_rate = coalesce(v_rate, 0),
      commission_amount = round(total_amount * coalesce(v_rate, 0) / 100, 2)
  where order_id = new.order_id;

  return new;
end;
$function$;

drop trigger if exists customer_order_item_restaurant_commission_snapshot on public.customer_order_items;
create trigger customer_order_item_restaurant_commission_snapshot
after insert on public.customer_order_items
for each row
execute function private.apply_restaurant_commission_to_order_item();
