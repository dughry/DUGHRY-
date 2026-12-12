-- Department-scoped administrator foundation.
-- This migration is additive: it does not grant department access to existing
-- admin accounts and does not change any existing department/table policies.
create table if not exists public.department_admin_assignments (
  user_id uuid not null references auth.users(id) on delete cascade,
  department_key text not null
    check (department_key ~ '^[a-z][a-z0-9_]{1,63}$'),
  is_active boolean not null default true,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, department_key)
);

create index if not exists department_admin_assignments_active_department_idx
  on public.department_admin_assignments (department_key, user_id)
  where is_active = true;

alter table public.department_admin_assignments enable row level security;

revoke all on public.department_admin_assignments from anon, authenticated;
grant select, insert, update, delete on public.department_admin_assignments to authenticated;

drop policy if exists "Only Dughry owner manages department admin assignments"
  on public.department_admin_assignments;
create policy "Only Dughry owner manages department admin assignments"
  on public.department_admin_assignments
  for all
  to authenticated
  using (coalesce(public.is_dughry_owner_admin(), false))
  with check (coalesce(public.is_dughry_owner_admin(), false));

create or replace function public.is_dughry_department_admin(p_department_key text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select coalesce(
    auth.uid() is not null
    and coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
    and (
      public.is_dughry_owner_admin()
      or exists (
        select 1
        from public.department_admin_assignments a
        where a.user_id = auth.uid()
          and a.department_key = p_department_key
          and a.is_active = true
      )
    ),
    false
  );
$function$;

revoke all on function public.is_dughry_department_admin(text) from public, anon;
grant execute on function public.is_dughry_department_admin(text) to authenticated;
