-- Keep customer order-item lookup inside a private SECURITY DEFINER helper.
-- This avoids requiring Google-authenticated customer SELECT access merely to
-- atomically attach the professional appointment to a freshly-created order.
CREATE OR REPLACE FUNCTION private.create_customer_professional_bookings(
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
SECURITY DEFINER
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
    SELECT 1
    FROM public.customer_order_items i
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

  v_updated := private.set_customer_orders_service_schedule(
    v_order_ids, p_scheduled_at, p_modes, p_notes
  );
  IF v_updated <> cardinality(v_order_ids) THEN
    RAISE EXCEPTION 'لم يتم حفظ جميع مواعيد الحجز.' USING errcode = '40001';
  END IF;

  RETURN v_result;
END;
$function$;

REVOKE ALL ON FUNCTION private.create_customer_professional_bookings(
  text,text,double precision,double precision,text,jsonb,timestamptz,jsonb,text
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.create_customer_professional_bookings(
  text,text,double precision,double precision,text,jsonb,timestamptz,jsonb,text
) TO authenticated;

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
LANGUAGE sql
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.create_customer_professional_bookings(
    p_order_id_prefix,p_governorate_ar,p_latitude,p_longitude,p_address_text,
    p_items,p_scheduled_at,p_modes,p_notes
  );
$function$;

REVOKE ALL ON FUNCTION public.create_customer_professional_bookings(
  text,text,double precision,double precision,text,jsonb,timestamptz,jsonb,text
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_customer_professional_bookings(
  text,text,double precision,double precision,text,jsonb,timestamptz,jsonb,text
) TO authenticated;
