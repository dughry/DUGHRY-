-- Ensure manual driver restrictions remain independent from debt settlement.
begin;
create or replace function public.admin_set_transport_driver_restriction(
  p_driver_provider_id text,p_restricted boolean,p_reason text default ''
) returns void language plpgsql security definer set search_path=''
as $fn$
begin
  if not private.transport_is_admin() then raise exception 'admin only'; end if;
  insert into public.transport_driver_restrictions(
    driver_provider_id,is_restricted,reason,restricted_at,restricted_by,updated_at
  ) values(
    p_driver_provider_id,p_restricted,
    case when p_restricted then 'إيقاف إداري: '||coalesce(p_reason,'') else '' end,
    case when p_restricted then now() end,
    case when p_restricted then (select auth.uid()) end,now()
  )
  on conflict(driver_provider_id) do update set
    is_restricted=excluded.is_restricted,reason=excluded.reason,
    restricted_at=case when excluded.is_restricted then now() else transport_driver_restrictions.restricted_at end,
    restricted_by=case when excluded.is_restricted then (select auth.uid()) else transport_driver_restrictions.restricted_by end,
    reinstated_at=case when not excluded.is_restricted then now() else transport_driver_restrictions.reinstated_at end,
    reinstated_by=case when not excluded.is_restricted then (select auth.uid()) else transport_driver_restrictions.reinstated_by end,
    updated_at=now();
  insert into public.transport_driver_restriction_events(driver_provider_id,action,reason,actor_user_id)
  values(p_driver_provider_id,case when p_restricted then 'restricted' else 'reinstated' end,
    case when p_restricted then 'إيقاف إداري: '||coalesce(p_reason,'') else 'إعادة تفعيل إداري' end,
    (select auth.uid()));
end;
$fn$;

-- Write a reinstatement event only when an automatic debt restriction was actually cleared.
create or replace function public.admin_review_transport_payment(
  p_submission_id uuid,p_action text,p_confirmed_amount numeric default 0,p_note text default ''
) returns void language plpgsql security definer set search_path=''
as $fn$
declare
  v_row public.transport_payment_submissions%rowtype;
  v_due numeric(12,2);
  v_cleared text;
begin
  if not private.transport_is_admin() then raise exception 'admin only'; end if;
  select * into v_row from public.transport_payment_submissions
    where id=p_submission_id for update;
  if not found or v_row.status<>'pending' then raise exception 'طلب الدفع غير متاح للمراجعة.'; end if;
  perform pg_advisory_xact_lock(hashtextextended(v_row.driver_provider_id,0));
  if p_action not in ('confirm','partial','reject') then raise exception 'إجراء غير صحيح.'; end if;
  if p_action='reject' then
    update public.transport_payment_submissions set status='rejected',
      admin_note=coalesce(p_note,''),reviewed_at=now(),reviewed_by=(select auth.uid())
      where id=p_submission_id;
    return;
  end if;
  select greatest(
    coalesce((select sum(a.commission_amount) from public.transport_ride_accounting a
      where a.driver_provider_id=v_row.driver_provider_id),0)
    - coalesce((select sum(p.amount_confirmed) from public.transport_payment_submissions p
      where p.driver_provider_id=v_row.driver_provider_id
        and p.status in ('confirmed','partially_confirmed')),0),0)
    into v_due;
  if p_confirmed_amount<=0 or p_confirmed_amount>v_row.amount_submitted
     or p_confirmed_amount>v_due then
    raise exception 'المبلغ أكبر من المستحق المتبقي للسائق (%).',v_due;
  end if;
  update public.transport_payment_submissions set
    status=case when p_confirmed_amount=amount_submitted then 'confirmed' else 'partially_confirmed' end,
    amount_confirmed=p_confirmed_amount,admin_note=coalesce(p_note,''),
    reviewed_at=now(),reviewed_by=(select auth.uid())
    where id=p_submission_id;
  if v_due-p_confirmed_amount<=0.005 then
    update public.transport_driver_restrictions set is_restricted=false,
      reason='',reinstated_at=now(),reinstated_by=(select auth.uid()),updated_at=now()
      where driver_provider_id=v_row.driver_provider_id and is_restricted
        and reason like 'مستحقات غير مسددة%'
      returning driver_provider_id into v_cleared;
    if v_cleared is not null then
      insert into public.transport_driver_restriction_events(driver_provider_id,action,reason,actor_user_id)
      values(v_cleared,'reinstated','تمت تسوية مستحقات الدين',(select auth.uid()));
    end if;
  end if;
end;
$fn$;
revoke all on function public.admin_set_transport_driver_restriction(text,boolean,text) from public,anon;
grant execute on function public.admin_set_transport_driver_restriction(text,boolean,text) to authenticated;
revoke all on function public.admin_review_transport_payment(uuid,text,numeric,text) from public,anon;
grant execute on function public.admin_review_transport_payment(uuid,text,numeric,text) to authenticated;
commit;