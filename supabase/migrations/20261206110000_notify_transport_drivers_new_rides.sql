-- Notify approved, contract-accepting passenger drivers in the ride's
-- governorate. This migration is staged on the feature branch only.
-- It is NOT applied to the production Supabase project by this commit.

create or replace function private.notify_transport_ride_to_eligible_drivers()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.in_app_notifications (
    event_type,
    title,
    body,
    entity_table,
    entity_id,
    audience,
    recipient_user_id,
    metadata
  )
  select
    'transport_ride_created',
    'طلب مشوار جديد في محافظتك',
    'يوجد طلب مشوار جديد في ' || new.governorate_ar || '. افتح قسم المواصلات لمراجعته.',
    'transport_rides',
    new.id::text,
    'user',
    eligible.user_id,
    jsonb_build_object(
      'ride_id', new.id,
      'governorate_ar', new.governorate_ar,
      'pickup_label', new.pickup_label,
      'destination_label', new.destination_label,
      'proposed_fare', new.proposed_fare
    )
  from (
    select distinct r.user_id
    from public.registration_requests r
    where r.status = 'active'
      and r.user_id is not null
      and r.provider_type = 'transportProvider'
      and r.governorate_ar = new.governorate_ar
      and coalesce(r.accepted_contract, false) = true
      and coalesce(r.transport_details ->> 'vehicle_type', '') in (
        'سيارة ملاكي', 'تاكسي', 'ميكروباص'
      )
      and (
        coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'نقل ركاب ومشاوير خاصة'
        or coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'توصيل أفراد'
      )
  ) eligible;

  return new;
end;
$function$;

revoke all on function private.notify_transport_ride_to_eligible_drivers()
  from public, anon, authenticated;

drop trigger if exists transport_ride_created_driver_notifications
  on public.transport_rides;

create trigger transport_ride_created_driver_notifications
  after insert on public.transport_rides
  for each row
  execute function private.notify_transport_ride_to_eligible_drivers();
