create or replace function private.update_merchant_order_status(
  p_order_id text,
  p_action text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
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
  if v_user_id is null then
    raise exception 'يجب تسجيل الدخول بحساب التاجر.';
  end if;

  select r.id into v_provider_id
  from public.registration_requests r
  where r.user_id = v_user_id
    and r.role = 'merchant'
    and r.status = 'active'
  order by r.created_at desc
  limit 1;

  if v_provider_id is null then
    raise exception 'الحساب غير مفعل كتاجر.';
  end if;

  select * into v_order
  from public.customer_orders
  where order_id = p_order_id
    and assigned_provider_id = v_provider_id
  for update;

  if not found then
    raise exception 'الطلب غير موجود ضمن طلبات متجرك.';
  end if;

  v_old := jsonb_build_object(
    'provider_confirmation_status', v_order.provider_confirmation_status,
    'preparation_status', v_order.preparation_status,
    'delivery_status', v_order.delivery_status,
    'status_text', v_order.status_text
  );

  case p_action
    when 'accept' then
      if v_order.provider_confirmation_status <> 'pending' then
        raise exception 'تم التعامل مع هذا الطلب من قبل.';
      end if;
      update public.customer_orders
      set provider_confirmation_status = 'confirmed',
          status_text = 'تم الاستلام'
      where order_id = p_order_id
      returning * into v_order;
      v_event_type := 'merchant_order_accepted';
      v_note := 'وافق التاجر على الطلب.';
    when 'reject' then
      if v_order.provider_confirmation_status <> 'pending' then
        raise exception 'تم التعامل مع هذا الطلب من قبل.';
      end if;
      update public.customer_orders
      set provider_confirmation_status = 'declined',
          status_text = 'ملغي'
      where order_id = p_order_id
      returning * into v_order;
      v_event_type := 'merchant_order_rejected';
      v_note := 'اعتذر التاجر عن تنفيذ الطلب.';
    when 'preparing' then
      if v_order.provider_confirmation_status <> 'confirmed'
         or v_order.preparation_status <> 'not_started' then
        raise exception 'لا يمكن بدء التجهيز في الحالة الحالية.';
      end if;
      update public.customer_orders
      set preparation_status = 'preparing', status_text = 'قيد التنفيذ'
      where order_id = p_order_id
      returning * into v_order;
      v_event_type := 'merchant_order_preparing';
      v_note := 'بدأ التاجر تجهيز الطلب.';
    when 'ready' then
      if v_order.preparation_status <> 'preparing' then
        raise exception 'يجب بدء التجهيز أولاً.';
      end if;
      update public.customer_orders
      set preparation_status = 'ready', status_text = 'قيد التنفيذ'
      where order_id = p_order_id
      returning * into v_order;
      v_event_type := 'merchant_order_ready';
      v_note := 'أصبح الطلب جاهزاً للتسليم.';
    when 'out_for_delivery' then
      if v_order.preparation_status <> 'ready'
         or v_order.delivery_status <> 'not_started' then
        raise exception 'لا يمكن إرسال الطلب قبل تجهيزه.';
      end if;
      update public.customer_orders
      set delivery_status = 'out_for_delivery', status_text = 'قيد التنفيذ'
      where order_id = p_order_id
      returning * into v_order;
      v_event_type := 'merchant_order_out_for_delivery';
      v_note := 'خرج الطلب للتوصيل.';
    when 'delivered' then
      if v_order.delivery_status <> 'out_for_delivery' then
        raise exception 'لا يمكن تأكيد التسليم قبل خروج الطلب للتوصيل.';
      end if;
      update public.customer_orders
      set delivery_status = 'delivered', status_text = 'مكتمل'
      where order_id = p_order_id
      returning * into v_order;
      v_event_type := 'merchant_order_delivered';
      v_note := 'أكد التاجر تسليم الطلب.';
    else
      raise exception 'إجراء غير معروف للطلب.';
  end case;

  v_new := jsonb_build_object(
    'provider_confirmation_status', v_order.provider_confirmation_status,
    'preparation_status', v_order.preparation_status,
    'delivery_status', v_order.delivery_status,
    'status_text', v_order.status_text
  );

  insert into public.customer_order_events (
    order_id, actor_user_id, actor_role, event_type, old_values, new_values, note
  ) values (
    p_order_id, v_user_id, 'merchant', v_event_type, v_old, v_new, v_note
  );

  if v_order.customer_user_id is not null then
    insert into public.in_app_notifications (
      event_type, title, body, entity_table, entity_id,
      audience, recipient_user_id, metadata
    ) values (
      'order_status_update',
      'تحديث على طلبك',
      v_note,
      'customer_orders',
      p_order_id,
      'user',
      v_order.customer_user_id,
      jsonb_build_object('order_id', p_order_id, 'status', p_action)
    );
  end if;

  return jsonb_build_object(
    'order_id', p_order_id,
    'action', p_action,
    'provider_confirmation_status', v_order.provider_confirmation_status,
    'preparation_status', v_order.preparation_status,
    'delivery_status', v_order.delivery_status,
    'status_text', v_order.status_text
  );
end;
$function$;

revoke all on function private.update_merchant_order_status(text,text) from public, anon, authenticated;
grant execute on function private.update_merchant_order_status(text,text) to authenticated;

create or replace function public.update_merchant_order_status(
  p_order_id text,
  p_action text
)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.update_merchant_order_status(p_order_id, p_action);
$function$;

revoke all on function public.update_merchant_order_status(text,text) from public, anon;
grant execute on function public.update_merchant_order_status(text,text) to authenticated;