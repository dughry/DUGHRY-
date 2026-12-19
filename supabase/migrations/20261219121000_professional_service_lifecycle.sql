-- DUGHRY: independent appointment/service lifecycle for doctors, technicians, and lawyers.
-- Additive migration: does not alter transport, commerce delivery, or completed product departments.

ALTER TABLE public.customer_orders
  ADD COLUMN IF NOT EXISTS service_booking_status text,
  ADD COLUMN IF NOT EXISTS service_provider_confirmed_at timestamptz,
  ADD COLUMN IF NOT EXISTS service_started_at timestamptz,
  ADD COLUMN IF NOT EXISTS service_completed_at timestamptz,
  ADD COLUMN IF NOT EXISTS customer_service_confirmed_at timestamptz,
  ADD COLUMN IF NOT EXISTS service_cancellation_reason text;

DO $constraint$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.customer_orders'::regclass
      AND conname = 'customer_orders_professional_booking_status_check'
  ) THEN
    ALTER TABLE public.customer_orders
      ADD CONSTRAINT customer_orders_professional_booking_status_check
      CHECK (
        service_booking_status IS NULL OR service_booking_status IN (
          'pending_provider', 'confirmed', 'declined', 'in_progress',
          'awaiting_customer_confirmation', 'customer_confirmed', 'cancelled'
        )
      );
  END IF;
END;
$constraint$;

-- One booking transaction schedules all provider-split orders atomically.
CREATE OR REPLACE FUNCTION public.set_customer_orders_service_schedule(
  p_order_ids text[],
  p_scheduled_at timestamptz,
  p_modes jsonb,
  p_notes text DEFAULT NULL
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_order_id text;
  v_category text;
  v_mode text;
  v_updated integer := 0;
  v_order public.customer_orders%rowtype;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'سجل الدخول بحساب العميل أولاً.' USING errcode = '42501';
  END IF;
  IF p_order_ids IS NULL OR cardinality(p_order_ids) = 0
     OR p_scheduled_at IS NULL
     OR p_scheduled_at <= now() + interval '15 minutes'
     OR p_scheduled_at > now() + interval '90 days' THEN
    RAISE EXCEPTION 'بيانات الموعد غير صحيحة.' USING errcode = '22023';
  END IF;
  IF jsonb_typeof(p_modes) <> 'object' THEN
    RAISE EXCEPTION 'طرق تقديم الخدمات غير صحيحة.' USING errcode = '22023';
  END IF;

  FOREACH v_order_id IN ARRAY p_order_ids LOOP
    SELECT * INTO v_order
    FROM public.customer_orders
    WHERE order_id = v_order_id AND customer_user_id = auth.uid()
    FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'أحد الطلبات غير موجود أو لا يتبع حسابك.' USING errcode = '42501';
    END IF;
    IF coalesce(v_order.admin_approval_status, 'pending') IN ('rejected','cancelled','canceled')
       OR coalesce(v_order.delivery_status, '') IN ('completed','cancelled','canceled')
       OR coalesce(v_order.payment_status, '') = 'confirmed'
       OR coalesce(v_order.service_booking_status, '') IN (
         'in_progress','awaiting_customer_confirmation','customer_confirmed','declined','cancelled'
       ) THEN
      RAISE EXCEPTION 'لا يمكن جدولة حجز بدأ تنفيذه أو تم إغلاقه.' USING errcode = '22023';
    END IF;

    SELECT min(category_id) INTO v_category
    FROM public.customer_order_items
    WHERE order_id = v_order_id
      AND category_id IN ('doctor_booking','technicians','lawyers');
    IF v_category IS NULL THEN
      RAISE EXCEPTION 'أحد الطلبات لا يحتوي على خدمة مهنية تتطلب موعدًا.' USING errcode = '22023';
    END IF;

    v_mode := p_modes ->> v_category;
    IF v_mode IS NULL
       OR (v_category = 'doctor_booking' AND v_mode NOT IN ('clinic','home_visit','online'))
       OR (v_category = 'technicians' AND v_mode NOT IN ('home_visit','workshop'))
       OR (v_category = 'lawyers' AND v_mode NOT IN ('office','online','phone')) THEN
      RAISE EXCEPTION 'طريقة تقديم الخدمة غير مناسبة لأحد الأقسام.' USING errcode = '22023';
    END IF;

    UPDATE public.customer_orders
    SET service_scheduled_at = p_scheduled_at,
        service_mode = v_mode,
        service_notes = left(coalesce(p_notes,''), 1000),
        service_booking_status = 'pending_provider',
        service_provider_confirmed_at = NULL,
        service_started_at = NULL,
        service_completed_at = NULL,
        customer_service_confirmed_at = NULL,
        service_cancellation_reason = NULL,
        status_text = 'بانتظار تأكيد الموعد من مقدم الخدمة'
    WHERE order_id = v_order_id;

    INSERT INTO public.customer_order_events(
      order_id, actor_user_id, actor_role, event_type, old_values, new_values, note
    ) VALUES (
      v_order_id, auth.uid(), 'customer', 'professional_booking_requested',
      jsonb_build_object('service_scheduled_at', v_order.service_scheduled_at,
        'service_mode', v_order.service_mode, 'service_booking_status', v_order.service_booking_status),
      jsonb_build_object('service_scheduled_at', p_scheduled_at,
        'service_mode', v_mode, 'service_booking_status', 'pending_provider'),
      'أرسل العميل طلب حجز موعد وينتظر تأكيد مقدم الخدمة.'
    );
    v_updated := v_updated + 1;
  END LOOP;
  RETURN v_updated;
END;
$function$;

REVOKE ALL ON FUNCTION public.set_customer_orders_service_schedule(text[],timestamptz,jsonb,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_customer_orders_service_schedule(text[],timestamptz,jsonb,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.set_customer_order_service_schedule(
  p_order_id text,
  p_scheduled_at timestamptz,
  p_service_mode text,
  p_notes text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_category text;
BEGIN
  SELECT min(category_id) INTO v_category
  FROM public.customer_order_items
  WHERE order_id = p_order_id
    AND category_id IN ('doctor_booking','technicians','lawyers');
  IF v_category IS NULL THEN
    RAISE EXCEPTION 'هذا الطلب لا يحتوي على خدمة تتطلب موعدًا.' USING errcode = '22023';
  END IF;
  PERFORM public.set_customer_orders_service_schedule(
    ARRAY[p_order_id], p_scheduled_at, jsonb_build_object(v_category, p_service_mode), p_notes
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.set_customer_order_service_schedule(text,timestamptz,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_customer_order_service_schedule(text,timestamptz,text,text) TO authenticated;

-- The order insert and appointment save now share one transaction. A failed
-- appointment save cannot leave an orphaned order or a misleading cart state.
CREATE OR REPLACE FUNCTION public.create_customer_professional_bookings(
  p_order_id_prefix text,
  p_governorate_ar text,
  p_latitude double precision,
  p_longitude double precision,
  p_address_text text,
  p_items jsonb,
  p_scheduled_at timestamptz,
  p_modes jsonb,
  p_notes text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO ''
AS $function$
DECLARE
  v_result jsonb;
  v_order_ids text[];
  v_updated integer;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'سجل الدخول بحساب العميل أولاً.' USING errcode = '42501';
  END IF;
  IF p_scheduled_at IS NULL OR jsonb_typeof(p_modes) <> 'object' THEN
    RAISE EXCEPTION 'بيانات حجز الخدمة غير مكتملة.' USING errcode = '22023';
  END IF;

  v_result := public.create_customer_orders_for_providers(
    p_order_id_prefix, p_governorate_ar, p_latitude, p_longitude, p_address_text, p_items
  );

  SELECT array_agg(x.value ->> 'order_id')
  INTO v_order_ids
  FROM jsonb_array_elements(coalesce(v_result -> 'orders', '[]'::jsonb)) AS x(value)
  WHERE EXISTS (
    SELECT 1 FROM public.customer_order_items i
    WHERE i.order_id = x.value ->> 'order_id'
      AND i.category_id IN ('doctor_booking','technicians','lawyers')
  );

  IF v_order_ids IS NULL OR cardinality(v_order_ids) = 0 THEN
    RAISE EXCEPTION 'لم يتم العثور على حجز مهني داخل الطلب.' USING errcode = '22023';
  END IF;
  IF (
    SELECT count(DISTINCT i.category_id)
    FROM public.customer_order_items i
    WHERE i.order_id = ANY(v_order_ids)
      AND i.category_id IN ('doctor_booking','technicians','lawyers')
  ) <> 1 OR (
    SELECT count(DISTINCT i.assigned_provider_id)
    FROM public.customer_order_items i
    WHERE i.order_id = ANY(v_order_ids)
      AND i.category_id IN ('doctor_booking','technicians','lawyers')
  ) <> 1 THEN
    RAISE EXCEPTION 'كل حجز مهني يجب أن يكون لقسم ومقدم خدمة واحد في كل عملية.' USING errcode = '22023';
  END IF;

  v_updated := public.set_customer_orders_service_schedule(
    v_order_ids, p_scheduled_at, p_modes, p_notes
  );
  IF v_updated <> cardinality(v_order_ids) THEN
    RAISE EXCEPTION 'لم يتم حفظ جميع مواعيد الحجز.' USING errcode = '40001';
  END IF;
  RETURN v_result;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_customer_professional_bookings(text,text,double precision,double precision,text,jsonb,timestamptz,jsonb,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_customer_professional_bookings(text,text,double precision,double precision,text,jsonb,timestamptz,jsonb,text) TO authenticated;

-- Provider-side booking lifecycle. This is intentionally separate from
-- merchant preparation, packing, and delivery actions.
CREATE OR REPLACE FUNCTION private.update_professional_service_booking(
  p_order_id text,
  p_action text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_order public.customer_orders%rowtype;
  v_provider record;
  v_category text;
  v_old_status text;
  v_next_status text;
  v_status_text text;
  v_note text;
  v_customer_title text;
  v_customer_user_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'سجل الدخول بحساب مقدم الخدمة أولاً.' USING errcode = '42501';
  END IF;

  SELECT * INTO v_order
  FROM public.customer_orders
  WHERE order_id = p_order_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'الحجز غير موجود.' USING errcode = 'P0002';
  END IF;

  SELECT r.id, r.user_id, r.role, r.provider_type, d.category_key
  INTO v_provider
  FROM public.registration_requests r
  LEFT JOIN public.provider_directory d ON d.provider_id = r.id
  WHERE r.id = v_order.assigned_provider_id
    AND r.user_id = v_user_id
    AND r.status = 'active'
    AND r.role IN ('merchant','doctor','technician')
  LIMIT 1;
  IF v_provider.id IS NULL THEN
    RAISE EXCEPTION 'هذا الحجز لا يخص حساب مقدم الخدمة الحالي.' USING errcode = '42501';
  END IF;
  IF v_order.service_scheduled_at IS NULL OR v_order.payment_status = 'confirmed' THEN
    RAISE EXCEPTION 'الحجز لا يحتوي على موعد نشط أو تم إغلاقه بالفعل.' USING errcode = '22023';
  END IF;

  SELECT min(category_id) INTO v_category
  FROM public.customer_order_items
  WHERE order_id = p_order_id
    AND category_id IN ('doctor_booking','technicians','lawyers');
  IF v_category IS NULL OR v_provider.category_key IS DISTINCT FROM v_category THEN
    RAISE EXCEPTION 'الحجز لا ينتمي إلى إدارة حسابك.' USING errcode = '42501';
  END IF;

  IF (v_category = 'doctor_booking' AND coalesce(nullif(v_provider.provider_type,''),v_provider.role) NOT IN ('doctor'))
     OR (v_category = 'technicians' AND coalesce(nullif(v_provider.provider_type,''),v_provider.role) NOT IN ('technician'))
     OR (v_category = 'lawyers' AND coalesce(nullif(v_provider.provider_type,''),v_provider.role) NOT IN ('lawyer')) THEN
    RAISE EXCEPTION 'نوع حساب مقدم الخدمة لا يطابق الإدارة.' USING errcode = '42501';
  END IF;

  v_old_status := coalesce(v_order.service_booking_status, 'pending_provider');
  CASE p_action
    WHEN 'confirm_booking' THEN
      IF v_old_status <> 'pending_provider' THEN
        RAISE EXCEPTION 'تم التعامل مع طلب الحجز من قبل.' USING errcode = '22023';
      END IF;
      v_next_status := 'confirmed';
      v_status_text := CASE v_category
        WHEN 'doctor_booking' THEN 'تم تأكيد موعد الكشف'
        WHEN 'technicians' THEN 'تم تأكيد موعد الزيارة'
        ELSE 'تم تأكيد موعد الاستشارة'
      END;
      v_note := 'أكد مقدم الخدمة توفره وقبوله للموعد.';
      v_customer_title := 'تم تأكيد موعدك';
      UPDATE public.customer_orders
      SET service_booking_status = v_next_status,
          service_provider_confirmed_at = now(),
          provider_confirmation_status = 'confirmed',
          status_text = v_status_text
      WHERE order_id = p_order_id
      RETURNING * INTO v_order;
    WHEN 'decline_booking' THEN
      IF v_old_status <> 'pending_provider' THEN
        RAISE EXCEPTION 'لا يمكن الاعتذار عن الحجز بعد بدء تنفيذه.' USING errcode = '22023';
      END IF;
      v_next_status := 'declined';
      v_status_text := 'اعتذر مقدم الخدمة عن الحجز';
      v_note := 'اعتذر مقدم الخدمة عن الموعد المطلوب.';
      v_customer_title := 'تعذر تأكيد موعدك';
      UPDATE public.customer_orders
      SET service_booking_status = v_next_status,
          service_cancellation_reason = 'اعتذر مقدم الخدمة عن الموعد',
          provider_confirmation_status = 'declined',
          status_text = v_status_text
      WHERE order_id = p_order_id
      RETURNING * INTO v_order;
    WHEN 'start_service' THEN
      IF v_old_status <> 'confirmed' THEN
        RAISE EXCEPTION 'يجب تأكيد الموعد أولاً قبل بدء الخدمة.' USING errcode = '22023';
      END IF;
      v_next_status := 'in_progress';
      v_status_text := CASE v_category
        WHEN 'doctor_booking' THEN 'بدأ الكشف'
        WHEN 'technicians' THEN 'بدأ تنفيذ الزيارة والخدمة'
        ELSE 'بدأت الاستشارة القانونية'
      END;
      v_note := 'بدأ مقدم الخدمة تنفيذ الموعد.';
      v_customer_title := 'بدأت خدمتك';
      UPDATE public.customer_orders
      SET service_booking_status = v_next_status,
          service_started_at = now(),
          status_text = v_status_text
      WHERE order_id = p_order_id
      RETURNING * INTO v_order;
    WHEN 'complete_service' THEN
      IF v_old_status <> 'in_progress' THEN
        RAISE EXCEPTION 'يجب بدء الخدمة قبل تأكيد إتمامها.' USING errcode = '22023';
      END IF;
      v_next_status := 'awaiting_customer_confirmation';
      v_status_text := CASE v_category
        WHEN 'doctor_booking' THEN 'تم إتمام الكشف - بانتظار تأكيد العميل'
        WHEN 'technicians' THEN 'تم إتمام الخدمة - بانتظار تأكيد العميل'
        ELSE 'تم إتمام الاستشارة - بانتظار تأكيد العميل'
      END;
      v_note := 'أعلن مقدم الخدمة إتمام الخدمة وينتظر تأكيد العميل.';
      v_customer_title := 'مقدم الخدمة أعلن إتمام الخدمة';
      UPDATE public.customer_orders
      SET service_booking_status = v_next_status,
          service_completed_at = now(),
          status_text = v_status_text
      WHERE order_id = p_order_id
      RETURNING * INTO v_order;
    ELSE
      RAISE EXCEPTION 'إجراء غير معروف لحجز الخدمة.' USING errcode = '22023';
  END CASE;

  INSERT INTO public.customer_order_events(
    order_id, actor_user_id, actor_role, event_type, old_values, new_values, note
  ) VALUES (
    p_order_id, v_user_id, coalesce(nullif(v_provider.provider_type,''),v_provider.role),
    'professional_booking_status_changed',
    jsonb_build_object('service_booking_status', v_old_status),
    jsonb_build_object('service_booking_status', v_next_status, 'status_text', v_status_text),
    v_note
  );

  v_customer_user_id := v_order.customer_user_id;
  IF v_customer_user_id IS NOT NULL THEN
    INSERT INTO public.in_app_notifications(
      event_type, title, body, entity_table, entity_id, audience, recipient_user_id, metadata
    ) VALUES (
      'professional_booking_update', v_customer_title, v_note,
      'customer_orders', p_order_id, 'user', v_customer_user_id,
      jsonb_build_object('order_id', p_order_id, 'category_id', v_category,
        'service_booking_status', v_next_status)
    );
  END IF;
  INSERT INTO public.in_app_notifications(
    event_type, title, body, entity_table, entity_id, audience, recipient_user_id, metadata
  ) VALUES (
    'professional_booking_update', 'تحديث حجز مهني', v_note,
    'customer_orders', p_order_id, 'admin', NULL,
    jsonb_build_object('order_id', p_order_id, 'category_id', v_category,
      'service_booking_status', v_next_status)
  );

  RETURN jsonb_build_object(
    'order_id', p_order_id, 'category_id', v_category,
    'service_booking_status', v_next_status, 'status_text', v_status_text
  );
END;
$function$;

REVOKE ALL ON FUNCTION private.update_professional_service_booking(text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.update_professional_service_booking(text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.update_professional_service_booking(
  p_order_id text,
  p_action text
)
RETURNS jsonb
LANGUAGE sql
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.update_professional_service_booking(p_order_id, p_action);
$function$;

REVOKE ALL ON FUNCTION public.update_professional_service_booking(text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_professional_service_booking(text,text) TO authenticated;

-- Customer confirms that the appointment/service itself was completed.
CREATE OR REPLACE FUNCTION private.confirm_professional_service_completion(p_order_id text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_order public.customer_orders%rowtype;
  v_category text;
  v_provider_user_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول بحساب العميل.' USING errcode = '42501';
  END IF;
  SELECT * INTO v_order
  FROM public.customer_orders
  WHERE order_id = p_order_id AND customer_user_id = v_user_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'الحجز غير موجود ضمن طلبات حسابك.' USING errcode = '42501';
  END IF;
  SELECT min(category_id) INTO v_category
  FROM public.customer_order_items
  WHERE order_id = p_order_id AND category_id IN ('doctor_booking','technicians','lawyers');
  IF v_category IS NULL THEN
    RAISE EXCEPTION 'هذا الطلب ليس حجز خدمة مهنية.' USING errcode = '22023';
  END IF;
  IF v_order.service_booking_status <> 'awaiting_customer_confirmation' THEN
    RAISE EXCEPTION 'لا يمكن تأكيد إتمام الخدمة في الحالة الحالية.' USING errcode = '22023';
  END IF;
  UPDATE public.customer_orders
  SET service_booking_status = 'customer_confirmed',
      customer_service_confirmed_at = now(),
      customer_received_at = now(),
      status_text = 'أكد العميل إتمام الخدمة - بانتظار تأكيد الدفع'
  WHERE order_id = p_order_id
  RETURNING * INTO v_order;

  INSERT INTO public.customer_order_events(
    order_id, actor_user_id, actor_role, event_type, old_values, new_values, note
  ) VALUES (
    p_order_id, v_user_id, 'customer', 'professional_service_customer_confirmed',
    jsonb_build_object('service_booking_status','awaiting_customer_confirmation','customer_service_confirmed_at',NULL),
    jsonb_build_object('service_booking_status','customer_confirmed',
      'customer_service_confirmed_at',v_order.customer_service_confirmed_at),
    'أكد العميل إتمام الكشف أو الزيارة أو الاستشارة.'
  );

  SELECT r.user_id INTO v_provider_user_id
  FROM public.registration_requests r
  WHERE r.id = v_order.assigned_provider_id AND r.status = 'active' AND r.user_id IS NOT NULL
  LIMIT 1;
  IF v_provider_user_id IS NOT NULL THEN
    INSERT INTO public.in_app_notifications(
      event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata
    ) VALUES (
      'professional_booking_update','العميل أكد إتمام الخدمة',
      'أكد العميل إتمام الخدمة. يرجى تأكيد استلام المبلغ النقدي بعد تحصيله.',
      'customer_orders',p_order_id,'user',v_provider_user_id,
      jsonb_build_object('order_id',p_order_id,'category_id',v_category,
        'service_booking_status','customer_confirmed')
    );
  END IF;
  INSERT INTO public.in_app_notifications(
    event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata
  ) VALUES (
    'professional_booking_update','تأكيد العميل إتمام الخدمة',
    'أكد العميل إتمام الخدمة وينتظر تأكيد الدفع من الطرفين.',
    'customer_orders',p_order_id,'admin',NULL,
    jsonb_build_object('order_id',p_order_id,'category_id',v_category,
      'service_booking_status','customer_confirmed')
  );
  RETURN jsonb_build_object('order_id',p_order_id,
    'service_booking_status',v_order.service_booking_status,
    'customer_service_confirmed_at',v_order.customer_service_confirmed_at);
END;
$function$;

REVOKE ALL ON FUNCTION private.confirm_professional_service_completion(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.confirm_professional_service_completion(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.confirm_professional_service_completion(p_order_id text)
RETURNS jsonb
LANGUAGE sql
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.confirm_professional_service_completion(p_order_id);
$function$;

REVOKE ALL ON FUNCTION public.confirm_professional_service_completion(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_professional_service_completion(text) TO authenticated;

-- Customer cash-payment confirmation for professional services.
CREATE OR REPLACE FUNCTION private.confirm_professional_service_customer_payment(p_order_id text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_order public.customer_orders%rowtype;
  v_category text;
  v_provider_user_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول بحساب العميل.' USING errcode = '42501';
  END IF;
  SELECT * INTO v_order
  FROM public.customer_orders
  WHERE order_id = p_order_id AND customer_user_id = v_user_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'الحجز غير موجود ضمن طلبات حسابك.' USING errcode = '42501'; END IF;
  SELECT min(category_id) INTO v_category
  FROM public.customer_order_items
  WHERE order_id = p_order_id AND category_id IN ('doctor_booking','technicians','lawyers');
  IF v_category IS NULL OR v_order.service_booking_status <> 'customer_confirmed'
     OR v_order.customer_received_at IS NULL THEN
    RAISE EXCEPTION 'أكد إتمام الخدمة أولاً قبل تأكيد الدفع.' USING errcode = '22023';
  END IF;
  IF v_order.payment_method <> 'cash_on_delivery' THEN
    RAISE EXCEPTION 'تأكيد الدفع الإلكتروني يتم من خلال بوابة الدفع.' USING errcode = '22023';
  END IF;
  IF v_order.customer_paid_at IS NOT NULL THEN
    RAISE EXCEPTION 'سبق أن أكدت دفع هذا الحجز.' USING errcode = '22023';
  END IF;

  UPDATE public.customer_orders
  SET customer_paid_at = now(),
      payment_status = CASE WHEN merchant_paid_at IS NOT NULL THEN 'confirmed' ELSE 'unpaid' END,
      status_text = CASE WHEN merchant_paid_at IS NOT NULL
        THEN 'تم إتمام الخدمة وتأكيد الدفع'
        ELSE 'أكد العميل الدفع - بانتظار تأكيد مقدم الخدمة' END
  WHERE order_id = p_order_id
  RETURNING * INTO v_order;

  INSERT INTO public.customer_order_events(
    order_id,actor_user_id,actor_role,event_type,old_values,new_values,note
  ) VALUES (
    p_order_id,v_user_id,'customer','professional_customer_payment_confirmed',
    jsonb_build_object('customer_paid_at',NULL,'payment_status','unpaid'),
    jsonb_build_object('customer_paid_at',v_order.customer_paid_at,'payment_status',v_order.payment_status),
    'أكد العميل دفع قيمة الخدمة نقدًا.'
  );

  SELECT r.user_id INTO v_provider_user_id
  FROM public.registration_requests r
  WHERE r.id = v_order.assigned_provider_id AND r.status = 'active' AND r.user_id IS NOT NULL
  LIMIT 1;
  IF v_provider_user_id IS NOT NULL THEN
    INSERT INTO public.in_app_notifications(
      event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata
    ) VALUES (
      'professional_booking_update','العميل أكد دفع قيمة الخدمة',
      'أكد العميل دفع قيمة الخدمة نقدًا. يرجى تأكيد استلام المبلغ بعد تحصيله.',
      'customer_orders',p_order_id,'user',v_provider_user_id,
      jsonb_build_object('order_id',p_order_id,'category_id',v_category,'payment_status',v_order.payment_status)
    );
  END IF;
  INSERT INTO public.in_app_notifications(
    event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata
  ) VALUES (
    'professional_booking_update','تأكيد دفع العميل للخدمة',
    'أكد العميل دفع قيمة الخدمة نقدًا.',
    'customer_orders',p_order_id,'admin',NULL,
    jsonb_build_object('order_id',p_order_id,'category_id',v_category,'payment_status',v_order.payment_status)
  );
  RETURN jsonb_build_object('order_id',p_order_id,'payment_status',v_order.payment_status,
    'customer_paid_at',v_order.customer_paid_at,'merchant_paid_at',v_order.merchant_paid_at);
END;
$function$;

REVOKE ALL ON FUNCTION private.confirm_professional_service_customer_payment(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.confirm_professional_service_customer_payment(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.confirm_professional_service_customer_payment(p_order_id text)
RETURNS jsonb
LANGUAGE sql
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.confirm_professional_service_customer_payment(p_order_id);
$function$;

REVOKE ALL ON FUNCTION public.confirm_professional_service_customer_payment(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_professional_service_customer_payment(text) TO authenticated;

-- Provider confirms actual cash collection; the existing ledger trigger records
-- commission only after both parties confirm payment and the customer confirms completion.
CREATE OR REPLACE FUNCTION private.confirm_professional_service_provider_payment(p_order_id text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_order public.customer_orders%rowtype;
  v_provider_user_id uuid;
  v_category text;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'سجل الدخول بحساب مقدم الخدمة أولاً.' USING errcode = '42501';
  END IF;
  SELECT * INTO v_order FROM public.customer_orders
  WHERE order_id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'الحجز غير موجود.' USING errcode = 'P0002'; END IF;

  SELECT r.user_id INTO v_provider_user_id
  FROM public.registration_requests r
  WHERE r.id = v_order.assigned_provider_id
    AND r.user_id = v_user_id AND r.status = 'active'
    AND r.role IN ('merchant','doctor','technician')
  LIMIT 1;
  IF v_provider_user_id IS NULL THEN
    RAISE EXCEPTION 'هذا الحجز لا يخص حساب مقدم الخدمة الحالي.' USING errcode = '42501';
  END IF;
  SELECT min(category_id) INTO v_category
  FROM public.customer_order_items
  WHERE order_id = p_order_id AND category_id IN ('doctor_booking','technicians','lawyers');
  IF v_category IS NULL OR v_order.service_booking_status <> 'customer_confirmed'
     OR v_order.customer_received_at IS NULL THEN
    RAISE EXCEPTION 'لا يمكن تأكيد التحصيل قبل تأكيد العميل إتمام الخدمة.' USING errcode = '22023';
  END IF;
  IF v_order.payment_method <> 'cash_on_delivery' THEN
    RAISE EXCEPTION 'هذا الحجز ليس دفعًا نقديًا.' USING errcode = '22023';
  END IF;
  IF v_order.merchant_paid_at IS NOT NULL THEN
    RAISE EXCEPTION 'سبق أن أكدت تحصيل قيمة هذا الحجز.' USING errcode = '22023';
  END IF;

  UPDATE public.customer_orders
  SET merchant_paid_at = now(),
      payment_status = CASE WHEN customer_paid_at IS NOT NULL THEN 'confirmed' ELSE 'unpaid' END,
      status_text = CASE WHEN customer_paid_at IS NOT NULL
        THEN 'تم إتمام الخدمة وتأكيد الدفع'
        ELSE 'أكد مقدم الخدمة التحصيل - بانتظار تأكيد العميل' END
  WHERE order_id = p_order_id
  RETURNING * INTO v_order;

  INSERT INTO public.customer_order_events(
    order_id,actor_user_id,actor_role,event_type,old_values,new_values,note
  ) VALUES (
    p_order_id,v_user_id,'professional_provider','professional_provider_payment_confirmed',
    jsonb_build_object('merchant_paid_at',NULL,'payment_status','unpaid'),
    jsonb_build_object('merchant_paid_at',v_order.merchant_paid_at,'payment_status',v_order.payment_status),
    'أكد مقدم الخدمة استلام قيمة الخدمة نقدًا.'
  );

  IF v_order.customer_user_id IS NOT NULL THEN
    INSERT INTO public.in_app_notifications(
      event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata
    ) VALUES (
      'professional_booking_update','مقدم الخدمة أكد استلام المبلغ',
      'أكد مقدم الخدمة استلام قيمة الخدمة نقدًا.',
      'customer_orders',p_order_id,'user',v_order.customer_user_id,
      jsonb_build_object('order_id',p_order_id,'category_id',v_category,'payment_status',v_order.payment_status)
    );
  END IF;
  INSERT INTO public.in_app_notifications(
    event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata
  ) VALUES (
    'professional_booking_update','تأكيد تحصيل مقدم الخدمة',
    'أكد مقدم الخدمة استلام قيمة الخدمة نقدًا.',
    'customer_orders',p_order_id,'admin',NULL,
    jsonb_build_object('order_id',p_order_id,'category_id',v_category,'payment_status',v_order.payment_status)
  );
  RETURN jsonb_build_object('order_id',p_order_id,'payment_status',v_order.payment_status,
    'customer_paid_at',v_order.customer_paid_at,'merchant_paid_at',v_order.merchant_paid_at);
END;
$function$;

REVOKE ALL ON FUNCTION private.confirm_professional_service_provider_payment(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.confirm_professional_service_provider_payment(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.confirm_professional_service_provider_payment(p_order_id text)
RETURNS jsonb
LANGUAGE sql
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.confirm_professional_service_provider_payment(p_order_id);
$function$;

REVOKE ALL ON FUNCTION public.confirm_professional_service_provider_payment(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_professional_service_provider_payment(text) TO authenticated;

-- Customer may cancel only before the provider starts the service.
CREATE OR REPLACE FUNCTION private.cancel_professional_service_booking(p_order_id text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_order public.customer_orders%rowtype;
  v_category text;
  v_provider_user_id uuid;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'يجب تسجيل الدخول بحساب العميل.' USING errcode = '42501'; END IF;
  SELECT * INTO v_order FROM public.customer_orders
  WHERE order_id = p_order_id AND customer_user_id = v_user_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'الحجز غير موجود ضمن طلبات حسابك.' USING errcode = '42501'; END IF;
  SELECT min(category_id) INTO v_category FROM public.customer_order_items
  WHERE order_id = p_order_id AND category_id IN ('doctor_booking','technicians','lawyers');
  IF v_category IS NULL OR coalesce(v_order.service_booking_status,'') NOT IN ('pending_provider','confirmed') THEN
    RAISE EXCEPTION 'لا يمكن إلغاء الحجز بعد بدء الخدمة أو إغلاقه.' USING errcode = '22023';
  END IF;

  UPDATE public.customer_orders
  SET service_booking_status = 'cancelled',
      service_cancellation_reason = 'ألغى العميل الحجز',
      status_text = 'تم إلغاء الحجز من العميل'
  WHERE order_id = p_order_id
  RETURNING * INTO v_order;

  INSERT INTO public.customer_order_events(
    order_id,actor_user_id,actor_role,event_type,old_values,new_values,note
  ) VALUES (
    p_order_id,v_user_id,'customer','professional_booking_cancelled',
    jsonb_build_object('service_booking_status','pending_or_confirmed'),
    jsonb_build_object('service_booking_status','cancelled'),
    'ألغى العميل الحجز قبل بدء الخدمة.'
  );

  SELECT r.user_id INTO v_provider_user_id FROM public.registration_requests r
  WHERE r.id = v_order.assigned_provider_id AND r.status='active' AND r.user_id IS NOT NULL LIMIT 1;
  IF v_provider_user_id IS NOT NULL THEN
    INSERT INTO public.in_app_notifications(
      event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata
    ) VALUES (
      'professional_booking_update','تم إلغاء الحجز',
      'ألغى العميل الحجز قبل بدء الخدمة.',
      'customer_orders',p_order_id,'user',v_provider_user_id,
      jsonb_build_object('order_id',p_order_id,'category_id',v_category,'service_booking_status','cancelled')
    );
  END IF;
  INSERT INTO public.in_app_notifications(
    event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata
  ) VALUES (
    'professional_booking_update','إلغاء حجز مهني',
    'ألغى العميل حجز خدمة مهنية قبل بدء التنفيذ.',
    'customer_orders',p_order_id,'admin',NULL,
    jsonb_build_object('order_id',p_order_id,'category_id',v_category,'service_booking_status','cancelled')
  );
  RETURN jsonb_build_object('order_id',p_order_id,'service_booking_status','cancelled');
END;
$function$;

REVOKE ALL ON FUNCTION private.cancel_professional_service_booking(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.cancel_professional_service_booking(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.cancel_professional_service_booking(p_order_id text)
RETURNS jsonb
LANGUAGE sql
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.cancel_professional_service_booking(p_order_id);
$function$;

REVOKE ALL ON FUNCTION public.cancel_professional_service_booking(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_professional_service_booking(text) TO authenticated;

-- Extend existing provider ledger notifications to the three professional departments.
CREATE OR REPLACE FUNCTION private.notify_provider_financial_ledger_entry()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid;
  v_category text;
  v_department text;
BEGIN
  SELECT r.user_id, d.category_key
  INTO v_user_id, v_category
  FROM public.registration_requests r
  LEFT JOIN public.provider_directory d ON d.provider_id = r.id
  WHERE r.id = NEW.provider_id
    AND r.role IN ('merchant','doctor','technician')
    AND r.status = 'active'
  LIMIT 1;

  IF v_user_id IS NULL OR coalesce(v_category,'') NOT IN (
    'clothing','restaurants','supermarkets','electrical_appliances',
    'spare_parts','home_tools','doctor_booking','technicians','lawyers'
  ) THEN
    RETURN NEW;
  END IF;

  v_department := CASE v_category
    WHEN 'clothing' THEN 'الملابس'
    WHEN 'restaurants' THEN 'المطاعم'
    WHEN 'supermarkets' THEN 'السوبر ماركت'
    WHEN 'electrical_appliances' THEN 'الأجهزة الكهربائية'
    WHEN 'spare_parts' THEN 'قطع الغيار'
    WHEN 'home_tools' THEN 'الأدوات والمستلزمات المنزلية'
    WHEN 'doctor_booking' THEN 'حجز الأطباء'
    WHEN 'technicians' THEN 'الفنيين والعمال'
    WHEN 'lawyers' THEN 'المحاماة والاستشارات القانونية'
    ELSE 'النشاط'
  END;

  INSERT INTO public.in_app_notifications (
    event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata
  ) VALUES (
    'provider_financial_ledger_entry',
    'تم تحديث كشف حساب نشاطك',
    'تم تسجيل خدمة مكتملة في ' || v_department ||
      ' بقيمة ' || coalesce(NEW.service_value,0)::text ||
      ' ج.م، وعمولة دوجري ' || coalesce(NEW.dughry_amount,0)::text || ' ج.م.',
    'provider_financial_ledger',NEW.order_id,'user',v_user_id,
    jsonb_build_object(
      'order_id',NEW.order_id,'department',v_category,
      'service_value',NEW.service_value,'dughry_rate',NEW.dughry_rate,
      'dughry_amount',NEW.dughry_amount,'completed_at',NEW.completed_at
    )
  );
  RETURN NEW;
END;
$function$;
