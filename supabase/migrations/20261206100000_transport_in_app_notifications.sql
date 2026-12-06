-- Durable in-app notifications for transport ride events.
-- Draft only: review and test on a database branch before production rollout.

alter table public.in_app_notifications
  drop constraint if exists in_app_notifications_event_type_check;

alter table public.in_app_notifications
  add constraint in_app_notifications_event_type_check
  check (event_type in (
    'provider_registration',
    'market_listing_pending',
    'order_pending',
    'merchant_new_order',
    'order_status_update',
    'customer_receipt_confirmation',
    'customer_payment_confirmation',
    'merchant_collection_confirmation',
    'transport_ride_created',
    'transport_driver_offer',
    'transport_driver_selected',
    'transport_ride_status'
  ));

-- Retain only the latest driver location while at least one ride is active.
-- Once the driver's final active ride closes, remove the stored coordinates.
-- Email/password provider accounts can read only their own transport events.
-- Existing Google-authenticated notification policies remain unchanged.
drop policy if exists "Users can read own transport notifications"
  on public.in_app_notifications;
create policy "Users can read own transport notifications"
  on public.in_app_notifications
  for select to authenticated
  using (
    audience = 'user'
    and recipient_user_id = (select auth.uid())
    and event_type like 'transport_%'
  );

drop policy if exists "Users can mark own transport notifications read"
  on public.in_app_notifications;
create policy "Users can mark own transport notifications read"
  on public.in_app_notifications
  for update to authenticated
  using (
    audience = 'user'
    and recipient_user_id = (select auth.uid())
    and event_type like 'transport_%'
  )
  with check (
    audience = 'user'
    and recipient_user_id = (select auth.uid())
    and event_type like 'transport_%'
  );

create or replace function private.clear_transport_location_after_ride_close()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status in ('completed', 'cancelled', 'expired')
     and new.assigned_driver_provider_id is not null
     and not exists (
       select 1
       from public.transport_rides active_ride
       where active_ride.assigned_driver_provider_id = new.assigned_driver_provider_id
         and active_ride.id <> new.id
         and active_ride.status in (
           'driver_selected', 'driver_arriving', 'driver_arrived', 'in_progress'
         )
     ) then
    delete from public.transport_driver_locations
    where driver_provider_id = new.assigned_driver_provider_id;
  end if;
  return new;
end;
$function$;

revoke all on function private.clear_transport_location_after_ride_close()
  from public, anon, authenticated;

drop trigger if exists transport_clear_location_after_ride_close
  on public.transport_rides;
create trigger transport_clear_location_after_ride_close
  after update of status on public.transport_rides
  for each row
  when (new.status in ('completed', 'cancelled', 'expired'))
  execute function private.clear_transport_location_after_ride_close();

create or replace function private.notify_transport_ride_created()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.in_app_notifications (
    event_type, title, body, entity_table, entity_id,
    audience, recipient_user_id, metadata
  ) values (
    'transport_ride_created',
    'طلب مشوار جديد',
    'تم إنشاء طلب مشوار جديد ويحتاج إلى المتابعة من لوحة الإدارة.',
    'transport_rides',
    new.id::text,
    'admin',
    null,
    jsonb_build_object(
      'ride_id', new.id,
      'governorate_ar', new.governorate_ar,
      'proposed_fare', new.proposed_fare
    )
  );
  return new;
end;
$function$;

revoke all on function private.notify_transport_ride_created()
  from public, anon, authenticated;

drop trigger if exists transport_ride_created_admin_notification
  on public.transport_rides;
create trigger transport_ride_created_admin_notification
  after insert on public.transport_rides
  for each row execute function private.notify_transport_ride_created();

create or replace function private.notify_transport_driver_offer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_passenger_user_id uuid;
begin
  select r.passenger_user_id
    into v_passenger_user_id
  from public.transport_rides r
  where r.id = new.ride_id;

  if v_passenger_user_id is null then
    return new;
  end if;

  insert into public.in_app_notifications (
    event_type, title, body, entity_table, entity_id,
    audience, recipient_user_id, metadata
  ) values (
    'transport_driver_offer',
    'وصلك عرض من سائق',
    'أحد السائقين أرسل سعراً للمشوار. افتح عروض السائقين للمراجعة.',
    'transport_rides',
    new.ride_id::text,
    'user',
    v_passenger_user_id,
    jsonb_build_object(
      'ride_id', new.ride_id,
      'offer_id', new.id,
      'offered_fare', new.offered_fare
    )
  );

  return new;
end;
$function$;

revoke all on function private.notify_transport_driver_offer()
  from public, anon, authenticated;

drop trigger if exists transport_driver_offer_user_notification
  on public.transport_ride_offers;
create trigger transport_driver_offer_user_notification
  after insert or update of offered_fare, message
  on public.transport_ride_offers
  for each row execute function private.notify_transport_driver_offer();

create or replace function private.notify_transport_ride_assignment_and_status()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_driver_user_id uuid;
  v_status_label text;
begin
  if new.assigned_driver_provider_id is distinct from old.assigned_driver_provider_id
     and new.assigned_driver_provider_id is not null then
    select r.user_id
      into v_driver_user_id
    from public.registration_requests r
    where r.id = new.assigned_driver_provider_id
      and r.status = 'active'
      and r.provider_type = 'transportProvider';

    if v_driver_user_id is not null then
      insert into public.in_app_notifications (
        event_type, title, body, entity_table, entity_id,
        audience, recipient_user_id, metadata
      ) values (
        'transport_driver_selected',
        'تم اختيارك للمشوار',
        'اختار العميل عرضك. افتح طلبات المشاوير لبدء التحرك.',
        'transport_rides',
        new.id::text,
        'user',
        v_driver_user_id,
        jsonb_build_object('ride_id', new.id, 'agreed_fare', new.agreed_fare)
      );
    end if;
  end if;

  if new.status is distinct from old.status then
    v_status_label := case new.status
      when 'driver_selected' then 'تم اختيار السائق للمشوار.'
      when 'driver_arriving' then 'السائق في الطريق إلى مكان الركوب.'
      when 'driver_arrived' then 'السائق وصل إلى مكان الركوب.'
      when 'in_progress' then 'بدأ المشوار.'
      when 'completed' then 'انتهى المشوار.'
      when 'cancelled' then 'تم إلغاء المشوار.'
      when 'expired' then 'انتهت صلاحية طلب المشوار.'
      else 'تم تحديث حالة المشوار.'
    end;

    if new.passenger_user_id is not null then
      insert into public.in_app_notifications (
        event_type, title, body, entity_table, entity_id,
        audience, recipient_user_id, metadata
      ) values (
        'transport_ride_status',
        'تحديث حالة المشوار',
        v_status_label,
        'transport_rides',
        new.id::text,
        'user',
        new.passenger_user_id,
        jsonb_build_object('ride_id', new.id, 'status', new.status)
      );
    end if;

    if new.status = 'cancelled' and new.assigned_driver_provider_id is not null then
      select r.user_id
        into v_driver_user_id
      from public.registration_requests r
      where r.id = new.assigned_driver_provider_id;

      if v_driver_user_id is not null then
        insert into public.in_app_notifications (
          event_type, title, body, entity_table, entity_id,
          audience, recipient_user_id, metadata
        ) values (
          'transport_ride_status',
          'تم إلغاء المشوار',
          'ألغى العميل المشوار المسند إليك.',
          'transport_rides',
          new.id::text,
          'user',
          v_driver_user_id,
          jsonb_build_object('ride_id', new.id, 'status', new.status)
        );
      end if;
    end if;
  end if;

  return new;
end;
$function$;

revoke all on function private.notify_transport_ride_assignment_and_status()
  from public, anon, authenticated;

drop trigger if exists transport_ride_assignment_status_notifications
  on public.transport_rides;
create trigger transport_ride_assignment_status_notifications
  after update of assigned_driver_provider_id, status
  on public.transport_rides
  for each row execute function private.notify_transport_ride_assignment_and_status();
