-- Department admins may read their section's directory. Directory rows are
-- maintained by the registration approval trigger and remain owner-admin managed.
DROP POLICY IF EXISTS professional_department_admin_manage_provider_directory
ON public.provider_directory;

CREATE POLICY professional_department_admin_read_provider_directory
ON public.provider_directory FOR SELECT TO authenticated
USING (
  (category_key='doctor_booking' AND private.is_department_admin('doctor_booking'))
  OR (category_key='technicians' AND private.is_department_admin('technicians'))
  OR (category_key='lawyers' AND private.is_department_admin('lawyers'))
);
