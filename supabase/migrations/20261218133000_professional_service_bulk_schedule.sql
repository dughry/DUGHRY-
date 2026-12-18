-- Bulk transactional schedule update for all provider-split orders in one customer checkout.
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
    SELECT * INTO v_order FROM public.customer_orders
    WHERE order_id = v_order_id AND customer_user_id = auth.uid() FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'أحد الطلبات غير موجود أو لا يتبع حسابك.' USING errcode = '42501';
    END IF;
    IF coalesce(v_order.admin_approval_status, 'pending') IN ('rejected','cancelled','canceled')
       OR coalesce(v_order.delivery_status, '') IN ('completed','cancelled','canceled')
       OR coalesce(v_order.payment_status, '') = 'confirmed' THEN
      RAISE EXCEPTION 'لا يمكن جدولة طلب مغلق أو بدأ تنفيذه.' USING errcode = '22023';
    END IF;
    SELECT min(category_id) INTO v_category FROM public.customer_order_items
    WHERE order_id = v_order_id AND category_id IN ('doctor_booking','technicians','lawyers');
    IF v_category IS NULL THEN
      RAISE EXCEPTION 'أحد الطلبات لا يحتوي على خدمة تتطلب موعدًا.' USING errcode = '22023';
    END IF;
    v_mode := p_modes ->> v_category;
    IF (v_category = 'doctor_booking' AND v_mode NOT IN ('clinic','home_visit','online'))
       OR (v_category = 'technicians' AND v_mode NOT IN ('home_visit','workshop'))
       OR (v_category = 'lawyers' AND v_mode NOT IN ('office','online','phone')) THEN
      RAISE EXCEPTION 'طريقة تقديم الخدمة غير مناسبة لأحد الأقسام.' USING errcode = '22023';
    END IF;
    UPDATE public.customer_orders SET service_scheduled_at = p_scheduled_at,
      service_mode = v_mode, service_notes = left(coalesce(p_notes,''), 1000)
    WHERE order_id = v_order_id;
    v_updated := v_updated + 1;
  END LOOP;
  RETURN v_updated;
END;
$function$;
REVOKE ALL ON FUNCTION public.set_customer_orders_service_schedule(text[],timestamptz,jsonb,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_customer_orders_service_schedule(text[],timestamptz,jsonb,text) TO authenticated;
