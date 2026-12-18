-- REVIEW-ONLY DRAFT. Do not apply to the live project before approval.
-- Scope is limited to lawyers category publication and scoped financial closing.
-- Transport & Mobility is explicitly excluded.

-- 1) Preserve the currently installed directory-sync function and insert one
-- guarded category mapping. Abort if the expected live source has drifted.
DO $migration$
DECLARE
  v_definition text;
  v_old text := 'when new.role = ''technician'' or new.provider_type = ''technician'' then ''technicians''';
  v_new text := v_old || E'\n    when new.provider_type = ''lawyer'' then ''lawyers''';
BEGIN
  SELECT pg_get_functiondef('public.sync_provider_directory_from_registration()'::regprocedure)
    INTO v_definition;
  IF position(v_old in v_definition) = 0 THEN
    RAISE EXCEPTION 'Provider directory trigger function differs from the audited source; stop and review manually.';
  END IF;
  v_definition := replace(v_definition, v_old, v_new);
  EXECUTE v_definition;
END
$migration$;

-- 2) Close only one professional department. This is a SECURITY INVOKER
-- function, guarded by the existing owner-admin check and an explicit allowlist.
-- It snapshots existing ledger entries; it does not calculate/create commission.\n-- Department identity is resolved from the provider registration record, not\n-- provider_directory, so suspended providers' historic ledger entries remain included.
CREATE OR REPLACE FUNCTION public.close_provider_department_financial_period(
  p_category_key text,
  p_period_type text,
  p_period_start date
)
RETURNS integer
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_period_end date;
  v_inserted integer := 0;
BEGIN
  IF auth.uid() IS NULL
     OR NOT coalesce((SELECT public.is_dughry_owner_admin()), false) THEN
    RAISE EXCEPTION 'غير مصرح بإقفال الحسابات المالية' USING errcode = '42501';
  END IF;

  IF p_category_key NOT IN ('doctor_booking', 'technicians', 'lawyers') THEN
    RAISE EXCEPTION 'القسم المالي غير مسموح به' USING errcode = '22023';
  END IF;

  IF p_period_start IS NULL OR p_period_type NOT IN ('daily', 'weekly') THEN
    RAISE EXCEPTION 'نوع أو تاريخ الإقفال غير صحيح' USING errcode = '22023';
  END IF;

  IF p_period_type = 'daily' THEN
    v_period_end := p_period_start;
  ELSE
    IF extract(dow FROM p_period_start) <> 6 THEN
      RAISE EXCEPTION 'بداية الأسبوع المالي يجب أن تكون يوم السبت' USING errcode = '22023';
    END IF;
    v_period_end := p_period_start + 6;
  END IF;

  INSERT INTO public.provider_financial_closings (
    period_type, period_start, period_end,
    provider_id, provider_name, provider_role,
    completed_orders, service_value_total, dughry_commission_total,
    confirmed_paid_orders, confirmed_paid_service_value_total, confirmed_paid_dughry_commission_total,
    unpaid_orders, unpaid_service_value_total, unpaid_dughry_commission_total,
    failed_payment_orders, failed_service_value_total, failed_dughry_commission_total,
    closed_by
  )
  SELECT
    p_period_type, p_period_start, v_period_end,
    l.provider_id, l.provider_name, l.provider_role,
    count(*)::integer,
    coalesce(sum(l.service_value), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount), 0)::numeric(12,2),
    count(*) FILTER (WHERE o.payment_status = 'confirmed')::integer,
    coalesce(sum(l.service_value) FILTER (WHERE o.payment_status = 'confirmed'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) FILTER (WHERE o.payment_status = 'confirmed'), 0)::numeric(12,2),
    count(*) FILTER (WHERE o.payment_status = 'unpaid')::integer,
    coalesce(sum(l.service_value) FILTER (WHERE o.payment_status = 'unpaid'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) FILTER (WHERE o.payment_status = 'unpaid'), 0)::numeric(12,2),
    count(*) FILTER (WHERE o.payment_status = 'failed')::integer,
    coalesce(sum(l.service_value) FILTER (WHERE o.payment_status = 'failed'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) FILTER (WHERE o.payment_status = 'failed'), 0)::numeric(12,2),
    (SELECT auth.uid())
  FROM public.provider_financial_ledger l
  JOIN public.customer_orders o ON o.order_id = l.order_id
  JOIN public.registration_requests r ON r.id = l.provider_id
  WHERE (
      (p_category_key = 'doctor_booking' AND
        (r.provider_type = 'doctor' OR (r.provider_type IS NULL AND r.role = 'doctor')))
      OR
      (p_category_key = 'technicians' AND
        (r.provider_type = 'technician' OR (r.provider_type IS NULL AND r.role = 'technician')))
      OR
      (p_category_key = 'lawyers' AND r.provider_type = 'lawyer')
    )
    AND (timezone('Africa/Cairo', l.completed_at))::date BETWEEN p_period_start AND v_period_end
  GROUP BY l.provider_id, l.provider_name, l.provider_role
  ON CONFLICT (provider_id, period_type, period_start) DO NOTHING;

  GET DIAGNOSTICS v_inserted = ROW_COUNT;
  RETURN v_inserted;
END;
$function$;

REVOKE ALL ON FUNCTION public.close_provider_department_financial_period(text, text, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.close_provider_department_financial_period(text, text, date) TO authenticated;

-- Before deployment: verify the exact installed function, table constraints,
-- RLS policies and grants; run Supabase advisors and test in a zero-cost isolated
-- database. This draft has not been applied or runtime-tested.
