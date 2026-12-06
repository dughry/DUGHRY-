-- Driver-confirmed rate agreements. Pending proposals never apply to a ride.
begin;
create or replace function public.admin_set_transport_driver_rate(
  p_driver_provider_id text,p_rate numeric,p_agreed boolean default false,p_note text default ''
) returns uuid language plpgsql security definer set search_path=''
as $fn$
declare v_id uuid;
begin
  if not private.transport_is_admin() then raise exception 'admin only'; end if;
  if p_rate<0 or p_rate>100 then raise exception 'النسبة يجب أن تكون بين صفر و100.'; end if;
  insert into public.transport_commission_rate_history(
    driver_provider_id,rate_percent,effective_at,agreed_at,agreement_note,created_by
  ) values(p_driver_provider_id,p_rate,now(),null,coalesce(p_note,''),(select auth.uid()))
  returning id into v_id;
  return v_id;
end;
$fn$;
create or replace function public.confirm_transport_commission_rate(p_rate_id uuid)
returns void language plpgsql security definer set search_path=''
as $fn$
declare v_provider text;
begin
  select driver_provider_id into v_provider from public.transport_commission_rate_history
    where id=p_rate_id and agreed_at is null for update;
  if v_provider is null then raise exception 'لا يوجد اقتراح نسبة معلّق.'; end if;
  if not exists(select 1 from public.registration_requests r
    where r.id=v_provider and r.user_id=(select auth.uid())
      and r.provider_type='transportProvider' and r.status='active') then
    raise exception 'هذا الاقتراح ليس لحساب السائق الحالي.';
  end if;
  update public.transport_commission_rate_history
    set agreed_at=now(),effective_at=now()
    where id=p_rate_id and agreed_at is null;
end;
$fn$;
revoke all on function public.confirm_transport_commission_rate(uuid) from public,anon;
grant execute on function public.confirm_transport_commission_rate(uuid) to authenticated;
commit;
