create or replace function private.log_customer_order_event()
returns trigger language plpgsql security definer set search_path to ''
as $$
declare
  v_actor uuid := auth.uid();
  v_role text := coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), 'customer');
  v_event text := 'order_updated';
  v_old jsonb := '{}'::jsonb;
  v_new jsonb := '{}'::jsonb;
begin
  if v_actor is null then raise exception 'Authenticated actor required for customer orders'; end if;
  if tg_op = 'INSERT' then
    if new.customer_user_id is distinct from v_actor then raise exception 'Customer can only create their own order'; end if;
    v_event := 'order_created';
    v_new := jsonb_build_object('status_text', new.status_text, 'admin_approval_status', new.admin_approval_status, 'total_amount', new.total_amount);
  else
    if v_role <> 'admin' then
      if v_role = 'customer'
         and old.customer_user_id = v_actor
         and old.delivery_status = 'delivered'
         and old.customer_received_at is null
         and new.customer_received_at is not null
         and (to_jsonb(old) - 'customer_received_at') = (to_jsonb(new) - 'customer_received_at') then
        v_event := 'customer_order_received';
        v_old := jsonb_build_object('customer_received_at', old.customer_received_at);
        v_new := jsonb_build_object('customer_received_at', new.customer_received_at);
      elsif v_role = 'customer'
         and old.customer_user_id = v_actor
         and old.delivery_status = 'delivered'
         and old.customer_received_at is not null
         and old.customer_paid_at is null
         and new.customer_paid_at is not null
         and new.merchant_paid_at is not distinct from old.merchant_paid_at
         and new.payment_status = (case when old.merchant_paid_at is not null then 'confirmed' else 'unpaid' end)
         and new.status_text = (case when old.merchant_paid_at is not null then 'تم التسليم وتأكيد الدفع' else 'تم التسليم' end)
         and (to_jsonb(old) - 'customer_paid_at' - 'payment_status' - 'status_text') = (to_jsonb(new) - 'customer_paid_at' - 'payment_status' - 'status_text') then
        v_event := 'customer_payment_update_authorized';
        v_old := jsonb_build_object('customer_paid_at', old.customer_paid_at, 'payment_status', old.payment_status, 'status_text', old.status_text);
        v_new := jsonb_build_object('customer_paid_at', new.customer_paid_at, 'payment_status', new.payment_status, 'status_text', new.status_text);
      else
        raise exception 'Only admin may change order workflow fields';
      end if;
    elsif old.admin_approval_status is distinct from new.admin_approval_status then
      v_event := 'admin_approval_changed';
      v_old := jsonb_build_object('admin_approval_status', old.admin_approval_status);
      v_new := jsonb_build_object('admin_approval_status', new.admin_approval_status);
    elsif old.assigned_provider_id is distinct from new.assigned_provider_id then
      v_event := 'provider_assigned';
      v_old := jsonb_build_object('assigned_provider_id', old.assigned_provider_id);
      v_new := jsonb_build_object('assigned_provider_id', new.assigned_provider_id);
    elsif old.provider_confirmation_status is distinct from new.provider_confirmation_status then
      v_event := 'provider_confirmation_changed';
      v_old := jsonb_build_object('provider_confirmation_status', old.provider_confirmation_status);
      v_new := jsonb_build_object('provider_confirmation_status', new.provider_confirmation_status);
    elsif old.preparation_status is distinct from new.preparation_status then
      v_event := 'preparation_status_changed';
      v_old := jsonb_build_object('preparation_status', old.preparation_status);
      v_new := jsonb_build_object('preparation_status', new.preparation_status);
    elsif old.delivery_status is distinct from new.delivery_status then
      v_event := 'delivery_status_changed';
      v_old := jsonb_build_object('delivery_status', old.delivery_status);
      v_new := jsonb_build_object('delivery_status', new.delivery_status);
    elsif old.payment_status is distinct from new.payment_status then
      v_event := 'payment_status_changed';
      v_old := jsonb_build_object('payment_status', old.payment_status);
      v_new := jsonb_build_object('payment_status', new.payment_status);
    elsif old.commission_rate is distinct from new.commission_rate or old.commission_amount is distinct from new.commission_amount then
      v_event := 'commission_updated';
      v_old := jsonb_build_object('commission_rate', old.commission_rate, 'commission_amount', old.commission_amount);
      v_new := jsonb_build_object('commission_rate', new.commission_rate, 'commission_amount', new.commission_amount);
    else
      v_old := jsonb_build_object('status_text', old.status_text);
      v_new := jsonb_build_object('status_text', new.status_text);
    end if;
  end if;
  insert into public.customer_order_events(order_id, actor_user_id, actor_role, event_type, old_values, new_values)
  values(new.order_id, v_actor, v_role, v_event, v_old, v_new);
  return new;
end;
$$;
