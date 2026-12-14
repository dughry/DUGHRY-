-- Preserve the real merchant/customer order stage when an admin approves clothing orders.
create or replace function public.review_clothing_order(
  p_order_id text,
  p_decision text
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_order public.customer_orders%rowtype;
  v_provider_user_id uuid;
  v_note text;
  v_old jsonb;
  v_new jsonb;
begin
  if auth.uid() is null
     or not coalesce((select public.is_dughry_owner_admin()), false) then
    raise exception 'غير مصرح بمراجعة طلبات الملابس'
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
      d.category_key = 'clothing'
      or coalesce(r.provider_type, '') = 'clothingShopOwner'
    )
  for update of o;

  if not found then
    raise exception 'الطلب غير موجود ضمن طلبات الملابس.';
  end if;
  if coalesce(v_order.admin_approval_status, 'pending') <> 'pending' then
    raise exception 'تمت مراجعة هذا الطلب من قبل.';
  end if;
  if p_decision = 'approved'
     and coalesce(v_order.provider_confirmation_status, 'pending') <> 'confirmed' then
    raise exception 'لا يمكن اعتماد الطلب قبل موافقة متجر الملابس عليه.';
  end if;
  if p_decision = 'rejected'
     and (
       coalesce(v_order.preparation_status, 'not_started') <> 'not_started'
       or coalesce(v_order.delivery_status, 'not_started') <> 'not_started'
     ) then
    raise exception 'لا يمكن رفض طلب بدأ المتجر في تجهيزه أو توصيله.';
  end if;

  v_old := jsonb_build_object(
    'admin_approval_status', v_order.admin_approval_status,
    'provider_confirmation_status', v_order.provider_confirmation_status,
    'preparation_status', v_order.preparation_status,
    'delivery_status', v_order.delivery_status,
    'customer_received_at', v_order.customer_received_at,
    'payment_status', v_order.payment_status,
    'status_text', v_order.status_text
  );

  v_note := case
    when p_decision = 'approved'
      then 'وافقت إدارة دوجري على طلب الملابس. يمكن للمتجر استكمال دورة الطلب.'
    else 'رفضت إدارة دوجري طلب الملابس.'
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

  v_new := jsonb_build_object(
    'admin_approval_status', v_order.admin_approval_status,
    'provider_confirmation_status', v_order.provider_confirmation_status,
    'preparation_status', v_order.preparation_status,
    'delivery_status', v_order.delivery_status,
    'customer_received_at', v_order.customer_received_at,
    'payment_status', v_order.payment_status,
    'status_text', v_order.status_text
  );

  insert into public.customer_order_events (
    order_id, actor_user_id, actor_role, event_type, old_values, new_values, note
  ) values (
    p_order_id, (select auth.uid()), 'admin',
    case when p_decision = 'approved'
      then 'clothing_order_approved'
      else 'clothing_order_rejected'
    end,
    v_old, v_new, v_note
  );

  if v_order.customer_user_id is not null then
    insert into public.in_app_notifications (
      event_type, title, body, entity_table, entity_id,
      audience, recipient_user_id, metadata
    ) values (
      'order_status_update', 'تحديث طلب الملابس', v_note,
      'customer_orders', p_order_id, 'user', v_order.customer_user_id,
      jsonb_build_object('category_id', 'clothing', 'order_id', p_order_id, 'status', p_decision)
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
      jsonb_build_object('category_id', 'clothing', 'order_id', p_order_id, 'status', p_decision)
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
