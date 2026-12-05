-- DUGHRY transport mutations. All state changes are server-side and atomic.
-- Draft only: do not apply to production until reviewed and tested on a database branch.

create or replace function private.create_transport_ride(
  p_pickup_label text,
  p_pickup_latitude double precision,
  p_pickup_longitude double precision,
  p_destination_label text,
  p_destination_latitude double precision,
  p_destination_longitude double precision,
  p_governorate_ar text,
  p_proposed_fare numeric
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := (select auth.uid());
  v_ride_id uuid;
begin
  if v_user_id is null then
    raise exception 'authentication_required';
  end if;
  if nullif(btrim(p_pickup_label), '') is null
     or nullif(btrim(p_destination_label), '') is null
     or nullif(btrim(p_governorate_ar), '') is null then
    raise exception 'pickup_destination_and_governorate_required';
  end if;
  if p_pickup_latitude not between -90 and 90
     or p_destination_latitude not between -90 and 90
     or p_pickup_longitude not between -180 and 180
     or p_destination_longitude not between -180 and 180 then
    raise exception 'invalid_coordinates';
  end if;
  if p_proposed_fare is null or p_proposed_fare <= 0 then
    raise exception 'invalid_proposed_fare';
  end if;

  insert into public.transport_rides (
    passenger_user_id, pickup_label, pickup_latitude, pickup_longitude,
    destination_label, destination_latitude, destination_longitude,
    governorate_ar, proposed_fare
  ) values (
    v_user_id, btrim(p_pickup_label), p_pickup_latitude, p_pickup_longitude,
    btrim(p_destination_label), p_destination_latitude, p_destination_longitude,
    btrim(p_governorate_ar), p_proposed_fare
  )
  returning id into v_ride_id;

  insert into public.transport_ride_events (ride_id, actor_user_id, actor_role, event_type)
  values (v_ride_id, v_user_id, 'passenger', 'ride_created');

  return v_ride_id;
end;
$function$;

create or replace function private.submit_transport_ride_offer(
  p_ride_id uuid,
  p_offered_fare numeric,
  p_message text default ''
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := (select auth.uid());
  v_provider_id text;
  v_offer_id uuid;
begin
  if v_user_id is null then raise exception 'authentication_required'; end if;
  if p_offered_fare is null or p_offered_fare <= 0 then raise exception 'invalid_offer_fare'; end if;

  select r.id into v_provider_id
  from public.registration_requests r
  where r.user_id = v_user_id
    and r.status = 'active'
    and r.provider_type = 'transportProvider'
    and coalesce(r.accepted_contract, false) = true
    and coalesce(r.transport_details ->> 'vehicle_type', '') in ('سيارة ملاكي','تاكسي','ميكروباص')
    and (
      coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'نقل ركاب ومشاوير خاصة'
      or coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'توصيل أفراد'
    )
    and exists (
      select 1 from public.transport_rides ride
      where ride.id = p_ride_id and ride.governorate_ar = r.governorate_ar
        and ride.status = 'searching'
    )
  order by r.created_at desc
  limit 1;

  if v_provider_id is null then raise exception 'approved_passenger_vehicle_driver_required'; end if;
  if exists (
    select 1 from public.transport_rides r
    where r.id = p_ride_id and r.passenger_user_id = v_user_id
  ) then raise exception 'driver_cannot_offer_on_own_ride'; end if;

  perform 1 from public.transport_rides r
  where r.id = p_ride_id and r.status = 'searching'
  for update;
  if not found then raise exception 'ride_not_accepting_offers'; end if;

  insert into public.transport_ride_offers (
    ride_id, driver_provider_id, driver_user_id, offered_fare, message, status
  ) values (
    p_ride_id, v_provider_id, v_user_id, p_offered_fare, coalesce(p_message, ''), 'pending'
  )
  on conflict (ride_id, driver_provider_id) do update
    set offered_fare = excluded.offered_fare,
        message = excluded.message,
        status = 'countered',
        updated_at = now()
    where public.transport_ride_offers.status in ('pending','countered')
  returning id into v_offer_id;

  if v_offer_id is null then raise exception 'offer_is_already_closed'; end if;

  insert into public.transport_ride_events (ride_id, actor_user_id, actor_role, event_type, details)
  values (p_ride_id, v_user_id, 'driver', 'driver_offer_submitted',
          jsonb_build_object('offer_id', v_offer_id, 'offered_fare', p_offered_fare));

  return v_offer_id;
end;
$function$;

create or replace function private.select_transport_ride_offer(p_offer_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := (select auth.uid());
  v_ride_id uuid;
  v_driver_provider_id text;
  v_fare numeric(10,2);
begin
  if v_user_id is null then raise exception 'authentication_required'; end if;

  select o.ride_id, o.driver_provider_id, o.offered_fare
    into v_ride_id, v_driver_provider_id, v_fare
  from public.transport_ride_offers o
  join public.transport_rides r on r.id = o.ride_id
  where o.id = p_offer_id
    and r.passenger_user_id = v_user_id
    and r.status = 'searching'
    and o.status in ('pending','countered')
  for update of r, o;

  if v_ride_id is null then raise exception 'offer_not_available_for_this_passenger'; end if;

  update public.transport_rides
  set assigned_driver_provider_id = v_driver_provider_id,
      agreed_fare = v_fare,
      status = 'driver_selected',
      selected_at = now(),
      updated_at = now()
  where id = v_ride_id and passenger_user_id = v_user_id
    and status = 'searching' and assigned_driver_provider_id is null;

  if not found then raise exception 'ride_already_assigned_or_closed'; end if;

  update public.transport_ride_offers
  set status = case when id = p_offer_id then 'accepted' else 'closed' end,
      updated_at = now()
  where ride_id = v_ride_id and status in ('pending','countered');

  insert into public.transport_ride_events (ride_id, actor_user_id, actor_role, event_type, details)
  values (v_ride_id, v_user_id, 'passenger', 'driver_offer_selected',
          jsonb_build_object('offer_id', p_offer_id, 'driver_provider_id', v_driver_provider_id, 'agreed_fare', v_fare));

  return v_ride_id;
end;
$function$;

create or replace function private.cancel_transport_ride(p_ride_id uuid, p_reason text default '')
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := (select auth.uid());
begin
  if v_user_id is null then raise exception 'authentication_required'; end if;
  update public.transport_rides
  set status = 'cancelled', cancelled_at = now(), cancellation_reason = left(coalesce(p_reason,''), 300), updated_at = now()
  where id = p_ride_id and passenger_user_id = v_user_id
    and status in ('searching','driver_selected','driver_arriving','driver_arrived');
  if not found then raise exception 'ride_cannot_be_cancelled'; end if;

  update public.transport_ride_offers
  set status = 'closed', updated_at = now()
  where ride_id = p_ride_id and status in ('pending','countered','accepted');

  insert into public.transport_ride_events (ride_id, actor_user_id, actor_role, event_type, details)
  values (p_ride_id, v_user_id, 'passenger', 'ride_cancelled',
          jsonb_build_object('reason', left(coalesce(p_reason,''), 300)));
end;
$function$;

create or replace function private.update_transport_ride_status(p_ride_id uuid, p_next_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := (select auth.uid());
  v_provider_id text;
  v_current_status text;
begin
  if v_user_id is null then raise exception 'authentication_required'; end if;

  select r.id into v_provider_id
  from public.registration_requests r
  where r.user_id = v_user_id and r.status = 'active'
    and r.provider_type = 'transportProvider'
    and coalesce(r.accepted_contract, false) = true
    and coalesce(r.transport_details ->> 'vehicle_type', '') in ('سيارة ملاكي','تاكسي','ميكروباص')
    and (
      coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'نقل ركاب ومشاوير خاصة'
      or coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'توصيل أفراد'
    )
    and exists (
      select 1 from public.transport_rides assigned
      where assigned.id = p_ride_id and assigned.assigned_driver_provider_id = r.id
    )
  order by r.created_at desc limit 1;

  if v_provider_id is null then raise exception 'assigned_approved_driver_required'; end if;

  select status into v_current_status
  from public.transport_rides
  where id = p_ride_id and assigned_driver_provider_id = v_provider_id
  for update;

  if v_current_status is null then raise exception 'assigned_ride_not_found'; end if;

  if not (
    (v_current_status = 'driver_selected' and p_next_status = 'driver_arriving')
    or (v_current_status = 'driver_arriving' and p_next_status = 'driver_arrived')
    or (v_current_status = 'driver_arrived' and p_next_status = 'in_progress')
    or (v_current_status = 'in_progress' and p_next_status = 'completed')
  ) then raise exception 'invalid_ride_status_transition'; end if;

  update public.transport_rides
  set status = p_next_status,
      updated_at = now(),
      completed_at = case when p_next_status = 'completed' then now() else completed_at end
  where id = p_ride_id;

  insert into public.transport_ride_events (ride_id, actor_user_id, actor_role, event_type)
  values (p_ride_id, v_user_id, 'driver', p_next_status);
end;
$function$;

create or replace function private.update_transport_driver_location(
  p_latitude double precision,
  p_longitude double precision,
  p_heading double precision default null,
  p_accuracy_meters double precision default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := (select auth.uid());
  v_provider_id text;
begin
  if v_user_id is null then raise exception 'authentication_required'; end if;
  if p_latitude not between -90 and 90 or p_longitude not between -180 and 180 then
    raise exception 'invalid_coordinates';
  end if;
  if p_heading is not null and p_heading not between 0 and 360 then raise exception 'invalid_heading'; end if;
  if p_accuracy_meters is not null and p_accuracy_meters < 0 then raise exception 'invalid_accuracy'; end if;

  select r.id into v_provider_id
  from public.registration_requests r
  join public.transport_rides ride on ride.assigned_driver_provider_id = r.id
  where r.user_id = v_user_id and r.status = 'active'
    and r.provider_type = 'transportProvider'
    and coalesce(r.accepted_contract, false) = true
    and coalesce(r.transport_details ->> 'vehicle_type', '') in ('سيارة ملاكي','تاكسي','ميكروباص')
    and (
      coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'نقل ركاب ومشاوير خاصة'
      or coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'توصيل أفراد'
    )
    and ride.status in ('driver_selected','driver_arriving','driver_arrived','in_progress')
  order by ride.updated_at desc
  limit 1;

  if v_provider_id is null then raise exception 'active_assigned_ride_required'; end if;

  insert into public.transport_driver_locations (
    driver_provider_id, driver_user_id, latitude, longitude, heading, accuracy_meters, updated_at
  ) values (
    v_provider_id, v_user_id, p_latitude, p_longitude, p_heading, p_accuracy_meters, now()
  )
  on conflict (driver_provider_id) do update
  set driver_user_id = excluded.driver_user_id,
      latitude = excluded.latitude,
      longitude = excluded.longitude,
      heading = excluded.heading,
      accuracy_meters = excluded.accuracy_meters,
      updated_at = now();
end;
$function$;

-- Expose only thin authenticated wrappers; implementation stays in private schema.
grant usage on schema private to authenticated;

create or replace function public.create_transport_ride(
  p_pickup_label text, p_pickup_latitude double precision, p_pickup_longitude double precision,
  p_destination_label text, p_destination_latitude double precision, p_destination_longitude double precision,
  p_governorate_ar text, p_proposed_fare numeric
) returns uuid language sql security invoker set search_path = ''
as $function$ select private.create_transport_ride(
  p_pickup_label,p_pickup_latitude,p_pickup_longitude,p_destination_label,p_destination_latitude,
  p_destination_longitude,p_governorate_ar,p_proposed_fare
); $function$;

create or replace function public.submit_transport_ride_offer(
  p_ride_id uuid, p_offered_fare numeric, p_message text default ''
) returns uuid language sql security invoker set search_path = ''
as $function$ select private.submit_transport_ride_offer(p_ride_id,p_offered_fare,p_message); $function$;

create or replace function public.select_transport_ride_offer(p_offer_id uuid)
returns uuid language sql security invoker set search_path = ''
as $function$ select private.select_transport_ride_offer(p_offer_id); $function$;

create or replace function public.cancel_transport_ride(p_ride_id uuid, p_reason text default '')
returns void language sql security invoker set search_path = ''
as $function$ select private.cancel_transport_ride(p_ride_id,p_reason); $function$;

create or replace function public.update_transport_ride_status(p_ride_id uuid, p_next_status text)
returns void language sql security invoker set search_path = ''
as $function$ select private.update_transport_ride_status(p_ride_id,p_next_status); $function$;

create or replace function public.update_transport_driver_location(
  p_latitude double precision,p_longitude double precision,p_heading double precision default null,
  p_accuracy_meters double precision default null
) returns void language sql security invoker set search_path = ''
as $function$ select private.update_transport_driver_location(p_latitude,p_longitude,p_heading,p_accuracy_meters); $function$;

revoke all on function private.create_transport_ride(text,double precision,double precision,text,double precision,double precision,text,numeric) from public, anon, authenticated;
revoke all on function private.submit_transport_ride_offer(uuid,numeric,text) from public, anon, authenticated;
revoke all on function private.select_transport_ride_offer(uuid) from public, anon, authenticated;
revoke all on function private.cancel_transport_ride(uuid,text) from public, anon, authenticated;
revoke all on function private.update_transport_ride_status(uuid,text) from public, anon, authenticated;
revoke all on function private.update_transport_driver_location(double precision,double precision,double precision,double precision) from public, anon, authenticated;

-- The schema is not exposed through PostgREST; authenticated callers reach
-- these private implementations only through the public SECURITY INVOKER wrappers.
grant execute on function private.create_transport_ride(text,double precision,double precision,text,double precision,double precision,text,numeric) to authenticated;
grant execute on function private.submit_transport_ride_offer(uuid,numeric,text) to authenticated;
grant execute on function private.select_transport_ride_offer(uuid) to authenticated;
grant execute on function private.cancel_transport_ride(uuid,text) to authenticated;
grant execute on function private.update_transport_ride_status(uuid,text) to authenticated;
grant execute on function private.update_transport_driver_location(double precision,double precision,double precision,double precision) to authenticated;

revoke all on function public.create_transport_ride(text,double precision,double precision,text,double precision,double precision,text,numeric) from public, anon;
revoke all on function public.submit_transport_ride_offer(uuid,numeric,text) from public, anon;
revoke all on function public.select_transport_ride_offer(uuid) from public, anon;
revoke all on function public.cancel_transport_ride(uuid,text) from public, anon;
revoke all on function public.update_transport_ride_status(uuid,text) from public, anon;
revoke all on function public.update_transport_driver_location(double precision,double precision,double precision,double precision) from public, anon;

grant execute on function public.create_transport_ride(text,double precision,double precision,text,double precision,double precision,text,numeric) to authenticated;
grant execute on function public.submit_transport_ride_offer(uuid,numeric,text) to authenticated;
grant execute on function public.select_transport_ride_offer(uuid) to authenticated;
grant execute on function public.cancel_transport_ride(uuid,text) to authenticated;
grant execute on function public.update_transport_ride_status(uuid,text) to authenticated;
grant execute on function public.update_transport_driver_location(double precision,double precision,double precision,double precision) to authenticated;
