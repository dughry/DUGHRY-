-- Allow every authenticated, active assigned provider account (including email/password)
-- to own the order lifecycle. Customer receipt confirmation remains separate.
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
  v_provider_role text;
  v_order public.customer_orders%rowtype;
  v_old jsonb;
  v_new jsonb;
  v_event_type text;
  v_note text;
begin
  if v_user_id is null
     or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin' then
    raise exception 'يجب تسجيل الدخول بحساب مؤدي الخدمة.';
  end if;

  select r.id, r.role
    into v_provider_id, v_provider_role
  from public.registration_requests r
  where r.id = (
    select o.assigned_provider_id
    from public.customer_orders o
    where o.order_id = p_order_id
  )
    and r.user_id = v_user_id
    and r.status = 'active'
    and r.role in ('merchant', 'doctor', 'technician')
  limit 1;

  if v_provider_id is null then
    raise exception 'هذا الطلب لا يخص نشاطًا مفعلًا تابعًا لحسابك.';
  end if;

  select *
    into v_order
  from public.customer_orders
  where order_id = p_order_id
    and assigned_provider_id = v_provider_id
  for update;

  if not found then
    raise exception 'الطلب غير موجود ضمن طلبات نشاطك.';
  end if;

  if p_action = 'confirm_payment' then
    if v_order.delivery_status <> 'delivered' or v_order.customer_received_at is null then
      raise exception 'لا يمكن تأكيد التحصيل قبل تأكيد العميل استلام الخدمة أو الطلب.';
    end if;
    if v_order.payment_method <> 'cash_on_delivery' then
      raise exception 'هذا الطلب ليس دفعًا نقديًا عند الاستلام.';
    end if;
    if v_order.merchant_paid_at is not null then
      raise exception 'سبق أن أكدت تحصيل مبلغ هذا الطلب.';
    end if;

    v_old := jsonb_build_object(
      'customer_paid_at', v_order.customer_paid_at,
      'merchant_paid_at', v_order.merchant_paid_at,
      'payment_status', v_order.payment_status
    );

    update public.customer_orders
    set merchant_paid_at = now(),
        payment_status = case when customer_paid_at is not null then 'confirmed' else 'unpaid' end,
        status_text = case when customer_paid_at is not null then 'تم التسليم وتأكيد الدفع' else 'تم التسليم' end
    where order_id = p_order_id
    returning * into v_order;

    v_new := jsonb_build_object(
      'customer_paid_at', v_order.customer_paid_at,
      'merchant_paid_at', v_order.merchant_paid_at,
      'payment_status', v_order.payment_status
    );
    v_event_type := 'provider_payment_confirmed';
    v_note := 'أكد مؤدي الخدمة استلام قيمة الطلب نقدًا.';
  else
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
        v_event_type := 'provider_order_accepted';
        v_note := 'وافق مؤدي الخدمة على الطلب.';

      when 'reject' then
        if v_order.provider_confirmation_status <> 'pending' then
          raise exception 'تم التعامل مع هذا الطلب من قبل.';
        end if;
        update public.customer_orders
        set provider_confirmation_status = 'declined',
            status_text = 'ملغي'
        where order_id = p_order_id
        returning * into v_order;
        v_event_type := 'provider_order_rejected';
        v_note := 'اعتذر مؤدي الخدمة عن تنفيذ الطلب.';

      when 'preparing' then
        if v_order.provider_confirmation_status <> 'confirmed'
           or v_order.preparation_status <> 'not_started' then
          raise exception 'لا يمكن بدء التنفيذ في الحالة الحالية.';
        end if;
        update public.customer_orders
        set preparation_status = 'preparing',
            status_text = 'جاري التجهيز'
        where order_id = p_order_id
        returning * into v_order;
        v_event_type := 'provider_order_started';
        v_note := 'بدأ مؤدي الخدمة تجهيز الطلب أو تنفيذ الخدمة.';

      when 'ready' then
        if v_order.preparation_status <> 'preparing' then
          raise exception 'يجب بدء التنفيذ أولاً.';
        end if;
        update public.customer_orders
        set preparation_status = 'ready',
            status_text = 'جاهز للتسليم'
        where order_id = p_order_id
        returning * into v_order;
        v_event_type := 'provider_order_ready';
        v_note := 'أصبح الطلب جاهزًا للخطوة التالية.';

      when 'out_for_delivery' then
        if v_order.preparation_status <> 'ready'
           or v_order.delivery_status <> 'not_started' then
          raise exception 'لا يمكن بدء التسليم قبل اكتمال التجهيز.';
        end if;
        update public.customer_orders
        set delivery_status = 'out_for_delivery',
            status_text = 'خرج للتسليم'
        where order_id = p_order_id
        returning * into v_order;
        v_event_type := 'provider_order_out_for_delivery';
        v_note := 'خرج الطلب للتوصيل إلى العميل.';

      when 'delivered' then
        if v_order.delivery_status <> 'out_for_delivery' then
          raise exception 'لا يمكن تأكيد التسليم قبل بدء مرحلة التسليم.';
        end if;
        update public.customer_orders
        set delivery_status = 'delivered',
            status_text = 'تم التسليم'
        where order_id = p_order_id
        returning * into v_order;
        v_event_type := 'provider_order_delivered';
        v_note := 'أكد مؤدي الخدمة إتمام تسليم الطلب.';

      else
        raise exception 'إجراء غير معروف للطلب.';
    end case;

    v_new := jsonb_build_object(
      'provider_confirmation_status', v_order.provider_confirmation_status,
      'preparation_status', v_order.preparation_status,
      'delivery_status', v_order.delivery_status,
      'status_text', v_order.status_text
    );
  end if;

  insert into public.customer_order_events(
    order_id, actor_user_id, actor_role, event_type, old_values, new_values, note
  ) values (
    p_order_id, v_user_id, v_provider_role, v_event_type, v_old, v_new, v_note
  );

  if v_order.customer_user_id is not null then
    insert into public.in_app_notifications(
      event_type, title, body, entity_table, entity_id, audience, recipient_user_id, metadata
    ) values (
      'order_status_update',
      case when p_action = 'confirm_payment' then 'تأكيد تحصيل مؤدي الخدمة' else 'تحديث على طلبك' end,
      v_note, 'customer_orders', p_order_id, 'user', v_order.customer_user_id,
      jsonb_build_object('order_id', p_order_id, 'status', p_action, 'payment_status', v_order.payment_status)
    );
  end if;

  insert into public.in_app_notifications(
    event_type, title, body, entity_table, entity_id, audience, recipient_user_id, metadata
  ) values (
    'order_status_update',
    case when p_action = 'confirm_payment' then 'تأكيد تحصيل مؤدي الخدمة' else 'تحديث طلب مؤدي الخدمة' end,
    v_note, 'customer_orders', p_order_id, 'admin', null,
    jsonb_build_object('order_id', p_order_id, 'status', p_action, 'payment_status', v_order.payment_status)
  );

  return jsonb_build_object(
    'order_id', p_order_id,
    'action', p_action,
    'provider_role', v_provider_role,
    'customer_paid_at', v_order.customer_paid_at,
    'provider_paid_at', v_order.merchant_paid_at,
    'payment_status', v_order.payment_status,
    'status_text', v_order.status_text,
    'provider_confirmation_status', v_order.provider_confirmation_status,
    'preparation_status', v_order.preparation_status,
    'delivery_status', v_order.delivery_status
  );
end;
$function$;

revoke all on function private.update_merchant_order_status(text,text) from public, anon, authenticated;
grant execute on function private.update_merchant_order_status(text,text) to authenticated;