-- Daily/weekly immutable transport settlement snapshots. Draft only; not applied.
begin;

create or replace function public.admin_review_transport_payment(
  p_submission_id uuid,p_action text,p_confirmed_amount numeric default 0,p_note text default ''
) returns void language plpgsql security definer set search_path=''
as $fn$
declare v_row public.transport_payment_submissions%rowtype; v_due numeric(12,2);
begin
  if not private.transport_is_admin() then raise exception 'admin only'; end if;
  select * into v_row from public.transport_payment_submissions where id=p_submission_id for update;
  if not found or v_row.status<>'pending' then raise exception 'طلب الدفع غير متاح للمراجعة.'; end if;
  if p_action not in ('confirm','partial','reject') then raise exception 'إجراء غير صحيح.'; end if;
  if p_action='reject' then
    update public.transport_payment_submissions set status='rejected',admin_note=coalesce(p_note,''),
      reviewed_at=now(),reviewed_by=(select auth.uid()) where id=p_submission_id;
    return;
  end if;
  if p_confirmed_amount<=0 or p_confirmed_amount>v_row.amount_submitted then raise exception 'قيمة التحصيل غير صحيحة.'; end if;
  update public.transport_payment_submissions set
    status=case when p_confirmed_amount=v_row.amount_submitted then 'confirmed' else 'partially_confirmed' end,
    amount_confirmed=p_confirmed_amount,admin_note=coalesce(p_note,''),reviewed_at=now(),reviewed_by=(select auth.uid())
  where id=p_submission_id;
  select greatest(coalesce((select sum(a.commission_amount) from public.transport_ride_accounting a
      where a.driver_provider_id=v_row.driver_provider_id),0)
    - coalesce((select sum(p.amount_confirmed) from public.transport_payment_submissions p
      where p.driver_provider_id=v_row.driver_provider_id and p.status in ('confirmed','partially_confirmed')),0),0)
    into v_due;
  if v_due<=0 then
    update public.transport_driver_restrictions set is_restricted=false,reason='تمت تسوية كامل المستحقات',
      reinstated_at=now(),reinstated_by=(select auth.uid()),updated_at=now()
      where driver_provider_id=v_row.driver_provider_id;
    insert into public.transport_driver_restriction_events(driver_provider_id,action,reason,actor_user_id)
      values(v_row.driver_provider_id,'reinstated','تمت تسوية كامل المستحقات',(select auth.uid()));
  end if;
end;
$fn$;

create or replace function public.admin_close_transport_period(
  p_period_type text,p_period_start timestamptz,p_period_end timestamptz
) returns uuid language plpgsql security definer set search_path=''
as $fn$
declare v_close uuid;
begin
  if not private.transport_is_admin() then raise exception 'admin only'; end if;
  if p_period_type not in ('daily','weekly') or p_period_end<=p_period_start then
    raise exception 'فترة الإقفال غير صحيحة.';
  end if;
  insert into public.transport_period_closes(period_type,period_start,period_end,closed_by)
    values(p_period_type,p_period_start,p_period_end,(select auth.uid()))
    on conflict(period_type,period_start,period_end) do nothing
    returning id into v_close;
  if v_close is null then
    select id into v_close from public.transport_period_closes
      where period_type=p_period_type and period_start=p_period_start and period_end=p_period_end;
    return v_close;
  end if;
  insert into public.transport_period_close_lines(
    close_id,driver_provider_id,rides_count,fare_total,commission_total,paid_total,outstanding_total
  )
  select v_close,a.driver_provider_id,count(*)::integer,sum(a.fare_collected),sum(a.commission_amount),
    coalesce((select sum(p.amount_confirmed) from public.transport_payment_submissions p
      where p.driver_provider_id=a.driver_provider_id and p.status in ('confirmed','partially_confirmed')
        and p.reviewed_at<=now()),0),
    greatest(sum(a.commission_amount)
      - coalesce((select sum(p.amount_confirmed) from public.transport_payment_submissions p
        where p.driver_provider_id=a.driver_provider_id and p.status in ('confirmed','partially_confirmed')
          and p.reviewed_at<=now()),0),0)
  from public.transport_ride_accounting a
  where a.completed_at>=p_period_start and a.completed_at<p_period_end
  group by a.driver_provider_id;
  return v_close;
end;
$fn$;

revoke all on function public.admin_close_transport_period(text,timestamptz,timestamptz) from public,anon,authenticated;
grant execute on function public.admin_close_transport_period(text,timestamptz,timestamptz) to authenticated;

commit;
