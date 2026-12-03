-- Separate customer receipt, customer payment acknowledgement, and merchant cash collection.
alter table public.customer_orders
  add column if not exists customer_paid_at timestamptz,
  add column if not exists merchant_paid_at timestamptz;

create or replace function private.confirm_customer_order_received(p_order_id text)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_order public.customer_orders%rowtype;
  v_old jsonb;
  v_new jsonb;
  v_merchant_user_id uuid;
begin
  if v_user_id is null then raise exception 'يجب تسجيل الدخول بحساب العميل.'; end if;
  select * into v_order from public.customer_orders
    where order_id=p_order_id and customer_user_id=v_user_id for update;
  if not found then raise exception 'الطلب غير موجود ضمن طلبات حسابك.'; end if;
  if v_order.delivery_status <> 'delivered' then raise exception 'لا يمكن تأكيد الاستلام قبل تأكيد التاجر للتسليم.'; end if;
  if v_order.customer_received_at is not null then raise exception 'تم تأكيد استلام هذا الطلب من قبل.'; end if;
  v_old := jsonb_build_object('delivery_status',v_order.delivery_status,
    'customer_received_at',v_order.customer_received_at,'payment_status',v_order.payment_status);
  update public.customer_orders
    set customer_received_at=now(), status_text='تم التسليم'
    where order_id=p_order_id returning * into v_order;
  v_new := jsonb_build_object('delivery_status',v_order.delivery_status,
    'customer_received_at',v_order.customer_received_at,'payment_status',v_order.payment_status);
  insert into public.customer_order_events(order_id,actor_user_id,actor_role,event_type,old_values,new_values,note)
    values(p_order_id,v_user_id,'customer','customer_order_received',v_old,v_new,'أكد العميل استلام الطلب.');
  insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
    values('order_status_update','تأكيد استلام العميل','أكد العميل استلام الطلب. بانتظار تأكيد الدفع من الطرفين.',
      'customer_orders',p_order_id,'admin',null,
      jsonb_build_object('order_id',p_order_id,'status','customer_received','payment_status',v_order.payment_status));
  select r.user_id into v_merchant_user_id from public.registration_requests r
    where r.id=v_order.assigned_provider_id and r.role='merchant' and r.status='active' and r.user_id is not null;
  if v_merchant_user_id is not null then
    insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
      values('order_status_update','العميل أكد استلام الطلب','أكد العميل استلام الطلب. يرجى تأكيد تحصيل المبلغ بعد استلامه.',
        'customer_orders',p_order_id,'user',v_merchant_user_id,
        jsonb_build_object('order_id',p_order_id,'status','customer_received','payment_status',v_order.payment_status));
  end if;
  return jsonb_build_object('order_id',p_order_id,'customer_received_at',v_order.customer_received_at,'payment_status',v_order.payment_status);
end;
$function$;

create or replace function private.confirm_customer_order_payment(p_order_id text)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_order public.customer_orders%rowtype;
  v_old jsonb;
  v_new jsonb;
  v_merchant_user_id uuid;
begin
  if v_user_id is null then raise exception 'يجب تسجيل الدخول بحساب العميل.'; end if;
  select * into v_order from public.customer_orders
    where order_id=p_order_id and customer_user_id=v_user_id for update;
  if not found then raise exception 'الطلب غير موجود ضمن طلبات حسابك.'; end if;
  if v_order.delivery_status <> 'delivered' or v_order.customer_received_at is null then
    raise exception 'أكد استلام الطلب أولاً قبل تأكيد الدفع.';
  end if;
  if v_order.payment_method <> 'cash_on_delivery' then
    raise exception 'تأكيد الدفع الإلكتروني يتم من خلال بوابة الدفع.';
  end if;
  if v_order.customer_paid_at is not null then raise exception 'سبق أن أكدت دفع هذا الطلب.'; end if;
  v_old := jsonb_build_object('customer_paid_at',v_order.customer_paid_at,
    'merchant_paid_at',v_order.merchant_paid_at,'payment_status',v_order.payment_status);
  update public.customer_orders
    set customer_paid_at=now(),
        payment_status=case when merchant_paid_at is not null then 'confirmed' else 'unpaid' end,
        status_text=case when merchant_paid_at is not null then 'تم التسليم وتأكيد الدفع' else 'تم التسليم' end
    where order_id=p_order_id returning * into v_order;
  v_new := jsonb_build_object('customer_paid_at',v_order.customer_paid_at,
    'merchant_paid_at',v_order.merchant_paid_at,'payment_status',v_order.payment_status);
  insert into public.customer_order_events(order_id,actor_user_id,actor_role,event_type,old_values,new_values,note)
    values(p_order_id,v_user_id,'customer','customer_payment_confirmed',v_old,v_new,
      'أكد العميل أنه دفع قيمة الطلب نقدًا.');
  select r.user_id into v_merchant_user_id from public.registration_requests r
    where r.id=v_order.assigned_provider_id and r.role='merchant' and r.status='active' and r.user_id is not null;
  if v_merchant_user_id is not null then
    insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
      values('order_status_update','تأكيد دفع العميل','أكد العميل دفع قيمة الطلب. يرجى تأكيد استلام المبلغ.',
        'customer_orders',p_order_id,'user',v_merchant_user_id,
        jsonb_build_object('order_id',p_order_id,'status','customer_paid','payment_status',v_order.payment_status));
  end if;
  insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
    values('order_status_update','تأكيد دفع العميل','أكد العميل دفع قيمة الطلب نقدًا.',
      'customer_orders',p_order_id,'admin',null,
      jsonb_build_object('order_id',p_order_id,'status','customer_paid','payment_status',v_order.payment_status));
  return jsonb_build_object('order_id',p_order_id,'customer_paid_at',v_order.customer_paid_at,
    'merchant_paid_at',v_order.merchant_paid_at,'payment_status',v_order.payment_status);
end;
$function$;

revoke all on function private.confirm_customer_order_payment(text) from public,anon,authenticated;
grant execute on function private.confirm_customer_order_payment(text) to authenticated;
create or replace function public.confirm_customer_order_payment(p_order_id text)
returns jsonb language sql security invoker set search_path = ''
as $function$ select private.confirm_customer_order_payment(p_order_id); $function$;
revoke all on function public.confirm_customer_order_payment(text) from public,anon;
grant execute on function public.confirm_customer_order_payment(text) to authenticated;

create or replace function private.update_merchant_order_status(p_order_id text, p_action text)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_provider_id text;
  v_order public.customer_orders%rowtype;
  v_old jsonb;
  v_new jsonb;
  v_event_type text;
  v_note text;
begin
  if v_user_id is null then raise exception 'يجب تسجيل الدخول بحساب التاجر.'; end if;
  select r.id into v_provider_id from public.registration_requests r
    where r.user_id=v_user_id and r.role='merchant' and r.status='active'
    order by r.created_at desc limit 1;
  if v_provider_id is null then raise exception 'الحساب غير مفعل كتاجر.'; end if;
  select * into v_order from public.customer_orders
    where order_id=p_order_id and assigned_provider_id=v_provider_id for update;
  if not found then raise exception 'الطلب غير موجود ضمن طلبات متجرك.'; end if;

  if p_action = 'confirm_payment' then
    if v_order.delivery_status <> 'delivered' or v_order.customer_received_at is null then
      raise exception 'لا يمكن تأكيد التحصيل قبل تأكيد العميل استلام الطلب.';
    end if;
    if v_order.payment_method <> 'cash_on_delivery' then
      raise exception 'هذا الطلب ليس دفعًا نقديًا عند الاستلام.';
    end if;
    if v_order.merchant_paid_at is not null then raise exception 'سبق أن أكدت تحصيل مبلغ هذا الطلب.'; end if;
    v_old := jsonb_build_object('customer_paid_at',v_order.customer_paid_at,
      'merchant_paid_at',v_order.merchant_paid_at,'payment_status',v_order.payment_status);
    update public.customer_orders set merchant_paid_at=now(),
      payment_status=case when customer_paid_at is not null then 'confirmed' else 'unpaid' end,
      status_text=case when customer_paid_at is not null then 'تم التسليم وتأكيد الدفع' else 'تم التسليم' end
      where order_id=p_order_id returning * into v_order;
    v_new := jsonb_build_object('customer_paid_at',v_order.customer_paid_at,
      'merchant_paid_at',v_order.merchant_paid_at,'payment_status',v_order.payment_status);
    insert into public.customer_order_events(order_id,actor_user_id,actor_role,event_type,old_values,new_values,note)
      values(p_order_id,v_user_id,'merchant','merchant_payment_confirmed',v_old,v_new,
        'أكد التاجر استلام قيمة الطلب نقدًا.');
    v_note := 'أكد التاجر استلام قيمة الطلب نقدًا.';
    v_event_type := 'merchant_payment_confirmed';
  else
    v_old := jsonb_build_object('provider_confirmation_status',v_order.provider_confirmation_status,
      'preparation_status',v_order.preparation_status,'delivery_status',v_order.delivery_status,
      'status_text',v_order.status_text);
    case p_action
      when 'accept' then
        if v_order.provider_confirmation_status <> 'pending' then raise exception 'تم التعامل مع هذا الطلب من قبل.'; end if;
        update public.customer_orders set provider_confirmation_status='confirmed',status_text='تم الاستلام'
          where order_id=p_order_id returning * into v_order;
        v_event_type := 'merchant_order_accepted'; v_note := 'وافق التاجر على الطلب.';
      when 'reject' then
        if v_order.provider_confirmation_status <> 'pending' then raise exception 'تم التعامل مع هذا الطلب من قبل.'; end if;
        update public.customer_orders set provider_confirmation_status='declined',status_text='ملغي'
          where order_id=p_order_id returning * into v_order;
        v_event_type := 'merchant_order_rejected'; v_note := 'اعتذر التاجر عن تنفيذ الطلب.';
      when 'preparing' then
        if v_order.provider_confirmation_status <> 'confirmed' or v_order.preparation_status <> 'not_started' then raise exception 'لا يمكن بدء التجهيز في الحالة الحالية.'; end if;
        update public.customer_orders set preparation_status='preparing',status_text='قيد التنفيذ'
          where order_id=p_order_id returning * into v_order;
        v_event_type := 'merchant_order_preparing'; v_note := 'بدأ التاجر تجهيز الطلب.';
      when 'ready' then
        if v_order.preparation_status <> 'preparing' then raise exception 'يجب بدء التجهيز أولاً.'; end if;
        update public.customer_orders set preparation_status='ready',status_text='قيد التنفيذ'
          where order_id=p_order_id returning * into v_order;
        v_event_type := 'merchant_order_ready'; v_note := 'أصبح الطلب جاهزاً للتسليم.';
      when 'out_for_delivery' then
        if v_order.preparation_status <> 'ready' or v_order.delivery_status <> 'not_started' then raise exception 'لا يمكن إرسال الطلب قبل تجهيزه.'; end if;
        update public.customer_orders set delivery_status='out_for_delivery',status_text='قيد التنفيذ'
          where order_id=p_order_id returning * into v_order;
        v_event_type := 'merchant_order_out_for_delivery'; v_note := 'خرج الطلب للتوصيل.';
      when 'delivered' then
        if v_order.delivery_status <> 'out_for_delivery' then raise exception 'لا يمكن تأكيد التسليم قبل خروج الطلب للتوصيل.'; end if;
        update public.customer_orders set delivery_status='delivered',status_text='تم التسليم'
          where order_id=p_order_id returning * into v_order;
        v_event_type := 'merchant_order_delivered'; v_note := 'أكد التاجر تسليم الطلب.';
      else
        raise exception 'إجراء غير معروف للطلب.';
    end case;
    v_new := jsonb_build_object('provider_confirmation_status',v_order.provider_confirmation_status,
      'preparation_status',v_order.preparation_status,'delivery_status',v_order.delivery_status,
      'status_text',v_order.status_text);
    insert into public.customer_order_events(order_id,actor_user_id,actor_role,event_type,old_values,new_values,note)
      values(p_order_id,v_user_id,'merchant',v_event_type,v_old,v_new,v_note);
  end if;

  if v_order.customer_user_id is not null then
    insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
      values('order_status_update',case when p_action='confirm_payment' then 'تأكيد تحصيل التاجر' else 'تحديث على طلبك' end,
        v_note,'customer_orders',p_order_id,'user',v_order.customer_user_id,
        jsonb_build_object('order_id',p_order_id,'status',p_action,'payment_status',v_order.payment_status));
  end if;
  insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
    values('order_status_update',case when p_action='confirm_payment' then 'تأكيد تحصيل التاجر' else 'تحديث طلب التاجر' end,
      v_note,'customer_orders',p_order_id,'admin',null,
      jsonb_build_object('order_id',p_order_id,'status',p_action,'payment_status',v_order.payment_status));
  return jsonb_build_object('order_id',p_order_id,'action',p_action,
    'customer_paid_at',v_order.customer_paid_at,'merchant_paid_at',v_order.merchant_paid_at,
    'payment_status',v_order.payment_status,'status_text',v_order.status_text,
    'provider_confirmation_status',v_order.provider_confirmation_status,
    'preparation_status',v_order.preparation_status,'delivery_status',v_order.delivery_status);
end;
$function$;
revoke all on function private.update_merchant_order_status(text,text) from public,anon,authenticated;
grant execute on function private.update_merchant_order_status(text,text) to authenticated;
create or replace function public.update_merchant_order_status(p_order_id text,p_action text)
returns jsonb language sql security invoker set search_path = ''
as $function$ select private.update_merchant_order_status(p_order_id,p_action); $function$;
revoke all on function public.update_merchant_order_status(text,text) from public,anon;
grant execute on function public.update_merchant_order_status(text,text) to authenticated;
