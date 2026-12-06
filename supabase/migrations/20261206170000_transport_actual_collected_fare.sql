-- Capture the fare actually collected by the driver at ride completion.
begin;
alter table public.transport_rides
  add column if not exists fare_collected numeric(10,2)
  check (fare_collected is null or fare_collected > 0);

create or replace function private.transport_record_completed_ride()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_driver_user uuid; v_fare numeric(10,2); v_rate numeric(6,3);
begin
  if new.status='completed' and old.status is distinct from 'completed'
     and new.assigned_driver_provider_id is not null then
    select r.user_id into v_driver_user from public.registration_requests r
    where r.id=new.assigned_driver_provider_id and r.provider_type='transportProvider';
    v_fare := coalesce(new.fare_collected,new.agreed_fare,new.proposed_fare);
    v_rate := coalesce(new.commission_rate_snapshot,0);
    insert into public.transport_ride_accounting(
      ride_id,driver_provider_id,driver_user_id,passenger_name,
      fare_collected,commission_rate,commission_amount,completed_at
    ) values (
      new.id,new.assigned_driver_provider_id,v_driver_user,
      coalesce(new.passenger_name,''),v_fare,v_rate,
      round(v_fare*v_rate/100,2),coalesce(new.completed_at,now())
    ) on conflict(ride_id) do nothing;
  end if;
  return new;
end;
$fn$;

create or replace function public.complete_transport_ride(
  p_ride_id uuid,p_fare_collected numeric
) returns void language plpgsql security definer set search_path=''
as $fn$
declare v_ride public.transport_rides%rowtype;
begin
  if p_fare_collected<=0 then raise exception 'أدخل قيمة الأجرة التي استلمتها فعليًا.'; end if;
  select * into v_ride from public.transport_rides where id=p_ride_id for update;
  if not found then raise exception 'المشوار غير موجود.'; end if;
  if v_ride.status<>'in_progress' then raise exception 'لا يمكن إنهاء هذا المشوار في حالته الحالية.'; end if;
  if not exists(select 1 from public.registration_requests r
    where r.id=v_ride.assigned_driver_provider_id
      and r.user_id=(select auth.uid())
      and r.provider_type='transportProvider'
      and r.status='active') then
    raise exception 'هذا المشوار غير مسند إلى حساب السائق الحالي.';
  end if;
  update public.transport_rides set
    status='completed',fare_collected=p_fare_collected,
    completed_at=now(),updated_at=now()
  where id=p_ride_id;
  insert into public.transport_ride_events(ride_id,actor_user_id,actor_role,event_type,details)
  values(p_ride_id,(select auth.uid()),'driver','completed',
    jsonb_build_object('fare_collected',p_fare_collected));
end;
$fn$;

revoke all on function public.complete_transport_ride(uuid,numeric) from public,anon;
grant execute on function public.complete_transport_ride(uuid,numeric) to authenticated;
commit;
