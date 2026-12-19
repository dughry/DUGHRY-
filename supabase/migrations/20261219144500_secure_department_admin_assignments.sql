-- Protect department-admin assignments. Only the owner admin can manage
-- assignments; a department admin may read their own active assignments.
ALTER TABLE public.department_admin_assignments ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.department_admin_assignments FROM anon;
REVOKE ALL ON TABLE public.department_admin_assignments FROM authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.department_admin_assignments TO authenticated;

DROP POLICY IF EXISTS department_admin_assignments_owner_manage
ON public.department_admin_assignments;
CREATE POLICY department_admin_assignments_owner_manage
ON public.department_admin_assignments FOR ALL TO authenticated
USING (public.is_dughry_owner_admin())
WITH CHECK (public.is_dughry_owner_admin());

DROP POLICY IF EXISTS department_admin_assignments_read_own
ON public.department_admin_assignments;
CREATE POLICY department_admin_assignments_read_own
ON public.department_admin_assignments FOR SELECT TO authenticated
USING (
  user_id = auth.uid()
  AND coalesce(auth.jwt() -> 'app_metadata' ->> 'role','') = 'department_admin'
);
