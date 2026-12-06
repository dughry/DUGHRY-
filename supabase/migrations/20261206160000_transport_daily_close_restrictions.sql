-- Daily close automatically restricts only driver operations for unpaid balances.
begin;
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
    greatest(coalesce((select sum(x.commission_amount) from public.transport_ride_accounting x
      where x.driver_provider_id=a.driver_provider_id),0)
      - coalesce((select sum(p.amount_confirmed) from public.transport_payment_submissions p
        where p.driver_provider_id=a.driver_provider_id and p.status in ('confirmed','partially_confirmed')
          and p.reviewed_at<=now()),0),0)
  from public.transport_ride_accounting a
  where a.completed_at>=p_period_start and a.completed_at<p_period_end
  group by a.driver_provider_id;

  if p_period_type='daily' then
    with newly_restricted as (
      insert into public.transport_driver_restrictions(
        driver_provider_id,is_restricted,reason,restricted_at,restricted_by,updated_at
      )
      select l.driver_provider_id,true,'مستحقات غير مسددة بعد إقفال اليوم',(select auth.uid()),(select auth.uid()),now()
      from public.transport_period_close_lines l
      where l.close_id=v_close and l.outstanding_total>0
      on conflict(driver_provider_id) do update set
        is_restricted=true,reason=excluded.reason,restricted_at=now(),
        restricted_by=(select auth.uid()),updated_at=now()
      where not public.transport_driver_restrictions.is_restricted
      returning driver_provider_id
    )
    insert into public.transport_driver_restriction_events(driver_provider_id,action,reason,actor_user_id)
    select driver_provider_id,'restricted','مستحقات غير مسددة بعد إقفال اليوم',(select auth.uid())
    from newly_restricted;
  end if;
  return v_close;
end;
$fn$;
commit;
