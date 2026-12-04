-- Restrict the existing admin role to the verified DUGHRY owner identity.
begin;

create or replace function public.is_dughry_owner_admin()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $function$
  select coalesce(
    auth.uid() = 'fb3cb85d-9144-4056-84ec-8ed770317d18'::uuid
    and lower(coalesce(auth.jwt() ->> 'email', '')) = 'nuoranmasr@gmail.com'
    and coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin',
    false
  );
$function$;

revoke all on function public.is_dughry_owner_admin() from public;
grant execute on function public.is_dughry_owner_admin() to authenticated;

-- Restrictive policies are ANDed with existing permissive policies. They leave
-- ordinary customer/provider access unchanged, while blocking any other user
-- whose JWT carries the admin role.
do $block$
declare
  target record;
begin
  for target in
    select n.nspname as schema_name, c.relname as table_name
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind = 'r'
      and c.relrowsecurity
  loop
    execute format(
      'drop policy if exists %I on %I.%I',
      'dughry_owner_admin_guard', target.schema_name, target.table_name
    );
    execute format(
      'create policy %I on %I.%I as restrictive for all to authenticated using (coalesce(auth.jwt() -> %L ->> %L, %L) <> %L or public.is_dughry_owner_admin()) with check (coalesce(auth.jwt() -> %L ->> %L, %L) <> %L or public.is_dughry_owner_admin())',
      'dughry_owner_admin_guard', target.schema_name, target.table_name,
      'app_metadata', 'role', '', 'admin',
      'app_metadata', 'role', '', 'admin'
    );
  end loop;
end
$block$;

commit;
