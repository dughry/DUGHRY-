-- Give each professional department administrator access only to their assigned section.
-- private.is_department_admin(category_key) is the authority for all scoped checks.

-- Extend restrictive guards without broadening access to unrelated departments.
DROP POLICY IF EXISTS dughry_owner_admin_guard ON public.customer_orders;
CREATE POLICY dughry_owner_admin_guard ON public.customer_orders
AS RESTRICTIVE FOR SELECT TO authenticated
USING (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (
    private.is_department_admin('restaurants')
    AND EXISTS (SELECT 1 FROM public.provider_directory d
      WHERE d.provider_id = customer_orders.assigned_provider_id AND d.category_key='restaurants')
  )
  OR (
    private.is_department_admin('doctor_booking')
    AND EXISTS (SELECT 1 FROM public.provider_directory d
      WHERE d.provider_id = customer_orders.assigned_provider_id AND d.category_key='doctor_booking')
  )
  OR (
    private.is_department_admin('technicians')
    AND EXISTS (SELECT 1 FROM public.provider_directory d
      WHERE d.provider_id = customer_orders.assigned_provider_id AND d.category_key='technicians')
  )
  OR (
    private.is_department_admin('lawyers')
    AND EXISTS (SELECT 1 FROM public.provider_directory d
      WHERE d.provider_id = customer_orders.assigned_provider_id AND d.category_key='lawyers')
  )
);

DROP POLICY IF EXISTS dughry_owner_admin_guard ON public.customer_order_items;
CREATE POLICY dughry_owner_admin_guard ON public.customer_order_items
AS RESTRICTIVE FOR SELECT TO authenticated
USING (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (
    private.is_department_admin('restaurants')
    AND EXISTS (SELECT 1 FROM public.customer_orders o
      JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
      WHERE o.order_id=customer_order_items.order_id AND d.category_key='restaurants')
  )
  OR (
    private.is_department_admin('doctor_booking')
    AND customer_order_items.category_id='doctor_booking'
    AND EXISTS (SELECT 1 FROM public.customer_orders o
      JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
      WHERE o.order_id=customer_order_items.order_id AND d.category_key='doctor_booking')
  )
  OR (
    private.is_department_admin('technicians')
    AND customer_order_items.category_id='technicians'
    AND EXISTS (SELECT 1 FROM public.customer_orders o
      JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
      WHERE o.order_id=customer_order_items.order_id AND d.category_key='technicians')
  )
  OR (
    private.is_department_admin('lawyers')
    AND customer_order_items.category_id='lawyers'
    AND EXISTS (SELECT 1 FROM public.customer_orders o
      JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
      WHERE o.order_id=customer_order_items.order_id AND d.category_key='lawyers')
  )
);

DROP POLICY IF EXISTS dughry_owner_admin_guard ON public.customer_order_events;
CREATE POLICY dughry_owner_admin_guard ON public.customer_order_events
AS RESTRICTIVE FOR SELECT TO authenticated
USING (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (
    private.is_department_admin('restaurants')
    AND EXISTS (SELECT 1 FROM public.customer_orders o
      JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
      WHERE o.order_id=customer_order_events.order_id AND d.category_key='restaurants')
  )
  OR (
    private.is_department_admin('doctor_booking')
    AND EXISTS (SELECT 1 FROM public.customer_orders o
      JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
      WHERE o.order_id=customer_order_events.order_id AND d.category_key='doctor_booking')
  )
  OR (
    private.is_department_admin('technicians')
    AND EXISTS (SELECT 1 FROM public.customer_orders o
      JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
      WHERE o.order_id=customer_order_events.order_id AND d.category_key='technicians')
  )
  OR (
    private.is_department_admin('lawyers')
    AND EXISTS (SELECT 1 FROM public.customer_orders o
      JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
      WHERE o.order_id=customer_order_events.order_id AND d.category_key='lawyers')
  )
);

DROP POLICY IF EXISTS dughry_owner_admin_guard ON public.provider_financial_ledger;
CREATE POLICY dughry_owner_admin_guard ON public.provider_financial_ledger
AS RESTRICTIVE FOR SELECT TO authenticated
USING (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (
    private.is_department_admin('restaurants')
    AND EXISTS (SELECT 1 FROM public.provider_directory d
      WHERE d.provider_id=provider_financial_ledger.provider_id AND d.category_key='restaurants')
  )
  OR (
    private.is_department_admin('doctor_booking')
    AND EXISTS (SELECT 1 FROM public.provider_directory d
      WHERE d.provider_id=provider_financial_ledger.provider_id AND d.category_key='doctor_booking')
  )
  OR (
    private.is_department_admin('technicians')
    AND EXISTS (SELECT 1 FROM public.provider_directory d
      WHERE d.provider_id=provider_financial_ledger.provider_id AND d.category_key='technicians')
  )
  OR (
    private.is_department_admin('lawyers')
    AND EXISTS (SELECT 1 FROM public.provider_directory d
      WHERE d.provider_id=provider_financial_ledger.provider_id AND d.category_key='lawyers')
  )
);

DROP POLICY IF EXISTS dughry_owner_admin_guard ON public.provider_catalog_items;
CREATE POLICY dughry_owner_admin_guard ON public.provider_catalog_items
AS RESTRICTIVE FOR ALL TO authenticated
USING (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (private.is_department_admin('restaurants') AND category_key='restaurants'
      AND EXISTS (SELECT 1 FROM public.provider_directory d
        WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='restaurants'))
  OR (private.is_department_admin('doctor_booking') AND category_key='doctor_booking'
      AND EXISTS (SELECT 1 FROM public.provider_directory d
        WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='doctor_booking'))
  OR (private.is_department_admin('technicians') AND category_key='technicians'
      AND EXISTS (SELECT 1 FROM public.provider_directory d
        WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='technicians'))
  OR (private.is_department_admin('lawyers') AND category_key='lawyers'
      AND EXISTS (SELECT 1 FROM public.provider_directory d
        WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='lawyers'))
)
WITH CHECK (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (private.is_department_admin('restaurants') AND category_key='restaurants'
      AND EXISTS (SELECT 1 FROM public.provider_directory d
        WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='restaurants'))
  OR (private.is_department_admin('doctor_booking') AND category_key='doctor_booking'
      AND EXISTS (SELECT 1 FROM public.provider_directory d
        WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='doctor_booking'))
  OR (private.is_department_admin('technicians') AND category_key='technicians'
      AND EXISTS (SELECT 1 FROM public.provider_directory d
        WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='technicians'))
  OR (private.is_department_admin('lawyers') AND category_key='lawyers'
      AND EXISTS (SELECT 1 FROM public.provider_directory d
        WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='lawyers'))
);

DROP POLICY IF EXISTS dughry_owner_admin_guard ON public.provider_directory;
CREATE POLICY dughry_owner_admin_guard ON public.provider_directory
AS RESTRICTIVE FOR ALL TO authenticated
USING (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (category_key='restaurants' AND private.is_department_admin('restaurants'))
  OR (category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
  OR (category_key='technicians' AND private.is_department_admin('technicians'))
  OR (category_key='lawyers' AND private.is_department_admin('lawyers'))
)
WITH CHECK (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (category_key='restaurants' AND private.is_department_admin('restaurants'))
  OR (category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
  OR (category_key='technicians' AND private.is_department_admin('technicians'))
  OR (category_key='lawyers' AND private.is_department_admin('lawyers'))
);

DROP POLICY IF EXISTS dughry_owner_admin_guard ON public.registration_requests;
CREATE POLICY dughry_owner_admin_guard ON public.registration_requests
AS RESTRICTIVE FOR ALL TO authenticated
USING (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (private.is_department_admin('restaurants') AND EXISTS (
    SELECT 1 FROM public.provider_directory d
    WHERE d.provider_id=registration_requests.id AND d.category_key='restaurants'))
  OR (private.is_department_admin('doctor_booking') AND (
    provider_type='doctor' OR (provider_type IS NULL AND role='doctor') OR EXISTS (
      SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='doctor_booking')))
  OR (private.is_department_admin('technicians') AND (
    provider_type='technician' OR (provider_type IS NULL AND role='technician') OR EXISTS (
      SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='technicians')))
  OR (private.is_department_admin('lawyers') AND (
    provider_type='lawyer' OR (provider_type IS NULL AND role='lawyer') OR EXISTS (
      SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='lawyers')))
)
WITH CHECK (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (private.is_department_admin('restaurants') AND EXISTS (
    SELECT 1 FROM public.provider_directory d
    WHERE d.provider_id=registration_requests.id AND d.category_key='restaurants'))
  OR (private.is_department_admin('doctor_booking') AND (
    provider_type='doctor' OR (provider_type IS NULL AND role='doctor') OR EXISTS (
      SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='doctor_booking')))
  OR (private.is_department_admin('technicians') AND (
    provider_type='technician' OR (provider_type IS NULL AND role='technician') OR EXISTS (
      SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='technicians')))
  OR (private.is_department_admin('lawyers') AND (
    provider_type='lawyer' OR (provider_type IS NULL AND role='lawyer') OR EXISTS (
      SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='lawyers')))
);

DROP POLICY IF EXISTS dughry_owner_admin_guard ON public.in_app_notifications;
CREATE POLICY dughry_owner_admin_guard ON public.in_app_notifications
AS RESTRICTIVE FOR SELECT TO authenticated
USING (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role'), '') <> ALL (ARRAY['admin','department_admin'])
  OR coalesce(public.is_dughry_owner_admin(), false)
  OR (
    private.is_department_admin('restaurants') AND audience='admin'
    AND (
      coalesce(metadata->>'category_id','')='restaurants'
      OR (entity_table='customer_orders' AND EXISTS (
        SELECT 1 FROM public.customer_orders o JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
        WHERE o.order_id=in_app_notifications.entity_id AND d.category_key='restaurants'))
    )
  )
  OR (audience='admin' AND (
    (coalesce(metadata->>'category_id',metadata->>'department','')='doctor_booking' AND private.is_department_admin('doctor_booking'))
    OR (coalesce(metadata->>'category_id',metadata->>'department','')='technicians' AND private.is_department_admin('technicians'))
    OR (coalesce(metadata->>'category_id',metadata->>'department','')='lawyers' AND private.is_department_admin('lawyers'))
  ))
);

-- Scoped permissive policies for professional department administrators.
CREATE POLICY professional_department_admin_read_orders
ON public.customer_orders FOR SELECT TO authenticated
USING (
  (private.is_department_admin('doctor_booking') AND EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=customer_orders.assigned_provider_id AND d.category_key='doctor_booking'))
  OR (private.is_department_admin('technicians') AND EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=customer_orders.assigned_provider_id AND d.category_key='technicians'))
  OR (private.is_department_admin('lawyers') AND EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=customer_orders.assigned_provider_id AND d.category_key='lawyers'))
);

CREATE POLICY professional_department_admin_read_order_items
ON public.customer_order_items FOR SELECT TO authenticated
USING (
  (category_id='doctor_booking' AND private.is_department_admin('doctor_booking') AND EXISTS (
    SELECT 1 FROM public.customer_orders o JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
    WHERE o.order_id=customer_order_items.order_id AND d.category_key='doctor_booking'))
  OR (category_id='technicians' AND private.is_department_admin('technicians') AND EXISTS (
    SELECT 1 FROM public.customer_orders o JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
    WHERE o.order_id=customer_order_items.order_id AND d.category_key='technicians'))
  OR (category_id='lawyers' AND private.is_department_admin('lawyers') AND EXISTS (
    SELECT 1 FROM public.customer_orders o JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
    WHERE o.order_id=customer_order_items.order_id AND d.category_key='lawyers'))
);

CREATE POLICY professional_department_admin_read_order_events
ON public.customer_order_events FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.customer_orders o JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
    WHERE o.order_id=customer_order_events.order_id
      AND ((d.category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
        OR (d.category_key='technicians' AND private.is_department_admin('technicians'))
        OR (d.category_key='lawyers' AND private.is_department_admin('lawyers')))
  )
);

CREATE POLICY professional_department_admin_read_provider_applications
ON public.registration_requests FOR SELECT TO authenticated
USING (
  (private.is_department_admin('doctor_booking') AND (provider_type='doctor' OR (provider_type IS NULL AND role='doctor') OR EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='doctor_booking')))
  OR (private.is_department_admin('technicians') AND (provider_type='technician' OR (provider_type IS NULL AND role='technician') OR EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='technicians')))
  OR (private.is_department_admin('lawyers') AND (provider_type='lawyer' OR (provider_type IS NULL AND role='lawyer') OR EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='lawyers')))
);

CREATE POLICY professional_department_admin_update_provider_applications
ON public.registration_requests FOR UPDATE TO authenticated
USING (
  (private.is_department_admin('doctor_booking') AND (provider_type='doctor' OR (provider_type IS NULL AND role='doctor') OR EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='doctor_booking')))
  OR (private.is_department_admin('technicians') AND (provider_type='technician' OR (provider_type IS NULL AND role='technician') OR EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='technicians')))
  OR (private.is_department_admin('lawyers') AND (provider_type='lawyer' OR (provider_type IS NULL AND role='lawyer') OR EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='lawyers')))
)
WITH CHECK (
  (private.is_department_admin('doctor_booking') AND (provider_type='doctor' OR (provider_type IS NULL AND role='doctor') OR EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='doctor_booking')))
  OR (private.is_department_admin('technicians') AND (provider_type='technician' OR (provider_type IS NULL AND role='technician') OR EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='technicians')))
  OR (private.is_department_admin('lawyers') AND (provider_type='lawyer' OR (provider_type IS NULL AND role='lawyer') OR EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=registration_requests.id AND d.category_key='lawyers')))
);

CREATE POLICY professional_department_admin_manage_provider_directory
ON public.provider_directory FOR ALL TO authenticated
USING (
  (category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
  OR (category_key='technicians' AND private.is_department_admin('technicians'))
  OR (category_key='lawyers' AND private.is_department_admin('lawyers'))
)
WITH CHECK (
  (category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
  OR (category_key='technicians' AND private.is_department_admin('technicians'))
  OR (category_key='lawyers' AND private.is_department_admin('lawyers'))
);

CREATE POLICY professional_department_admin_manage_provider_catalog
ON public.provider_catalog_items FOR ALL TO authenticated
USING (
  (category_key='doctor_booking' AND private.is_department_admin('doctor_booking') AND EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='doctor_booking'))
  OR (category_key='technicians' AND private.is_department_admin('technicians') AND EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='technicians'))
  OR (category_key='lawyers' AND private.is_department_admin('lawyers') AND EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='lawyers'))
)
WITH CHECK (
  (category_key='doctor_booking' AND private.is_department_admin('doctor_booking') AND EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='doctor_booking'))
  OR (category_key='technicians' AND private.is_department_admin('technicians') AND EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='technicians'))
  OR (category_key='lawyers' AND private.is_department_admin('lawyers') AND EXISTS (
    SELECT 1 FROM public.provider_directory d WHERE d.provider_id=provider_catalog_items.provider_id AND d.category_key='lawyers'))
);

CREATE POLICY professional_department_admin_manage_commission_rates
ON public.provider_commission_rates FOR ALL TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.provider_directory d
    WHERE d.provider_id=provider_commission_rates.provider_id
      AND ((d.category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
        OR (d.category_key='technicians' AND private.is_department_admin('technicians'))
        OR (d.category_key='lawyers' AND private.is_department_admin('lawyers'))))
)
WITH CHECK (
  EXISTS (SELECT 1 FROM public.provider_directory d
    WHERE d.provider_id=provider_commission_rates.provider_id
      AND ((d.category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
        OR (d.category_key='technicians' AND private.is_department_admin('technicians'))
        OR (d.category_key='lawyers' AND private.is_department_admin('lawyers'))))
);

CREATE POLICY professional_department_admin_read_provider_financial_ledger
ON public.provider_financial_ledger FOR SELECT TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.provider_directory d
    WHERE d.provider_id=provider_financial_ledger.provider_id
      AND ((d.category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
        OR (d.category_key='technicians' AND private.is_department_admin('technicians'))
        OR (d.category_key='lawyers' AND private.is_department_admin('lawyers'))))
);

CREATE POLICY professional_department_admin_read_provider_financial_closings
ON public.provider_financial_closings FOR SELECT TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.provider_directory d
    WHERE d.provider_id=provider_financial_closings.provider_id
      AND ((d.category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
        OR (d.category_key='technicians' AND private.is_department_admin('technicians'))
        OR (d.category_key='lawyers' AND private.is_department_admin('lawyers'))))
);

CREATE POLICY professional_department_admin_insert_provider_financial_closings
ON public.provider_financial_closings FOR INSERT TO authenticated
WITH CHECK (
  closed_by = auth.uid()
  AND EXISTS (SELECT 1 FROM public.provider_directory d
    WHERE d.provider_id=provider_financial_closings.provider_id
      AND ((d.category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
        OR (d.category_key='technicians' AND private.is_department_admin('technicians'))
        OR (d.category_key='lawyers' AND private.is_department_admin('lawyers'))))
);

CREATE POLICY professional_department_admin_read_admin_notifications
ON public.in_app_notifications FOR SELECT TO authenticated
USING (
  audience='admin'
  AND coalesce(metadata->>'category_id',metadata->>'department','') IN ('doctor_booking','technicians','lawyers')
  AND private.is_department_admin(coalesce(metadata->>'category_id',metadata->>'department',''))
);

CREATE OR REPLACE FUNCTION public.close_provider_department_financial_period(
  p_category_key text,
  p_period_type text,
  p_period_start date
)
RETURNS integer
LANGUAGE plpgsql
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_period_end date;
  v_inserted integer := 0;
BEGIN
  IF auth.uid() IS NULL OR NOT coalesce(private.is_department_admin(p_category_key), false) THEN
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
