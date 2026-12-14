begin;

create table if not exists public.electrical_appliances_commission_settings (like public.clothing_commission_settings including all);
create table if not exists public.electrical_appliances_provider_commission_rates (like public.clothing_provider_commission_rates including all);
alter table public.electrical_appliances_provider_commission_rates drop constraint if exists electrical_appliances_provider_commission_rates_provider_id_fkey;
alter table public.electrical_appliances_provider_commission_rates add constraint electrical_appliances_provider_commission_rates_provider_id_fkey foreign key (provider_id) references public.registration_requests(id) on delete cascade;
alter table public.electrical_appliances_commission_settings enable row level security;
alter table public.electrical_appliances_provider_commission_rates enable row level security;
grant select, insert, update, delete on public.electrical_appliances_commission_settings, public.electrical_appliances_provider_commission_rates to authenticated;
drop policy if exists "Dughry admins manage electrical_appliances commission settings" on public.electrical_appliances_commission_settings;
create policy "Dughry admins manage electrical_appliances commission settings" on public.electrical_appliances_commission_settings
for all to authenticated
using (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false));
drop policy if exists "Dughry admins manage electrical_appliances provider commission rates" on public.electrical_appliances_provider_commission_rates;
create policy "Dughry admins manage electrical_appliances provider commission rates" on public.electrical_appliances_provider_commission_rates
for all to authenticated
using (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false));
insert into public.electrical_appliances_commission_settings(singleton,commission_enabled,commission_rate) values(true,false,0) on conflict(singleton) do nothing;
CREATE OR REPLACE FUNCTION public.review_electrical_appliances_order(p_order_id text, p_decision text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_order public.customer_orders%rowtype;
  v_provider_user_id uuid;
  v_note text;
begin
  if auth.uid() is null
     or not coalesce((select public.is_dughry_owner_admin()), false) then
    raise exception 'غير مصرح بمراجعة طلبات الأجهزة الكهربائية'
      using errcode = '42501';
  end if;
  if p_decision is null or p_decision not in ('approved', 'rejected') then
    raise exception 'قرار المراجعة غير صحيح'
      using errcode = '22023';
  end if;

  select o.* into v_order
  from public.customer_orders o
  join public.registration_requests r on r.id = o.assigned_provider_id
  left join public.provider_directory d on d.provider_id = o.assigned_provider_id
  where o.order_id = p_order_id
    and (
      d.category_key = 'electrical_appliances'
      or coalesce(r.provider_type, '') = 'electricalApplianceShopOwner'
    )
  for update of o;

  if not found then
    raise exception 'الطلب غير موجود ضمن طلبات الأجهزة الكهربائية.';
  end if;
  if coalesce(v_order.admin_approval_status, 'pending') <> 'pending' then
    raise exception 'تمت مراجعة هذا الطلب من قبل.';
  end if;
  if p_decision = 'approved'
     and coalesce(v_order.provider_confirmation_status, 'pending') <> 'confirmed' then
    raise exception 'لا يمكن اعتماد الطلب قبل موافقة متجر الأجهزة الكهربائية عليه.';
  end if;
  if p_decision = 'rejected'
     and (
       coalesce(v_order.preparation_status, 'not_started') <> 'not_started'
       or coalesce(v_order.delivery_status, 'not_started') <> 'not_started'
     ) then
    raise exception 'لا يمكن رفض طلب بدأ المتجر في تجهيزه أو توصيله.';
  end if;

  v_note := case
    when p_decision = 'approved'
      then 'وافقت إدارة دوجري على طلب الأجهزة الكهربائية. يمكن للمتجر استكمال دورة الطلب.'
    else 'رفضت إدارة دوجري طلب الأجهزة الكهربائية.'
  end;

  update public.customer_orders
  set admin_approval_status = p_decision,
      status_text = case
        when p_decision = 'rejected' then 'رفضت الإدارة الطلب'
        when v_order.payment_status = 'confirmed' then 'تم التسليم وتأكيد الدفع'
        when v_order.customer_received_at is not null then 'تم التسليم'
        when v_order.delivery_status = 'delivered' then 'مكتمل'
        when v_order.delivery_status = 'out_for_delivery'
          or v_order.preparation_status in ('preparing', 'ready') then 'قيد التنفيذ'
        else 'تم الاستلام'
      end
  where order_id = p_order_id
  returning * into v_order;

  -- customer_orders_history_update records the authenticated admin change once.
  if v_order.customer_user_id is not null then
    insert into public.in_app_notifications (
      event_type, title, body, entity_table, entity_id,
      audience, recipient_user_id, metadata
    ) values (
      'order_status_update', 'تحديث طلب الأجهزة الكهربائية', v_note,
      'customer_orders', p_order_id, 'user', v_order.customer_user_id,
      jsonb_build_object('category_id', 'electrical_appliances', 'order_id', p_order_id, 'status', p_decision)
    );
  end if;

  select r.user_id into v_provider_user_id
  from public.registration_requests r
  where r.id = v_order.assigned_provider_id
    and r.role = 'merchant';

  if v_provider_user_id is not null then
    insert into public.in_app_notifications (
      event_type, title, body, entity_table, entity_id,
      audience, recipient_user_id, metadata
    ) values (
      'order_status_update', 'مراجعة طلب متجرك', v_note,
      'customer_orders', p_order_id, 'user', v_provider_user_id,
      jsonb_build_object('category_id', 'electrical_appliances', 'order_id', p_order_id, 'status', p_decision)
    );
  end if;

  return jsonb_build_object(
    'order_id', p_order_id,
    'decision', p_decision,
    'admin_approval_status', v_order.admin_approval_status,
    'status_text', v_order.status_text
  );
end;
$function$;
CREATE OR REPLACE FUNCTION public.close_electrical_appliances_financial_period(p_period_type text, p_period_start date)
 RETURNS integer
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_period_end date;
  v_inserted integer := 0;
begin
  if auth.uid() is null
     or not coalesce((select public.is_dughry_owner_admin()), false) then
    raise exception 'غير مصرح بإقفال حسابات الأجهزة الكهربائية المالية'
      using errcode = '42501';
  end if;
  if p_period_start is null
     or p_period_type is null
     or p_period_type not in ('daily', 'weekly') then
    raise exception 'نوع أو تاريخ الإقفال غير صحيح'
      using errcode = '22023';
  end if;
  if p_period_type = 'daily' then
    v_period_end := p_period_start;
  else
    if extract(dow from p_period_start) <> 6 then
      raise exception 'بداية الأسبوع المالي يجب أن تكون يوم السبت'
        using errcode = '22023';
    end if;
    v_period_end := p_period_start + 6;
  end if;

  insert into public.provider_financial_closings (
    period_type, period_start, period_end,
    provider_id, provider_name, provider_role,
    completed_orders, service_value_total, dughry_commission_total,
    confirmed_paid_orders, confirmed_paid_service_value_total,
    confirmed_paid_dughry_commission_total,
    unpaid_orders, unpaid_service_value_total, unpaid_dughry_commission_total,
    failed_payment_orders, failed_service_value_total, failed_dughry_commission_total,
    closed_by
  )
  select
    p_period_type, p_period_start, v_period_end,
    l.provider_id, l.provider_name, l.provider_role,
    count(*)::integer,
    coalesce(sum(l.service_value), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'confirmed')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'confirmed'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'confirmed'), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'unpaid')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'unpaid'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'unpaid'), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'failed')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'failed'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'failed'), 0)::numeric(12,2),
    (select auth.uid())
  from public.provider_financial_ledger l
  join public.customer_orders o on o.order_id = l.order_id
  join public.registration_requests r on r.id = l.provider_id
  left join public.provider_directory d on d.provider_id = l.provider_id
  where (
      coalesce(r.provider_type, '') = 'electricalApplianceShopOwner'
      or d.category_key = 'electrical_appliances'
    )
    and o.admin_approval_status = 'approved'
    and (timezone('Africa/Cairo', l.completed_at))::date
      between p_period_start and v_period_end
  group by l.provider_id, l.provider_name, l.provider_role
  on conflict (provider_id, period_type, period_start) do nothing;

  get diagnostics v_inserted = row_count;
  return v_inserted;
end;
$function$;
grant execute on function public.review_electrical_appliances_order(text,text) to authenticated;
grant execute on function public.close_electrical_appliances_financial_period(text,date) to authenticated;

create table if not exists public.spare_parts_commission_settings (like public.clothing_commission_settings including all);
create table if not exists public.spare_parts_provider_commission_rates (like public.clothing_provider_commission_rates including all);
alter table public.spare_parts_provider_commission_rates drop constraint if exists spare_parts_provider_commission_rates_provider_id_fkey;
alter table public.spare_parts_provider_commission_rates add constraint spare_parts_provider_commission_rates_provider_id_fkey foreign key (provider_id) references public.registration_requests(id) on delete cascade;
alter table public.spare_parts_commission_settings enable row level security;
alter table public.spare_parts_provider_commission_rates enable row level security;
grant select, insert, update, delete on public.spare_parts_commission_settings, public.spare_parts_provider_commission_rates to authenticated;
drop policy if exists "Dughry admins manage spare_parts commission settings" on public.spare_parts_commission_settings;
create policy "Dughry admins manage spare_parts commission settings" on public.spare_parts_commission_settings
for all to authenticated
using (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false));
drop policy if exists "Dughry admins manage spare_parts provider commission rates" on public.spare_parts_provider_commission_rates;
create policy "Dughry admins manage spare_parts provider commission rates" on public.spare_parts_provider_commission_rates
for all to authenticated
using (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false));
insert into public.spare_parts_commission_settings(singleton,commission_enabled,commission_rate) values(true,false,0) on conflict(singleton) do nothing;
CREATE OR REPLACE FUNCTION public.review_spare_parts_order(p_order_id text, p_decision text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_order public.customer_orders%rowtype;
  v_provider_user_id uuid;
  v_note text;
begin
  if auth.uid() is null
     or not coalesce((select public.is_dughry_owner_admin()), false) then
    raise exception 'غير مصرح بمراجعة طلبات قطع الغيار'
      using errcode = '42501';
  end if;
  if p_decision is null or p_decision not in ('approved', 'rejected') then
    raise exception 'قرار المراجعة غير صحيح'
      using errcode = '22023';
  end if;

  select o.* into v_order
  from public.customer_orders o
  join public.registration_requests r on r.id = o.assigned_provider_id
  left join public.provider_directory d on d.provider_id = o.assigned_provider_id
  where o.order_id = p_order_id
    and (
      d.category_key = 'spare_parts'
      or coalesce(r.provider_type, '') = 'sparePartsShopOwner'
    )
  for update of o;

  if not found then
    raise exception 'الطلب غير موجود ضمن طلبات قطع الغيار.';
  end if;
  if coalesce(v_order.admin_approval_status, 'pending') <> 'pending' then
    raise exception 'تمت مراجعة هذا الطلب من قبل.';
  end if;
  if p_decision = 'approved'
     and coalesce(v_order.provider_confirmation_status, 'pending') <> 'confirmed' then
    raise exception 'لا يمكن اعتماد الطلب قبل موافقة متجر قطع الغيار عليه.';
  end if;
  if p_decision = 'rejected'
     and (
       coalesce(v_order.preparation_status, 'not_started') <> 'not_started'
       or coalesce(v_order.delivery_status, 'not_started') <> 'not_started'
     ) then
    raise exception 'لا يمكن رفض طلب بدأ المتجر في تجهيزه أو توصيله.';
  end if;

  v_note := case
    when p_decision = 'approved'
      then 'وافقت إدارة دوجري على طلب قطع الغيار. يمكن للمتجر استكمال دورة الطلب.'
    else 'رفضت إدارة دوجري طلب قطع الغيار.'
  end;

  update public.customer_orders
  set admin_approval_status = p_decision,
      status_text = case
        when p_decision = 'rejected' then 'رفضت الإدارة الطلب'
        when v_order.payment_status = 'confirmed' then 'تم التسليم وتأكيد الدفع'
        when v_order.customer_received_at is not null then 'تم التسليم'
        when v_order.delivery_status = 'delivered' then 'مكتمل'
        when v_order.delivery_status = 'out_for_delivery'
          or v_order.preparation_status in ('preparing', 'ready') then 'قيد التنفيذ'
        else 'تم الاستلام'
      end
  where order_id = p_order_id
  returning * into v_order;

  -- customer_orders_history_update records the authenticated admin change once.
  if v_order.customer_user_id is not null then
    insert into public.in_app_notifications (
      event_type, title, body, entity_table, entity_id,
      audience, recipient_user_id, metadata
    ) values (
      'order_status_update', 'تحديث طلب قطع الغيار', v_note,
      'customer_orders', p_order_id, 'user', v_order.customer_user_id,
      jsonb_build_object('category_id', 'spare_parts', 'order_id', p_order_id, 'status', p_decision)
    );
  end if;

  select r.user_id into v_provider_user_id
  from public.registration_requests r
  where r.id = v_order.assigned_provider_id
    and r.role = 'merchant';

  if v_provider_user_id is not null then
    insert into public.in_app_notifications (
      event_type, title, body, entity_table, entity_id,
      audience, recipient_user_id, metadata
    ) values (
      'order_status_update', 'مراجعة طلب متجرك', v_note,
      'customer_orders', p_order_id, 'user', v_provider_user_id,
      jsonb_build_object('category_id', 'spare_parts', 'order_id', p_order_id, 'status', p_decision)
    );
  end if;

  return jsonb_build_object(
    'order_id', p_order_id,
    'decision', p_decision,
    'admin_approval_status', v_order.admin_approval_status,
    'status_text', v_order.status_text
  );
end;
$function$;
CREATE OR REPLACE FUNCTION public.close_spare_parts_financial_period(p_period_type text, p_period_start date)
 RETURNS integer
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_period_end date;
  v_inserted integer := 0;
begin
  if auth.uid() is null
     or not coalesce((select public.is_dughry_owner_admin()), false) then
    raise exception 'غير مصرح بإقفال حسابات قطع الغيار المالية'
      using errcode = '42501';
  end if;
  if p_period_start is null
     or p_period_type is null
     or p_period_type not in ('daily', 'weekly') then
    raise exception 'نوع أو تاريخ الإقفال غير صحيح'
      using errcode = '22023';
  end if;
  if p_period_type = 'daily' then
    v_period_end := p_period_start;
  else
    if extract(dow from p_period_start) <> 6 then
      raise exception 'بداية الأسبوع المالي يجب أن تكون يوم السبت'
        using errcode = '22023';
    end if;
    v_period_end := p_period_start + 6;
  end if;

  insert into public.provider_financial_closings (
    period_type, period_start, period_end,
    provider_id, provider_name, provider_role,
    completed_orders, service_value_total, dughry_commission_total,
    confirmed_paid_orders, confirmed_paid_service_value_total,
    confirmed_paid_dughry_commission_total,
    unpaid_orders, unpaid_service_value_total, unpaid_dughry_commission_total,
    failed_payment_orders, failed_service_value_total, failed_dughry_commission_total,
    closed_by
  )
  select
    p_period_type, p_period_start, v_period_end,
    l.provider_id, l.provider_name, l.provider_role,
    count(*)::integer,
    coalesce(sum(l.service_value), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'confirmed')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'confirmed'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'confirmed'), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'unpaid')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'unpaid'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'unpaid'), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'failed')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'failed'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'failed'), 0)::numeric(12,2),
    (select auth.uid())
  from public.provider_financial_ledger l
  join public.customer_orders o on o.order_id = l.order_id
  join public.registration_requests r on r.id = l.provider_id
  left join public.provider_directory d on d.provider_id = l.provider_id
  where (
      coalesce(r.provider_type, '') = 'sparePartsShopOwner'
      or d.category_key = 'spare_parts'
    )
    and o.admin_approval_status = 'approved'
    and (timezone('Africa/Cairo', l.completed_at))::date
      between p_period_start and v_period_end
  group by l.provider_id, l.provider_name, l.provider_role
  on conflict (provider_id, period_type, period_start) do nothing;

  get diagnostics v_inserted = row_count;
  return v_inserted;
end;
$function$;
grant execute on function public.review_spare_parts_order(text,text) to authenticated;
grant execute on function public.close_spare_parts_financial_period(text,date) to authenticated;

create table if not exists public.home_tools_commission_settings (like public.clothing_commission_settings including all);
create table if not exists public.home_tools_provider_commission_rates (like public.clothing_provider_commission_rates including all);
alter table public.home_tools_provider_commission_rates drop constraint if exists home_tools_provider_commission_rates_provider_id_fkey;
alter table public.home_tools_provider_commission_rates add constraint home_tools_provider_commission_rates_provider_id_fkey foreign key (provider_id) references public.registration_requests(id) on delete cascade;
alter table public.home_tools_commission_settings enable row level security;
alter table public.home_tools_provider_commission_rates enable row level security;
grant select, insert, update, delete on public.home_tools_commission_settings, public.home_tools_provider_commission_rates to authenticated;
drop policy if exists "Dughry admins manage home_tools commission settings" on public.home_tools_commission_settings;
create policy "Dughry admins manage home_tools commission settings" on public.home_tools_commission_settings
for all to authenticated
using (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false));
drop policy if exists "Dughry admins manage home_tools provider commission rates" on public.home_tools_provider_commission_rates;
create policy "Dughry admins manage home_tools provider commission rates" on public.home_tools_provider_commission_rates
for all to authenticated
using (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false))
with check (coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin' and coalesce((select public.is_dughry_owner_admin()), false));
insert into public.home_tools_commission_settings(singleton,commission_enabled,commission_rate) values(true,false,0) on conflict(singleton) do nothing;
CREATE OR REPLACE FUNCTION public.review_home_tools_order(p_order_id text, p_decision text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_order public.customer_orders%rowtype;
  v_provider_user_id uuid;
  v_note text;
begin
  if auth.uid() is null
     or not coalesce((select public.is_dughry_owner_admin()), false) then
    raise exception 'غير مصرح بمراجعة طلبات الأدوات والمستلزمات المنزلية'
      using errcode = '42501';
  end if;
  if p_decision is null or p_decision not in ('approved', 'rejected') then
    raise exception 'قرار المراجعة غير صحيح'
      using errcode = '22023';
  end if;

  select o.* into v_order
  from public.customer_orders o
  join public.registration_requests r on r.id = o.assigned_provider_id
  left join public.provider_directory d on d.provider_id = o.assigned_provider_id
  where o.order_id = p_order_id
    and (
      d.category_key = 'home_tools'
      or coalesce(r.provider_type, '') = 'homeToolsShopOwner'
    )
  for update of o;

  if not found then
    raise exception 'الطلب غير موجود ضمن طلبات الأدوات والمستلزمات المنزلية.';
  end if;
  if coalesce(v_order.admin_approval_status, 'pending') <> 'pending' then
    raise exception 'تمت مراجعة هذا الطلب من قبل.';
  end if;
  if p_decision = 'approved'
     and coalesce(v_order.provider_confirmation_status, 'pending') <> 'confirmed' then
    raise exception 'لا يمكن اعتماد الطلب قبل موافقة متجر الأدوات والمستلزمات المنزلية عليه.';
  end if;
  if p_decision = 'rejected'
     and (
       coalesce(v_order.preparation_status, 'not_started') <> 'not_started'
       or coalesce(v_order.delivery_status, 'not_started') <> 'not_started'
     ) then
    raise exception 'لا يمكن رفض طلب بدأ المتجر في تجهيزه أو توصيله.';
  end if;

  v_note := case
    when p_decision = 'approved'
      then 'وافقت إدارة دوجري على طلب الأدوات والمستلزمات المنزلية. يمكن للمتجر استكمال دورة الطلب.'
    else 'رفضت إدارة دوجري طلب الأدوات والمستلزمات المنزلية.'
  end;

  update public.customer_orders
  set admin_approval_status = p_decision,
      status_text = case
        when p_decision = 'rejected' then 'رفضت الإدارة الطلب'
        when v_order.payment_status = 'confirmed' then 'تم التسليم وتأكيد الدفع'
        when v_order.customer_received_at is not null then 'تم التسليم'
        when v_order.delivery_status = 'delivered' then 'مكتمل'
        when v_order.delivery_status = 'out_for_delivery'
          or v_order.preparation_status in ('preparing', 'ready') then 'قيد التنفيذ'
        else 'تم الاستلام'
      end
  where order_id = p_order_id
  returning * into v_order;

  -- customer_orders_history_update records the authenticated admin change once.
  if v_order.customer_user_id is not null then
    insert into public.in_app_notifications (
      event_type, title, body, entity_table, entity_id,
      audience, recipient_user_id, metadata
    ) values (
      'order_status_update', 'تحديث طلب الأدوات والمستلزمات المنزلية', v_note,
      'customer_orders', p_order_id, 'user', v_order.customer_user_id,
      jsonb_build_object('category_id', 'home_tools', 'order_id', p_order_id, 'status', p_decision)
    );
  end if;

  select r.user_id into v_provider_user_id
  from public.registration_requests r
  where r.id = v_order.assigned_provider_id
    and r.role = 'merchant';

  if v_provider_user_id is not null then
    insert into public.in_app_notifications (
      event_type, title, body, entity_table, entity_id,
      audience, recipient_user_id, metadata
    ) values (
      'order_status_update', 'مراجعة طلب متجرك', v_note,
      'customer_orders', p_order_id, 'user', v_provider_user_id,
      jsonb_build_object('category_id', 'home_tools', 'order_id', p_order_id, 'status', p_decision)
    );
  end if;

  return jsonb_build_object(
    'order_id', p_order_id,
    'decision', p_decision,
    'admin_approval_status', v_order.admin_approval_status,
    'status_text', v_order.status_text
  );
end;
$function$;
CREATE OR REPLACE FUNCTION public.close_home_tools_financial_period(p_period_type text, p_period_start date)
 RETURNS integer
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_period_end date;
  v_inserted integer := 0;
begin
  if auth.uid() is null
     or not coalesce((select public.is_dughry_owner_admin()), false) then
    raise exception 'غير مصرح بإقفال حسابات الأدوات والمستلزمات المنزلية المالية'
      using errcode = '42501';
  end if;
  if p_period_start is null
     or p_period_type is null
     or p_period_type not in ('daily', 'weekly') then
    raise exception 'نوع أو تاريخ الإقفال غير صحيح'
      using errcode = '22023';
  end if;
  if p_period_type = 'daily' then
    v_period_end := p_period_start;
  else
    if extract(dow from p_period_start) <> 6 then
      raise exception 'بداية الأسبوع المالي يجب أن تكون يوم السبت'
        using errcode = '22023';
    end if;
    v_period_end := p_period_start + 6;
  end if;

  insert into public.provider_financial_closings (
    period_type, period_start, period_end,
    provider_id, provider_name, provider_role,
    completed_orders, service_value_total, dughry_commission_total,
    confirmed_paid_orders, confirmed_paid_service_value_total,
    confirmed_paid_dughry_commission_total,
    unpaid_orders, unpaid_service_value_total, unpaid_dughry_commission_total,
    failed_payment_orders, failed_service_value_total, failed_dughry_commission_total,
    closed_by
  )
  select
    p_period_type, p_period_start, v_period_end,
    l.provider_id, l.provider_name, l.provider_role,
    count(*)::integer,
    coalesce(sum(l.service_value), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'confirmed')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'confirmed'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'confirmed'), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'unpaid')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'unpaid'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'unpaid'), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'failed')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'failed'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'failed'), 0)::numeric(12,2),
    (select auth.uid())
  from public.provider_financial_ledger l
  join public.customer_orders o on o.order_id = l.order_id
  join public.registration_requests r on r.id = l.provider_id
  left join public.provider_directory d on d.provider_id = l.provider_id
  where (
      coalesce(r.provider_type, '') = 'homeToolsShopOwner'
      or d.category_key = 'home_tools'
    )
    and o.admin_approval_status = 'approved'
    and (timezone('Africa/Cairo', l.completed_at))::date
      between p_period_start and v_period_end
  group by l.provider_id, l.provider_name, l.provider_role
  on conflict (provider_id, period_type, period_start) do nothing;

  get diagnostics v_inserted = row_count;
  return v_inserted;
end;
$function$;
grant execute on function public.review_home_tools_order(text,text) to authenticated;
grant execute on function public.close_home_tools_financial_period(text,date) to authenticated;
CREATE OR REPLACE FUNCTION private.snapshot_provider_commission_rate()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_rate numeric(5,2);
  v_enabled boolean;
  v_category text;
  v_provider_rate numeric(5,2);
  v_provider_enabled boolean;
begin
  if new.assigned_provider_id is null then
    return new;
  end if;

  select d.category_key into v_category
  from public.provider_directory d
  where d.provider_id = new.assigned_provider_id
  limit 1;

  if v_category = 'restaurants' then
    return new;
  elsif v_category = 'supermarkets' then
    select s.commission_enabled, s.commission_rate
      into v_enabled, v_rate
    from public.supermarket_commission_settings s
    where s.singleton = true;

    select p.commission_enabled, p.commission_rate
      into v_provider_enabled, v_provider_rate
    from public.supermarket_provider_commission_rates p
    where p.provider_id = new.assigned_provider_id;

    if found and coalesce(v_provider_enabled, false) then
      v_enabled := true;
      v_rate := v_provider_rate;
    end if;

    new.commission_rate := case when coalesce(v_enabled, false) then coalesce(v_rate, 0) else 0 end;
    new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    return new;

  elsif v_category = 'electrical_appliances' then
    select s.commission_enabled, s.commission_rate into v_enabled, v_rate
    from public.electrical_appliances_commission_settings s where s.singleton = true;
    if not coalesce(v_enabled, false) then
      new.commission_rate := 0; new.commission_amount := 0; return new;
    end if;
    select p.commission_enabled, p.commission_rate into v_provider_enabled, v_provider_rate
    from public.electrical_appliances_provider_commission_rates p
    where p.provider_id = new.assigned_provider_id;
    if found then
      v_rate := case when coalesce(v_provider_enabled, false)
        then coalesce(v_provider_rate, 0) else 0 end;
    end if;
    new.commission_rate := coalesce(v_rate, 0);
    new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    return new;

  elsif v_category = 'spare_parts' then
    select s.commission_enabled, s.commission_rate into v_enabled, v_rate
    from public.spare_parts_commission_settings s where s.singleton = true;
    if not coalesce(v_enabled, false) then
      new.commission_rate := 0; new.commission_amount := 0; return new;
    end if;
    select p.commission_enabled, p.commission_rate into v_provider_enabled, v_provider_rate
    from public.spare_parts_provider_commission_rates p
    where p.provider_id = new.assigned_provider_id;
    if found then
      v_rate := case when coalesce(v_provider_enabled, false)
        then coalesce(v_provider_rate, 0) else 0 end;
    end if;
    new.commission_rate := coalesce(v_rate, 0);
    new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    return new;

  elsif v_category = 'home_tools' then
    select s.commission_enabled, s.commission_rate into v_enabled, v_rate
    from public.home_tools_commission_settings s where s.singleton = true;
    if not coalesce(v_enabled, false) then
      new.commission_rate := 0; new.commission_amount := 0; return new;
    end if;
    select p.commission_enabled, p.commission_rate into v_provider_enabled, v_provider_rate
    from public.home_tools_provider_commission_rates p
    where p.provider_id = new.assigned_provider_id;
    if found then
      v_rate := case when coalesce(v_provider_enabled, false)
        then coalesce(v_provider_rate, 0) else 0 end;
    end if;
    new.commission_rate := coalesce(v_rate, 0);
    new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    return new;
  elsif v_category = 'clothing' then
    select s.commission_enabled, s.commission_rate
      into v_enabled, v_rate
    from public.clothing_commission_settings s
    where s.singleton = true;

    -- Department switch is authoritative: when off, no clothing store is charged.
    if not coalesce(v_enabled, false) then
      new.commission_rate := 0;
      new.commission_amount := 0;
      return new;
    end if;

    select p.commission_enabled, p.commission_rate
      into v_provider_enabled, v_provider_rate
    from public.clothing_provider_commission_rates p
    where p.provider_id = new.assigned_provider_id;

    if found then
      v_rate := case when coalesce(v_provider_enabled, false) then coalesce(v_provider_rate, 0) else 0 end;
    end if;

    new.commission_rate := coalesce(v_rate, 0);
    new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    return new;
  end if;

  if tg_op = 'INSERT' or old.assigned_provider_id is distinct from new.assigned_provider_id then
    select coalesce(
      (select pr.rate
       from public.provider_commission_rates pr
       where pr.provider_id = new.assigned_provider_id),
      (select cs.default_rate
       from public.dughry_commission_settings cs
       where cs.singleton = true),
      0
    )
    into v_rate;

    new.commission_rate := v_rate;
    new.commission_amount := round(coalesce(new.total_amount, 0) * v_rate / 100, 2);
  end if;

  return new;
end;
$function$;
CREATE OR REPLACE FUNCTION private.notify_provider_financial_ledger_entry()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user_id uuid;
  v_category text;
  v_department text;
begin
  select r.user_id, d.category_key
    into v_user_id, v_category
  from public.registration_requests r
  left join public.provider_directory d on d.provider_id = r.id
  where r.id = new.provider_id
    and r.role = 'merchant'
    and r.status = 'active'
  limit 1;

  if v_user_id is null or v_category not in ('clothing', 'restaurants', 'supermarkets', 'electrical_appliances', 'spare_parts', 'home_tools') then
    return new;
  end if;

  v_department := case v_category
    when 'clothing' then 'الملابس'
    when 'restaurants' then 'المطاعم'
    when 'supermarkets' then 'السوبر ماركت'
    when 'electrical_appliances' then 'الأجهزة الكهربائية'
    when 'spare_parts' then 'قطع الغيار'
    when 'home_tools' then 'الأدوات والمستلزمات المنزلية'
    else 'النشاط'
  end;

  insert into public.in_app_notifications (
    event_type, title, body, entity_table, entity_id,
    audience, recipient_user_id, metadata
  ) values (
    'provider_financial_ledger_entry',
    'تم تحديث كشف حساب نشاطك',
    'تم تسجيل أوردر مكتمل في ' || v_department ||
      ' بقيمة ' || coalesce(new.service_value, 0)::text ||
      ' ج.م، وعمولة دوجري ' || coalesce(new.dughry_amount, 0)::text || ' ج.م.',
    'provider_financial_ledger',
    new.order_id,
    'user',
    v_user_id,
    jsonb_build_object(
      'order_id', new.order_id,
      'department', v_category,
      'service_value', new.service_value,
      'dughry_rate', new.dughry_rate,
      'dughry_amount', new.dughry_amount,
      'completed_at', new.completed_at
    )
  );

  return new;
end;
$function$;
commit;