-- Allow each professional department admin to read its own new-order notifications,
-- including older notification payloads that identify the order only by entity_table/id.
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
        SELECT 1 FROM public.customer_orders o
        JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
        WHERE o.order_id=in_app_notifications.entity_id AND d.category_key='restaurants'))
    )
  )
  OR (
    audience='admin' AND (
      (coalesce(metadata->>'category_id',metadata->>'department','')='doctor_booking'
        AND private.is_department_admin('doctor_booking'))
      OR (coalesce(metadata->>'category_id',metadata->>'department','')='technicians'
        AND private.is_department_admin('technicians'))
      OR (coalesce(metadata->>'category_id',metadata->>'department','')='lawyers'
        AND private.is_department_admin('lawyers'))
      OR (entity_table='customer_orders' AND EXISTS (
        SELECT 1 FROM public.customer_orders o
        JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
        WHERE o.order_id=in_app_notifications.entity_id
          AND ((d.category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
            OR (d.category_key='technicians' AND private.is_department_admin('technicians'))
            OR (d.category_key='lawyers' AND private.is_department_admin('lawyers'))
          )
      ))
    )
  )
);

DROP POLICY IF EXISTS professional_department_admin_read_admin_notifications
ON public.in_app_notifications;
CREATE POLICY professional_department_admin_read_admin_notifications
ON public.in_app_notifications FOR SELECT TO authenticated
USING (
  audience='admin'
  AND (
    (coalesce(metadata->>'category_id',metadata->>'department','') IN ('doctor_booking','technicians','lawyers')
      AND private.is_department_admin(coalesce(metadata->>'category_id',metadata->>'department','')))
    OR (entity_table='customer_orders' AND EXISTS (
      SELECT 1 FROM public.customer_orders o
      JOIN public.provider_directory d ON d.provider_id=o.assigned_provider_id
      WHERE o.order_id=in_app_notifications.entity_id
        AND ((d.category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
          OR (d.category_key='technicians' AND private.is_department_admin('technicians'))
          OR (d.category_key='lawyers' AND private.is_department_admin('lawyers'))
        )
    ))
  )
);
