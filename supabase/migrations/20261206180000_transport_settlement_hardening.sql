-- DUGHRY transport settlement hardening. Additive follow-up to 1200-1700.
begin;

-- Match the existing production owner identity guard; never trust a generic JWT role.
create or replace function private.transport_is_admin()
returns boolean language sql stable security definer set search_path=''
as $fn$ select coalesce((select public.is_dughry_owner_admin()),false); $fn$;

-- A debt restriction blocks new offers/assignments only; it must not interrupt
-- an already accepted customer ride.
drop trigger if exists transport_guard_restricted_ride on public.transport_rides;

-- Record only a real fare. The legacy status RPC cannot complete rides anymore.
create or replace function private.transport_record_completed_ride()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_driver_user uuid; v_rate numeric(6,3);
begin
  if new.status='completed' and old.status is distinct from 'completed'
     and new.assigned_driver_provider_id is not null then
    if new.fare_collected is null or new.fare_collected<=0 then
      raise exception 'يجب تسجيل الأجرة المحصلة فعليًا قبل إنهاء الرحلة.';
    end if;
    select r.user_id into v_driver_user from public.registration_requests r
      where r.id=new.assigned_driver_provider_id and r.provider_type='transportProvider';
    if v_driver_user is null then raise exception 'حساب السائق غير صالح.'; end if;
    v_rate:=coalesce(new.commission_rate_snapshot,0);
    insert into public.transport_ride_accounting(
      ride_id,driver_provider_id,driver_user_id,passenger_name,fare_collected,
      commission_rate,commission_amount,completed_at
    ) values (
      new.id,new.assigned_driver_provider_id,v_driver_user,coalesce(new.passenger_name,''),
      new.fare_collected,v_rate,round(new.fare_collected*v_rate/100,2),
      coalesce(new.completed_at,now())
    ) on conflict(ride_id) do nothing;
  end if;
  return new;
end;
$fn$;

-- Prevent the old driver status RPC from bypassing actual-fare completion.
create or replace function private.update_transport_ride_status(p_ride_id uuid,p_next_status text)
returns void language plpgsql security definer set search_path=''
as $fn$
declare
  v_user_id uuid := (select auth.uid());
  v_provider_id text;
  v_current_status text;
begin
  if v_user_id is null then raise exception 'authentication_required'; end if;
  if p_next_status='completed' then
    raise exception 'استخدم إنهاء الرحلة مع تسجيل الأجرة الفعلية.';
  end if;
  select r.id into v_provider_id
  from public.registration_requests r
  where r.user_id=v_user_id and r.status='active'
    and r.provider_type='transportProvider'
    and coalesce(r.accepted_contract,false)=true
    and coalesce(r.transport_details->>'vehicle_type','') in ('سيارة ملاكي','تاكسي','ميكروباص')
    and (
      coalesce(r.transport_details->'services','[]'::jsonb) ? 'نقل ركاب ومشاوير خاصة'
      or coalesce(r.transport_details->'services','[]'::jsonb) ? 'توصيل أفراد'
    )
    and exists(select 1 from public.transport_rides assigned
      where assigned.id=p_ride_id and assigned.assigned_driver_provider_id=r.id)
  order by r.created_at desc limit 1;
  if v_provider_id is null then raise exception 'assigned_approved_driver_required'; end if;
  select status into v_current_status from public.transport_rides
    where id=p_ride_id and assigned_driver_provider_id=v_provider_id for update;
  if v_current_status is null then raise exception 'assigned_ride_not_found'; end if;
  if not (
    (v_current_status='driver_selected' and p_next_status='driver_arriving')
    or (v_current_status='driver_arriving' and p_next_status='driver_arrived')
    or (v_current_status='driver_arrived' and p_next_status='in_progress')
  ) then raise exception 'invalid_ride_status_transition'; end if;
  update public.transport_rides set status=p_next_status,updated_at=now()
    where id=p_ride_id;
  insert into public.transport_ride_events(ride_id,actor_user_id,actor_role,event_type)
    values(p_ride_id,v_user_id,'driver',p_next_status);
end;
$fn$;

-- Serialize payment review per driver and cap confirmations at the true remaining debt.
create or replace function public.admin_review_transport_payment(
  p_submission_id uuid,p_action text,p_confirmed_amount numeric default 0,p_note text default ''
) returns void language plpgsql security definer set search_path=''
as $fn$
declare
  v_row public.transport_payment_submissions%rowtype;
  v_due numeric(12,2);
begin
  if not private.transport_is_admin() then raise exception 'admin only'; end if;
  select * into v_row from public.transport_payment_submissions
    where id=p_submission_id for update;
  if not found or v_row.status<>'pending' then
    raise exception 'طلب الدفع غير متاح للمراجعة.';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_row.driver_provider_id,0));
  if p_action not in ('confirm','partial','reject') then
    raise exception 'إجراء غير صحيح.';
  end if;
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
    -- Never clear an independent/manual administrative suspension.
    update public.transport_driver_restrictions set is_restricted=false,
      reason='',reinstated_at=now(),reinstated_by=(select auth.uid()),updated_at=now()
      where driver_provider_id=v_row.driver_provider_id and is_restricted
        and reason like 'مستحقات غير مسددة%';
    insert into public.transport_driver_restriction_events(driver_provider_id,action,reason,actor_user_id)
      select v_row.driver_provider_id,'reinstated','تمت تسوية مستحقات الدين',(select auth.uid())
      where exists(select 1 from public.transport_driver_restrictions
        where driver_provider_id=v_row.driver_provider_id and is_restricted=false
          and reason='');
  end if;
end;
$fn$;

-- One pending payment request at a time; reserve it against the outstanding balance.
create or replace function public.submit_transport_payment(
  p_amount numeric,p_channel text,p_reference text default '',p_note text default ''
) returns uuid language plpgsql security definer set search_path=''
as $fn$
declare
  v_provider text;
  v_id uuid;
  v_due numeric(12,2);
  v_pending numeric(12,2);
begin
  v_provider:=private.transport_current_driver_provider();
  if v_provider is null then raise exception 'لا يوجد حساب سائق نقل معتمد.'; end if;
  if p_amount is null or p_amount<=0 then raise exception 'أدخل مبلغًا صحيحًا.'; end if;
  perform pg_advisory_xact_lock(hashtextextended(v_provider,0));
  select greatest(
    coalesce((select sum(a.commission_amount) from public.transport_ride_accounting a
      where a.driver_provider_id=v_provider),0)
    - coalesce((select sum(p.amount_confirmed) from public.transport_payment_submissions p
      where p.driver_provider_id=v_provider and p.status in ('confirmed','partially_confirmed')),0),0)
    into v_due;
  select coalesce(sum(p.amount_submitted),0) into v_pending
    from public.transport_payment_submissions p
    where p.driver_provider_id=v_provider and p.status='pending';
  if p_amount>v_due-v_pending then
    raise exception 'المبلغ يتجاوز المتاح للسداد (%).',greatest(v_due-v_pending,0);
  end if;
  insert into public.transport_payment_submissions(
    driver_provider_id,driver_user_id,amount_submitted,payment_channel,
    transaction_reference,driver_note
  ) values(v_provider,(select auth.uid()),p_amount,p_channel,
    coalesce(p_reference,''),coalesce(p_note,'')) returning id into v_id;
  return v_id;
end;
$fn$;

-- Correct period snapshots: period collections vs lifetime balance, including old debt.
create or replace function public.admin_close_transport_period(
  p_period_type text,p_period_start timestamptz,p_period_end timestamptz
) returns uuid language plpgsql security definer set search_path=''
as $fn$
declare v_close uuid;
begin
  if not private.transport_is_admin() then raise exception 'admin only'; end if;
  if p_period_type not in ('daily','weekly') or p_period_end<=p_period_start
     or p_period_end>now() then
    raise exception 'لا يمكن إقفال فترة لم تنتهِ بعد.';
  end if;
  insert into public.transport_period_closes(period_type,period_start,period_end,closed_by)
    values(p_period_type,p_period_start,p_period_end,(select auth.uid()))
    on conflict(period_type,period_start,period_end) do nothing returning id into v_close;
  if v_close is null then
    select id into v_close from public.transport_period_closes
      where period_type=p_period_type and period_start=p_period_start and period_end=p_period_end;
    return v_close;
  end if;
  insert into public.transport_period_close_lines(
    close_id,driver_provider_id,rides_count,fare_total,commission_total,paid_total,outstanding_total
  )
  with driver_set as (
    select distinct a.driver_provider_id from public.transport_ride_accounting a
    where a.completed_at<p_period_end
  ),
  period_totals as (
    select a.driver_provider_id,count(*)::integer rides_count,
      coalesce(sum(a.fare_collected),0) fare_total,
      coalesce(sum(a.commission_amount),0) commission_total
    from public.transport_ride_accounting a
    where a.completed_at>=p_period_start and a.completed_at<p_period_end
    group by a.driver_provider_id
  ),
  paid_period as (
    select p.driver_provider_id,coalesce(sum(p.amount_confirmed),0) paid_total
    from public.transport_payment_submissions p
    where p.status in ('confirmed','partially_confirmed')
      and p.reviewed_at>=p_period_start and p.reviewed_at<p_period_end
    group by p.driver_provider_id
  ),
  lifetime_due as (
    select d.driver_provider_id,
      greatest(coalesce(sum(a.commission_amount),0)
        - coalesce((select sum(p.amount_confirmed) from public.transport_payment_submissions p
          where p.driver_provider_id=d.driver_provider_id
            and p.status in ('confirmed','partially_confirmed')),0),0) outstanding_total
    from driver_set d left join public.transport_ride_accounting a
      on a.driver_provider_id=d.driver_provider_id
    group by d.driver_provider_id
  )
  select v_close,d.driver_provider_id,coalesce(pt.rides_count,0),
    coalesce(pt.fare_total,0),coalesce(pt.commission_total,0),
    coalesce(pp.paid_total,0),coalesce(ld.outstanding_total,0)
  from driver_set d left join period_totals pt using(driver_provider_id)
    left join paid_period pp using(driver_provider_id)
    left join lifetime_due ld using(driver_provider_id);
  if p_period_type='daily' then
    with newly_restricted as (
      insert into public.transport_driver_restrictions(
        driver_provider_id,is_restricted,reason,restricted_at,restricted_by,updated_at
      )
      select l.driver_provider_id,true,'مستحقات غير مسددة بعد إقفال اليوم',
        (select auth.uid()),(select auth.uid()),now()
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

-- Expose the restriction audit history only to the driver concerned and DUGHRY owner admin.
drop policy if exists transport_restriction_events_private_read on public.transport_driver_restriction_events;
create policy transport_restriction_events_private_read
on public.transport_driver_restriction_events for select to authenticated
using (
  exists(select 1 from public.registration_requests r
    where r.id=driver_provider_id and r.user_id=(select auth.uid()))
  or private.transport_is_admin()
);
grant select on public.transport_driver_restriction_events to authenticated;

revoke all on function public.submit_transport_payment(numeric,text,text,text) from public,anon;
grant execute on function public.submit_transport_payment(numeric,text,text,text) to authenticated;
revoke all on function public.admin_review_transport_payment(uuid,text,numeric,text) from public,anon;
grant execute on function public.admin_review_transport_payment(uuid,text,numeric,text) to authenticated;
revoke all on function public.admin_close_transport_period(text,timestamptz,timestamptz) from public,anon;
grant execute on function public.admin_close_transport_period(text,timestamptz,timestamptz) to authenticated;

commit;