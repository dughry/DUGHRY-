-- Permit the dedicated professional-service RPCs through the existing
-- customer-order audit trigger. The RPCs write their own detailed events.
CREATE OR REPLACE FUNCTION private.log_customer_order_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_role text := coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), 'customer');
  v_provider_role text;
  v_event text := 'order_updated';
  v_old jsonb := '{}'::jsonb;
  v_new jsonb := '{}'::jsonb;
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authenticated actor required for customer orders';
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF NEW.customer_user_id IS DISTINCT FROM v_actor THEN
      RAISE EXCEPTION 'Customer can only create their own order';
    END IF;
    v_event := 'order_created';
    v_new := jsonb_build_object(
      'status_text', NEW.status_text,
      'admin_approval_status', NEW.admin_approval_status,
      'total_amount', NEW.total_amount
    );
  ELSE
    IF v_role <> 'admin' THEN
      SELECT r.role INTO v_provider_role
      FROM public.registration_requests r
      WHERE r.id = OLD.assigned_provider_id
        AND r.user_id = v_actor
        AND r.status = 'active'
        AND r.role IN ('merchant','doctor','technician')
      LIMIT 1;

      -- Provider-only service lifecycle updates. The RPC validates each
      -- transition and inserts the detailed audit event itself.
      IF v_provider_role IS NOT NULL
         AND NEW.assigned_provider_id IS NOT DISTINCT FROM OLD.assigned_provider_id
         AND (
           to_jsonb(OLD)
             - 'provider_confirmation_status' - 'preparation_status'
             - 'delivery_status' - 'merchant_paid_at' - 'payment_status' - 'status_text'
             - 'service_booking_status' - 'service_provider_confirmed_at'
             - 'service_started_at' - 'service_completed_at'
             - 'service_cancellation_reason'
         ) = (
           to_jsonb(NEW)
             - 'provider_confirmation_status' - 'preparation_status'
             - 'delivery_status' - 'merchant_paid_at' - 'payment_status' - 'status_text'
             - 'service_booking_status' - 'service_provider_confirmed_at'
             - 'service_started_at' - 'service_completed_at'
             - 'service_cancellation_reason'
         ) THEN
        RETURN NEW;

      -- Customer appointment creation/rescheduling before execution.
      ELSIF v_role = 'customer'
         AND OLD.customer_user_id = v_actor
         AND OLD.service_scheduled_at IS DISTINCT FROM NEW.service_scheduled_at
         AND NEW.service_scheduled_at IS NOT NULL
         AND NEW.service_booking_status = 'pending_provider'
         AND (
           to_jsonb(OLD) - 'service_scheduled_at' - 'service_mode'
             - 'service_notes' - 'service_booking_status' - 'status_text'
         ) = (
           to_jsonb(NEW) - 'service_scheduled_at' - 'service_mode'
             - 'service_notes' - 'service_booking_status' - 'status_text'
         ) THEN
        RETURN NEW;

      -- Customer confirms that the professional service itself was completed.
      ELSIF v_role = 'customer'
         AND OLD.customer_user_id = v_actor
         AND OLD.service_booking_status = 'awaiting_customer_confirmation'
         AND NEW.service_booking_status = 'customer_confirmed'
         AND OLD.customer_received_at IS NULL
         AND NEW.customer_received_at IS NOT NULL
         AND OLD.customer_service_confirmed_at IS NULL
         AND NEW.customer_service_confirmed_at IS NOT NULL
         AND (
           to_jsonb(OLD) - 'service_booking_status' - 'customer_received_at'
             - 'customer_service_confirmed_at' - 'status_text'
         ) = (
           to_jsonb(NEW) - 'service_booking_status' - 'customer_received_at'
             - 'customer_service_confirmed_at' - 'status_text'
         ) THEN
        RETURN NEW;

      -- Customer may cancel only before service execution.
      ELSIF v_role = 'customer'
         AND OLD.customer_user_id = v_actor
         AND OLD.service_booking_status IN ('pending_provider','confirmed')
         AND NEW.service_booking_status = 'cancelled'
         AND OLD.customer_received_at IS NULL
         AND (
           to_jsonb(OLD) - 'service_booking_status' - 'service_cancellation_reason' - 'status_text'
         ) = (
           to_jsonb(NEW) - 'service_booking_status' - 'service_cancellation_reason' - 'status_text'
         ) THEN
        RETURN NEW;

      -- Customer confirms cash payment after confirming service completion.
      ELSIF v_role = 'customer'
         AND OLD.customer_user_id = v_actor
         AND OLD.service_booking_status = 'customer_confirmed'
         AND OLD.customer_paid_at IS NULL
         AND NEW.customer_paid_at IS NOT NULL
         AND NEW.merchant_paid_at IS NOT DISTINCT FROM OLD.merchant_paid_at
         AND NEW.payment_status = (CASE WHEN OLD.merchant_paid_at IS NOT NULL THEN 'confirmed' ELSE 'unpaid' END)
         AND (
           to_jsonb(OLD) - 'customer_paid_at' - 'payment_status' - 'status_text'
         ) = (
           to_jsonb(NEW) - 'customer_paid_at' - 'payment_status' - 'status_text'
         ) THEN
        RETURN NEW;

      -- Existing delivery receipt flow remains unchanged.
      ELSIF v_role = 'customer'
         AND OLD.customer_user_id = v_actor
         AND OLD.delivery_status = 'delivered'
         AND OLD.customer_received_at IS NULL
         AND NEW.customer_received_at IS NOT NULL
         AND (to_jsonb(OLD) - 'customer_received_at') = (to_jsonb(NEW) - 'customer_received_at') THEN
        v_event := 'customer_order_received';
        v_old := jsonb_build_object('customer_received_at', OLD.customer_received_at);
        v_new := jsonb_build_object('customer_received_at', NEW.customer_received_at);

      ELSIF v_role = 'customer'
         AND OLD.customer_user_id = v_actor
         AND OLD.delivery_status = 'delivered'
         AND OLD.customer_received_at IS NOT NULL
         AND OLD.customer_paid_at IS NULL
         AND NEW.customer_paid_at IS NOT NULL
         AND NEW.merchant_paid_at IS NOT DISTINCT FROM OLD.merchant_paid_at
         AND NEW.payment_status = (CASE WHEN OLD.merchant_paid_at IS NOT NULL THEN 'confirmed' ELSE 'unpaid' END)
         AND NEW.status_text = (CASE WHEN OLD.merchant_paid_at IS NOT NULL THEN 'تم التسليم وتأكيد الدفع' ELSE 'تم التسليم' END)
         AND (
           to_jsonb(OLD) - 'customer_paid_at' - 'payment_status' - 'status_text'
         ) = (
           to_jsonb(NEW) - 'customer_paid_at' - 'payment_status' - 'status_text'
         ) THEN
        v_event := 'customer_payment_update_authorized';
        v_old := jsonb_build_object('customer_paid_at', OLD.customer_paid_at, 'payment_status', OLD.payment_status, 'status_text', OLD.status_text);
        v_new := jsonb_build_object('customer_paid_at', NEW.customer_paid_at, 'payment_status', NEW.payment_status, 'status_text', NEW.status_text);
      ELSE
        RAISE EXCEPTION 'Only the assigned active provider, customer receipt flow, or admin may change order workflow fields';
      END IF;

    ELSIF OLD.admin_approval_status IS DISTINCT FROM NEW.admin_approval_status THEN
      v_event := 'admin_approval_changed';
      v_old := jsonb_build_object('admin_approval_status', OLD.admin_approval_status);
      v_new := jsonb_build_object('admin_approval_status', NEW.admin_approval_status);
    ELSIF OLD.assigned_provider_id IS DISTINCT FROM NEW.assigned_provider_id THEN
      v_event := 'provider_assigned';
      v_old := jsonb_build_object('assigned_provider_id', OLD.assigned_provider_id);
      v_new := jsonb_build_object('assigned_provider_id', NEW.assigned_provider_id);
    ELSIF OLD.provider_confirmation_status IS DISTINCT FROM NEW.provider_confirmation_status THEN
      v_event := 'provider_confirmation_changed';
      v_old := jsonb_build_object('provider_confirmation_status', OLD.provider_confirmation_status);
      v_new := jsonb_build_object('provider_confirmation_status', NEW.provider_confirmation_status);
    ELSIF OLD.preparation_status IS DISTINCT FROM NEW.preparation_status THEN
      v_event := 'preparation_status_changed';
      v_old := jsonb_build_object('preparation_status', OLD.preparation_status);
      v_new := jsonb_build_object('preparation_status', NEW.preparation_status);
    ELSIF OLD.delivery_status IS DISTINCT FROM NEW.delivery_status THEN
      v_event := 'delivery_status_changed';
      v_old := jsonb_build_object('delivery_status', OLD.delivery_status);
      v_new := jsonb_build_object('delivery_status', NEW.delivery_status);
    ELSIF OLD.payment_status IS DISTINCT FROM NEW.payment_status THEN
      v_event := 'payment_status_changed';
      v_old := jsonb_build_object('payment_status', OLD.payment_status);
      v_new := jsonb_build_object('payment_status', NEW.payment_status);
    ELSIF OLD.commission_rate IS DISTINCT FROM NEW.commission_rate OR OLD.commission_amount IS DISTINCT FROM NEW.commission_amount THEN
      v_event := 'commission_updated';
      v_old := jsonb_build_object('commission_rate', OLD.commission_rate, 'commission_amount', OLD.commission_amount);
      v_new := jsonb_build_object('commission_rate', NEW.commission_rate, 'commission_amount', NEW.commission_amount);
    ELSE
      v_old := jsonb_build_object('status_text', OLD.status_text);
      v_new := jsonb_build_object('status_text', NEW.status_text);
    END IF;
  END IF;

  INSERT INTO public.customer_order_events(order_id, actor_user_id, actor_role, event_type, old_values, new_values)
  VALUES(NEW.order_id, v_actor, v_role, v_event, v_old, v_new);
  RETURN NEW;
END;
$function$;

-- The professional RPCs insert category-specific admin notifications. Avoid
-- the generic delivery wording and duplicate notices for professional orders.
CREATE OR REPLACE FUNCTION private.notify_admin_order_milestones()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_title text;
  v_body text;
  v_event_type text;
  v_category text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authenticated actor required for order milestone notifications';
  END IF;

  SELECT min(i.category_id) INTO v_category
  FROM public.customer_order_items i
  WHERE i.order_id = NEW.order_id
    AND i.category_id IN ('doctor_booking','technicians','lawyers');
  IF v_category IS NOT NULL THEN
    RETURN NEW;
  END IF;

  IF OLD.customer_paid_at IS DISTINCT FROM NEW.customer_paid_at THEN
    v_title := CASE WHEN NEW.customer_paid_at IS NULL
      THEN 'تم إلغاء تأكيد دفع العميل' ELSE 'العميل أكد الدفع' END;
    v_body := 'تحديث تأكيد دفع العميل للطلب رقم ' || NEW.order_id;
    v_event_type := 'customer_payment_confirmation';
    INSERT INTO public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,metadata)
    VALUES(v_event_type,v_title,v_body,'customer_orders',NEW.order_id,'admin',
      jsonb_build_object('order_id',NEW.order_id,'customer_paid_at',NEW.customer_paid_at));
  END IF;

  IF OLD.merchant_paid_at IS DISTINCT FROM NEW.merchant_paid_at THEN
    v_title := CASE WHEN NEW.merchant_paid_at IS NULL
      THEN 'تم إلغاء تأكيد تحصيل التاجر' ELSE 'التاجر أكد تحصيل المبلغ' END;
    v_body := 'تحديث تأكيد تحصيل التاجر للطلب رقم ' || NEW.order_id;
    v_event_type := 'merchant_collection_confirmation';
    INSERT INTO public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,metadata)
    VALUES(v_event_type,v_title,v_body,'customer_orders',NEW.order_id,'admin',
      jsonb_build_object('order_id',NEW.order_id,'merchant_paid_at',NEW.merchant_paid_at));
  END IF;

  IF OLD.customer_received_at IS DISTINCT FROM NEW.customer_received_at THEN
    v_title := CASE WHEN NEW.customer_received_at IS NULL
      THEN 'تم إلغاء تأكيد استلام العميل' ELSE 'العميل أكد استلام الطلب' END;
    v_body := 'تحديث تأكيد استلام العميل للطلب رقم ' || NEW.order_id;
    v_event_type := 'customer_receipt_confirmation';
    INSERT INTO public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,metadata)
    VALUES(v_event_type,v_title,v_body,'customer_orders',NEW.order_id,'admin',
      jsonb_build_object('order_id',NEW.order_id,'customer_received_at',NEW.customer_received_at));
  END IF;

  RETURN NEW;
END;
$function$;
