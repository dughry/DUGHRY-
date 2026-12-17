-- Product departments: financial closing depends on completed provider/customer/payment confirmations,
-- not on a separate DUGHRY admin approval of each order.
-- Scope: electrical appliances, home tools, and spare parts only.
-- Transportation functions and workflows are intentionally untouched.

CREATE OR REPLACE FUNCTION public.close_electrical_appliances_financial_period(
  p_period_type text,
  p_period_start date
)
RETURNS integer
LANGUAGE plpgsql
SET search_path TO ''
AS $function$
DECLARE
  v_period_end date;
  v_inserted integer := 0;
BEGIN
  IF auth.uid() IS NULL
     OR NOT COALESCE((SELECT public.is_dughry_owner_admin()), false) THEN
    RAISE EXCEPTION 'غير مصرح بإقفال حسابات الأجهزة الكهربائية المالية'
      USING errcode = '42501';
  END IF;
  IF p_period_start IS NULL
     OR p_period_type IS NULL
     OR p_period_type NOT IN ('daily', 'weekly') THEN
    RAISE EXCEPTION 'نوع أو تاريخ الإقفال غير صحيح'
      USING errcode = '22023';
  END IF;

  IF p_period_type = 'daily' THEN
    v_period_end := p_period_start;
  ELSE
    IF EXTRACT(dow FROM p_period_start) <> 6 THEN
      RAISE EXCEPTION 'بداية الأسبوع المالي يجب أن تكون يوم السبت'
        USING errcode = '22023';
    END IF;
    v_period_end := p_period_start + 6;
  END IF;

  INSERT INTO public.provider_financial_closings (
    period_type, period_start, period_end,
    provider_id, provider_name, provider_role,
    completed_orders, service_value_total, dughry_commission_total,
    confirmed_paid_orders, confirmed_paid_service_value_total,
    confirmed_paid_dughry_commission_total,
    unpaid_orders, unpaid_service_value_total, unpaid_dughry_commission_total,
    failed_payment_orders, failed_service_value_total, failed_dughry_commission_total,
    closed_by
  )
  SELECT
    p_period_type, p_period_start, v_period_end,
    l.provider_id, l.provider_name, l.provider_role,
    COUNT(*)::integer,
    COALESCE(SUM(l.service_value), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount), 0)::numeric(12,2),
    COUNT(*) FILTER (WHERE o.payment_status = 'confirmed')::integer,
    COALESCE(SUM(l.service_value) FILTER (WHERE o.payment_status = 'confirmed'), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount) FILTER (WHERE o.payment_status = 'confirmed'), 0)::numeric(12,2),
    COUNT(*) FILTER (WHERE o.payment_status = 'unpaid')::integer,
    COALESCE(SUM(l.service_value) FILTER (WHERE o.payment_status = 'unpaid'), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount) FILTER (WHERE o.payment_status = 'unpaid'), 0)::numeric(12,2),
    COUNT(*) FILTER (WHERE o.payment_status = 'failed')::integer,
    COALESCE(SUM(l.service_value) FILTER (WHERE o.payment_status = 'failed'), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount) FILTER (WHERE o.payment_status = 'failed'), 0)::numeric(12,2),
    (SELECT auth.uid())
  FROM public.provider_financial_ledger l
  JOIN public.customer_orders o ON o.order_id = l.order_id
  JOIN public.registration_requests r ON r.id = l.provider_id
  LEFT JOIN public.provider_directory d ON d.provider_id = l.provider_id
  WHERE (
      COALESCE(r.provider_type, '') = 'electricalApplianceShopOwner'
      OR d.category_key = 'electrical_appliances'
    )
    AND (timezone('Africa/Cairo', l.completed_at))::date
      BETWEEN p_period_start AND v_period_end
  GROUP BY l.provider_id, l.provider_name, l.provider_role
  ON CONFLICT (provider_id, period_type, period_start) DO NOTHING;

  GET DIAGNOSTICS v_inserted = ROW_COUNT;
  RETURN v_inserted;
END;
$function$;

CREATE OR REPLACE FUNCTION public.close_home_tools_financial_period(
  p_period_type text,
  p_period_start date
)
RETURNS integer
LANGUAGE plpgsql
SET search_path TO ''
AS $function$
DECLARE
  v_period_end date;
  v_inserted integer := 0;
BEGIN
  IF auth.uid() IS NULL
     OR NOT COALESCE((SELECT public.is_dughry_owner_admin()), false) THEN
    RAISE EXCEPTION 'غير مصرح بإقفال حسابات الأدوات والمستلزمات المنزلية المالية'
      USING errcode = '42501';
  END IF;
  IF p_period_start IS NULL
     OR p_period_type IS NULL
     OR p_period_type NOT IN ('daily', 'weekly') THEN
    RAISE EXCEPTION 'نوع أو تاريخ الإقفال غير صحيح'
      USING errcode = '22023';
  END IF;

  IF p_period_type = 'daily' THEN
    v_period_end := p_period_start;
  ELSE
    IF EXTRACT(dow FROM p_period_start) <> 6 THEN
      RAISE EXCEPTION 'بداية الأسبوع المالي يجب أن تكون يوم السبت'
        USING errcode = '22023';
    END IF;
    v_period_end := p_period_start + 6;
  END IF;

  INSERT INTO public.provider_financial_closings (
    period_type, period_start, period_end,
    provider_id, provider_name, provider_role,
    completed_orders, service_value_total, dughry_commission_total,
    confirmed_paid_orders, confirmed_paid_service_value_total,
    confirmed_paid_dughry_commission_total,
    unpaid_orders, unpaid_service_value_total, unpaid_dughry_commission_total,
    failed_payment_orders, failed_service_value_total, failed_dughry_commission_total,
    closed_by
  )
  SELECT
    p_period_type, p_period_start, v_period_end,
    l.provider_id, l.provider_name, l.provider_role,
    COUNT(*)::integer,
    COALESCE(SUM(l.service_value), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount), 0)::numeric(12,2),
    COUNT(*) FILTER (WHERE o.payment_status = 'confirmed')::integer,
    COALESCE(SUM(l.service_value) FILTER (WHERE o.payment_status = 'confirmed'), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount) FILTER (WHERE o.payment_status = 'confirmed'), 0)::numeric(12,2),
    COUNT(*) FILTER (WHERE o.payment_status = 'unpaid')::integer,
    COALESCE(SUM(l.service_value) FILTER (WHERE o.payment_status = 'unpaid'), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount) FILTER (WHERE o.payment_status = 'unpaid'), 0)::numeric(12,2),
    COUNT(*) FILTER (WHERE o.payment_status = 'failed')::integer,
    COALESCE(SUM(l.service_value) FILTER (WHERE o.payment_status = 'failed'), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount) FILTER (WHERE o.payment_status = 'failed'), 0)::numeric(12,2),
    (SELECT auth.uid())
  FROM public.provider_financial_ledger l
  JOIN public.customer_orders o ON o.order_id = l.order_id
  JOIN public.registration_requests r ON r.id = l.provider_id
  LEFT JOIN public.provider_directory d ON d.provider_id = l.provider_id
  WHERE (
      COALESCE(r.provider_type, '') = 'homeToolsShopOwner'
      OR d.category_key = 'home_tools'
    )
    AND (timezone('Africa/Cairo', l.completed_at))::date
      BETWEEN p_period_start AND v_period_end
  GROUP BY l.provider_id, l.provider_name, l.provider_role
  ON CONFLICT (provider_id, period_type, period_start) DO NOTHING;

  GET DIAGNOSTICS v_inserted = ROW_COUNT;
  RETURN v_inserted;
END;
$function$;

CREATE OR REPLACE FUNCTION public.close_spare_parts_financial_period(
  p_period_type text,
  p_period_start date
)
RETURNS integer
LANGUAGE plpgsql
SET search_path TO ''
AS $function$
DECLARE
  v_period_end date;
  v_inserted integer := 0;
BEGIN
  IF auth.uid() IS NULL
     OR NOT COALESCE((SELECT public.is_dughry_owner_admin()), false) THEN
    RAISE EXCEPTION 'غير مصرح بإقفال حسابات قطع الغيار المالية'
      USING errcode = '42501';
  END IF;
  IF p_period_start IS NULL
     OR p_period_type IS NULL
     OR p_period_type NOT IN ('daily', 'weekly') THEN
    RAISE EXCEPTION 'نوع أو تاريخ الإقفال غير صحيح'
      USING errcode = '22023';
  END IF;

  IF p_period_type = 'daily' THEN
    v_period_end := p_period_start;
  ELSE
    IF EXTRACT(dow FROM p_period_start) <> 6 THEN
      RAISE EXCEPTION 'بداية الأسبوع المالي يجب أن تكون يوم السبت'
        USING errcode = '22023';
    END IF;
    v_period_end := p_period_start + 6;
  END IF;

  INSERT INTO public.provider_financial_closings (
    period_type, period_start, period_end,
    provider_id, provider_name, provider_role,
    completed_orders, service_value_total, dughry_commission_total,
    confirmed_paid_orders, confirmed_paid_service_value_total,
    confirmed_paid_dughry_commission_total,
    unpaid_orders, unpaid_service_value_total, unpaid_dughry_commission_total,
    failed_payment_orders, failed_service_value_total, failed_dughry_commission_total,
    closed_by
  )
  SELECT
    p_period_type, p_period_start, v_period_end,
    l.provider_id, l.provider_name, l.provider_role,
    COUNT(*)::integer,
    COALESCE(SUM(l.service_value), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount), 0)::numeric(12,2),
    COUNT(*) FILTER (WHERE o.payment_status = 'confirmed')::integer,
    COALESCE(SUM(l.service_value) FILTER (WHERE o.payment_status = 'confirmed'), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount) FILTER (WHERE o.payment_status = 'confirmed'), 0)::numeric(12,2),
    COUNT(*) FILTER (WHERE o.payment_status = 'unpaid')::integer,
    COALESCE(SUM(l.service_value) FILTER (WHERE o.payment_status = 'unpaid'), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount) FILTER (WHERE o.payment_status = 'unpaid'), 0)::numeric(12,2),
    COUNT(*) FILTER (WHERE o.payment_status = 'failed')::integer,
    COALESCE(SUM(l.service_value) FILTER (WHERE o.payment_status = 'failed'), 0)::numeric(12,2),
    COALESCE(SUM(l.dughry_amount) FILTER (WHERE o.payment_status = 'failed'), 0)::numeric(12,2),
    (SELECT auth.uid())
  FROM public.provider_financial_ledger l
  JOIN public.customer_orders o ON o.order_id = l.order_id
  JOIN public.registration_requests r ON r.id = l.provider_id
  LEFT JOIN public.provider_directory d ON d.provider_id = l.provider_id
  WHERE (
      COALESCE(r.provider_type, '') = 'sparePartsShopOwner'
      OR d.category_key = 'spare_parts'
    )
    AND (timezone('Africa/Cairo', l.completed_at))::date
      BETWEEN p_period_start AND v_period_end
  GROUP BY l.provider_id, l.provider_name, l.provider_role
  ON CONFLICT (provider_id, period_type, period_start) DO NOTHING;

  GET DIAGNOSTICS v_inserted = ROW_COUNT;
  RETURN v_inserted;
END;
$function$;
