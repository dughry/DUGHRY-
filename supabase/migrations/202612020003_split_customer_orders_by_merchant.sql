-- Split a mixed customer cart into one server-priced order per active merchant.
create or replace function public.create_customer_orders_for_providers(
  p_order_id_prefix text,
  p_governorate_ar text,
  p_latitude double precision,
  p_longitude double precision,
  p_address_text text,
  p_items jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_profile public.customer_profiles%rowtype;
  v_item jsonb;
  v_group record;
  v_order_id text;
  v_count integer;
  v_total numeric(14,2);
  v_orders jsonb := '[]'::jsonb;
  v_now timestamptz := now();
begin
  if v_user_id is null then
    raise exception 'سجل الدخول بحساب العميل قبل تأكيد الطلب.';
  end if;

  select * into v_profile
  from public.customer_profiles
  where user_id = v_user_id;

  if not found or v_profile.account_status = 'suspended' then
    raise exception 'حساب العميل غير متاح لإتمام الطلب.';
  end if;

  if coalesce(btrim(p_order_id_prefix), '') = ''
     or coalesce(btrim(p_governorate_ar), '') = ''
     or char_length(p_governorate_ar) > 120
     or coalesce(btrim(p_address_text), '') = '' then
    raise exception 'بيانات عنوان الطلب غير مكتملة.';
  end if;

  if (p_latitude is null) <> (p_longitude is null)
     or (p_latitude is not null and (p_latitude < -90 or p_latitude > 90
       or p_longitude < -180 or p_longitude > 180)) then
    raise exception 'إحداثيات العنوان غير صحيحة.';
  end if;

  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0 then
    raise exception 'الطلب لا يحتوي على منتجات.';
  end if;

  if exists (
    select 1 from jsonb_array_elements(p_items) e
    where coalesce(e->>'product_id','') = ''
       or coalesce((e->>'quantity')::integer, 0) < 1
  ) then
    raise exception 'بيانات أحد المنتجات غير صحيحة.';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(p_items) e
    group by e->>'product_id'
    having count(*) > 1
  ) then
    raise exception 'يوجد منتج مكرر في بيانات السلة.';
  end if;

  if (
    select count(*)
    from jsonb_array_elements(p_items) e
    join public.provider_catalog_items p
      on p.id = (e->>'product_id')::uuid
     and p.status = 'active'
    join public.registration_requests r
      on r.id = p.provider_id
     and r.role = 'merchant'
     and r.status = 'active'
    join public.provider_directory d
      on d.provider_id = r.id
     and d.status = 'active'
  ) <> jsonb_array_length(p_items) then
    raise exception 'أحد المنتجات لم يعد متاحًا أو أن التاجر غير نشط.';
  end if;

  for v_group in
    select p.provider_id,
           count(*)::integer as item_count,
           sum(p.price * (e->>'quantity')::integer)::numeric(14,2) as group_total
    from jsonb_array_elements(p_items) e
    join public.provider_catalog_items p
      on p.id = (e->>'product_id')::uuid
     and p.status = 'active'
    group by p.provider_id
    order by p.provider_id
  loop
    v_order_id := p_order_id_prefix || '-' || substr(md5(v_group.provider_id), 1, 8);
    v_count := v_group.item_count;
    v_total := v_group.group_total;

    insert into public.customer_orders (
      order_id, governorate_ar, summary_text, total_amount, status_text,
      latitude, longitude, customer_user_id, customer_full_name,
      customer_phone, address_text, admin_approval_status,
      assigned_provider_id, provider_confirmation_status
    ) values (
      v_order_id, p_governorate_ar,
      'طلب يحتوي على ' || v_count || ' صنف من دوجري',
      v_total, 'بانتظار الاستلام',
      p_latitude, p_longitude, v_user_id, v_profile.full_name,
      v_profile.phone, p_address_text, 'pending',
      v_group.provider_id, 'pending'
    );

    insert into public.customer_order_items (
      order_id, product_id, product_name, category_id, unit_price,
      quantity, line_total, assigned_provider_id
    )
    select v_order_id, p.id::text, p.name, p.category_key, p.price,
           (e->>'quantity')::integer,
           p.price * (e->>'quantity')::integer,
           p.provider_id
    from jsonb_array_elements(p_items) e
    join public.provider_catalog_items p
      on p.id = (e->>'product_id')::uuid
     and p.provider_id = v_group.provider_id
     and p.status = 'active';

    insert into public.customer_order_events (
      order_id, actor_user_id, actor_role, event_type, old_values, new_values, note
    ) values (
      v_order_id, v_user_id, 'customer', 'order_created', '{}'::jsonb,
      jsonb_build_object('status_text','بانتظار الاستلام','provider_id',v_group.provider_id,
                         'total_amount',v_total),
      'تم إنشاء الطلب وإرساله إلى التاجر.'
    );

    v_orders := v_orders || jsonb_build_array(jsonb_build_object(
      'order_id', v_order_id,
      'provider_id', v_group.provider_id,
      'items_count', v_count,
      'total_amount', v_total,
      'created_at', v_now
    ));
  end loop;

  if coalesce(btrim(p_address_text),'') <> '' then
    update public.customer_addresses
      set is_default = false, updated_at = v_now
      where user_id = v_user_id and is_default = true;

    insert into public.customer_addresses (
      user_id, label, governorate_ar, center_ar, address_text,
      latitude, longitude, is_default
    ) values (
      v_user_id, 'عنوان طلب دوجري', p_governorate_ar,
      coalesce(nullif(btrim(v_profile.center_ar), ''), 'غير محدد'),
      p_address_text, p_latitude, p_longitude, true
    )
    on conflict (user_id, address_text) do update set
      governorate_ar = excluded.governorate_ar,
      center_ar = excluded.center_ar,
      latitude = excluded.latitude,
      longitude = excluded.longitude,
      is_default = true,
      updated_at = v_now;
  end if;

  return jsonb_build_object('orders', v_orders, 'orders_count', jsonb_array_length(v_orders));
end;
$function$;

revoke all on function public.create_customer_orders_for_providers(text,text,double precision,double precision,text,jsonb) from public, anon;
grant execute on function public.create_customer_orders_for_providers(text,text,double precision,double precision,text,jsonb) to authenticated;
