-- DUGHRY commission settings: global default + provider-specific agreed rate.
create table if not exists public.dughry_commission_settings (
  singleton boolean primary key default true check (singleton),
  default_rate numeric(5,2) not null default 0 check (default_rate >= 0 and default_rate <= 100),
  updated_at timestamptz not null default now(),
  updated_by uuid
);
insert into public.dughry_commission_settings(singleton, default_rate)
values (true, 0)
on conflict (singleton) do nothing;

create table if not exists public.provider_commission_rates (
  provider_id text primary key references public.registration_requests(id) on delete cascade,
  rate numeric(5,2) not null check (rate >= 0 and rate <= 100),
  updated_at timestamptz not null default now(),
  updated_by uuid
);

alter table public.dughry_commission_settings enable row level security;
alter table public.provider_commission_rates enable row level security;
grant select, insert, update, delete on public.dughry_commission_settings to authenticated;
grant select, insert, update, delete on public.provider_commission_rates to authenticated;

drop policy if exists "Dughry admins read commission settings" on public.dughry_commission_settings;
create policy "Dughry admins read commission settings"
on public.dughry_commission_settings for select to authenticated
using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false));

drop policy if exists "Dughry admins manage commission settings" on public.dughry_commission_settings;
create policy "Dughry admins manage commission settings"
on public.dughry_commission_settings for all to authenticated
using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false));

drop policy if exists "Dughry admins read provider commission rates" on public.provider_commission_rates;
create policy "Dughry admins read provider commission rates"
on public.provider_commission_rates for select to authenticated
using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false));

drop policy if exists "Dughry admins manage provider commission rates" on public.provider_commission_rates;
create policy "Dughry admins manage provider commission rates"
on public.provider_commission_rates for all to authenticated
using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  and coalesce((select public.is_dughry_owner_admin()), false));

-- New orders snapshot the agreed provider rate (or global default) at checkout.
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
      sum(p.price * (e->>'quantity')::integer)::numeric(14,2) as group_total
    from jsonb_array_elements(p_items) e
    join public.provider_catalog_items p on p.id = (e->>'product_id')::uuid and p.status = 'active'
    group by p.provider_id order by p.provider_id
  loop
    v_order_id := p_order_id_prefix || '-' || substr(md5(v_group.provider_id), 1, 8);
    v_count := v_group.item_count;
    v_total := v_group.group_total;
    select coalesce(
      (select pr.rate from public.provider_commission_rates pr where pr.provider_id = v_group.provider_id),
      (select cs.default_rate from public.dughry_commission_settings cs where cs.singleton = true),
      0
    ) into v_rate;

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

-- Capture the ledger only after both sides confirm the cash payment.
create or replace function private.capture_provider_financial_ledger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_provider record;
  v_items jsonb;
begin
  if new.payment_status <> 'confirmed'
     or new.customer_paid_at is null
     or new.merchant_paid_at is null
     or new.customer_received_at is null
     or old.payment_status = 'confirmed'
     or new.assigned_provider_id is null then
    return new;
  end if;

  select r.id,r.full_name,coalesce(nullif(r.provider_type,''),r.role) as provider_role
    into v_provider
    from public.registration_requests r
    where r.id=new.assigned_provider_id and r.role in ('merchant','doctor','technician')
    limit 1;
  if not found then return new; end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'product_name',i.product_name,'quantity',i.quantity,
    'unit_price',i.unit_price,'line_total',i.line_total
  ) order by i.created_at),'[]'::jsonb)
  into v_items
  from public.customer_order_items i where i.order_id=new.order_id;

  insert into public.provider_financial_ledger (
    order_id,provider_id,provider_name,provider_role,service_summary,governorate_ar,
    service_value,dughry_rate,dughry_amount,completed_at,customer_full_name,items_snapshot,order_created_at
  ) values (
    new.order_id,v_provider.id,coalesce(v_provider.full_name,''),
    coalesce(v_provider.provider_role,'merchant'),coalesce(new.summary_text,''),
    coalesce(new.governorate_ar,''),new.total_amount,new.commission_rate,new.commission_amount,
    coalesce(new.merchant_paid_at,new.customer_paid_at),coalesce(new.customer_full_name,''),v_items,new.created_at
  ) on conflict(order_id) do nothing;
  return new;
end;
$function$;

drop trigger if exists customer_order_capture_financial_ledger on public.customer_orders;
create trigger customer_order_capture_financial_ledger
after update of payment_status on public.customer_orders
for each row
when (old.payment_status is distinct from new.payment_status and new.payment_status = 'confirmed')
execute function private.capture_provider_financial_ledger();

revoke all on function private.create_customer_orders_for_providers(text,text,double precision,double precision,text,jsonb) from public,anon;
grant execute on function private.create_customer_orders_for_providers(text,text,double precision,double precision,text,jsonb) to authenticated;
