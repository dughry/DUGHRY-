-- DUGHRY professional service scheduling: customer-requested appointments and visits.
-- Adds nullable fields only; existing orders and all existing department/transport workflows remain unchanged.

ALTER TABLE public.customer_orders
  ADD COLUMN IF NOT EXISTS service_scheduled_at timestamptz,
  ADD COLUMN IF NOT EXISTS service_mode text,
  ADD COLUMN IF NOT EXISTS service_notes text;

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
  v_order public.customer_orders%rowtype;
  v_category text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'سجل الدخول بحساب العميل أولاً.' USING errcode = '42501';
  END IF;
  IF p_scheduled_at IS NULL
     OR p_scheduled_at <= now() + interval '15 minutes'
     OR p_scheduled_at > now() + interval '90 days' THEN
    RAISE EXCEPTION 'اختر موعدًا بعد 15 دقيقة وخلال 90 يومًا.' USING errcode = '22023';
  END IF;
  SELECT * INTO v_order FROM public.customer_orders
  WHERE order_id = p_order_id AND customer_user_id = auth.uid() FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'الطلب غير موجود أو لا يتبع حسابك.' USING errcode = '42501';
  END IF;
  IF coalesce(v_order.admin_approval_status, 'pending') IN ('rejected','cancelled','canceled')
     OR coalesce(v_order.delivery_status, '') IN ('completed','cancelled','canceled')
     OR coalesce(v_order.payment_status, '') = 'confirmed' THEN
    RAISE EXCEPTION 'لا يمكن تعديل موعد هذا الطلب بعد بدء تنفيذه أو إغلاقه.' USING errcode = '22023';
  END IF;
  SELECT min(category_id) INTO v_category FROM public.customer_order_items
  WHERE order_id = p_order_id AND category_id IN ('doctor_booking','technicians','lawyers');
  IF v_category IS NULL THEN
    RAISE EXCEPTION 'هذا الطلب لا يحتوي على خدمة تتطلب موعدًا.' USING errcode = '22023';
  END IF;
  IF (v_category = 'doctor_booking' AND p_service_mode NOT IN ('clinic','home_visit','online'))
     OR (v_category = 'technicians' AND p_service_mode NOT IN ('home_visit','workshop'))
     OR (v_category = 'lawyers' AND p_service_mode NOT IN ('office','online','phone')) THEN
    RAISE EXCEPTION 'طريقة تقديم الخدمة غير مناسبة للقسم.' USING errcode = '22023';
  END IF;
  UPDATE public.customer_orders SET service_scheduled_at = p_scheduled_at,
    service_mode = p_service_mode, service_notes = left(coalesce(p_notes,''), 1000)
  WHERE order_id = p_order_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.set_customer_order_service_schedule(text,timestamptz,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_customer_order_service_schedule(text,timestamptz,text,text) TO authenticated;
