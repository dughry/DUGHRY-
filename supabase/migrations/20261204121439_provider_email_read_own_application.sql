-- Let authenticated email/password provider accounts read only their own
-- provider application record, which is required to resolve their provider id.
begin;
drop policy if exists provider_email_read_own_application on public.registration_requests;
create policy provider_email_read_own_application
  on public.registration_requests
  for select to authenticated
  using (
    (select auth.uid()) is not null
    and user_id = (select auth.uid())
    and role in ('merchant', 'doctor', 'technician')
  );
commit;