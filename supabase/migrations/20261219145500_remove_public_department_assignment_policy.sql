-- Remove the legacy PUBLIC-scoped policy; the authenticated owner-only
-- policy and self-read policy now provide the intended access.
DROP POLICY IF EXISTS "Only Dughry owner manages department admin assignments"
ON public.department_admin_assignments;
