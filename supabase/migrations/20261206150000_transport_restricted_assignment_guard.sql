-- Prevent a restricted transport driver from being newly assigned to a ride.
begin;
create or replace function private.transport_guard_restricted_assignment()
returns trigger language plpgsql security definer set search_path=''
as $fn$
begin
  if new.assigned_driver_provider_id is distinct from old.assigned_driver_provider_id
     and new.assigned_driver_provider_id is not null
     and private.transport_driver_is_restricted(new.assigned_driver_provider_id) then
    raise exception 'السائق موقوف عن استقبال مشاوير جديدة لحين تسوية المستحقات.';
  end if;
  return new;
end;
$fn$;
drop trigger if exists transport_guard_restricted_assignment on public.transport_rides;
create trigger transport_guard_restricted_assignment
before update of assigned_driver_provider_id on public.transport_rides
for each row execute function private.transport_guard_restricted_assignment();
commit;
