-- DUGHRY passenger rides: isolated from commerce orders.
-- Draft for review on the transport feature branch only; not applied to Supabase production.

create table if not exists public.transport_rides (
  id uuid primary key default gen_random_uuid(),
  passenger_user_id uuid not null references auth.users(id) on delete restrict,
  passenger_name text not null default '',
  passenger_phone text not null default '',
  pickup_label text not null,
  pickup_latitude double precision not null,
  pickup_longitude double precision not null,
  destination_label text not null,
  destination_latitude double precision not null,
  destination_longitude double precision not null,
  governorate_ar text not null default '',
  proposed_fare numeric(10,2) not null check (proposed_fare > 0),
  agreed_fare numeric(10,2) check (agreed_fare is null or agreed_fare > 0),
  status text not null default 'searching'
    check (status in ('searching','driver_selected','driver_arriving','driver_arrived','in_progress','completed','cancelled','expired')),
  assigned_driver_provider_id text references public.registration_requests(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  selected_at timestamptz,
  completed_at timestamptz,
  cancelled_at timestamptz,
  cancellation_reason text,
  constraint transport_rides_pickup_latitude_range check (pickup_latitude between -90 and 90),
  constraint transport_rides_pickup_longitude_range check (pickup_longitude between -180 and 180),
  constraint transport_rides_destination_latitude_range check (destination_latitude between -90 and 90),
  constraint transport_rides_destination_longitude_range check (destination_longitude between -180 and 180)
);

create table if not exists public.transport_ride_offers (
  id uuid primary key default gen_random_uuid(),
  ride_id uuid not null references public.transport_rides(id) on delete cascade,
  driver_provider_id text not null references public.registration_requests(id) on delete restrict,
  driver_user_id uuid not null references auth.users(id) on delete restrict,
  offered_fare numeric(10,2) not null check (offered_fare > 0),
  message text not null default '',
  status text not null default 'pending'
    check (status in ('pending','countered','accepted','rejected','closed','withdrawn')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (ride_id, driver_provider_id),
  unique (id, ride_id)
);

create table if not exists public.transport_ride_events (
  id bigint generated always as identity primary key,
  ride_id uuid not null references public.transport_rides(id) on delete cascade,
  actor_user_id uuid references auth.users(id) on delete set null,
  actor_role text not null check (actor_role in ('passenger','driver','admin','system')),
  event_type text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.transport_driver_locations (
  driver_provider_id text primary key references public.registration_requests(id) on delete cascade,
  driver_user_id uuid not null references auth.users(id) on delete cascade,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  heading double precision check (heading is null or heading between 0 and 360),
  accuracy_meters double precision check (accuracy_meters is null or accuracy_meters >= 0),
  updated_at timestamptz not null default now()
);

create index if not exists transport_rides_passenger_created_idx
  on public.transport_rides (passenger_user_id, created_at desc);
create index if not exists transport_rides_searching_governorate_idx
  on public.transport_rides (governorate_ar, created_at desc)
  where status = 'searching';
create index if not exists transport_rides_assigned_driver_idx
  on public.transport_rides (assigned_driver_provider_id, created_at desc)
  where assigned_driver_provider_id is not null;
create index if not exists transport_ride_offers_ride_status_idx
  on public.transport_ride_offers (ride_id, status, created_at);
create index if not exists transport_ride_offers_driver_created_idx
  on public.transport_ride_offers (driver_provider_id, created_at desc);
create index if not exists transport_ride_events_ride_created_idx
  on public.transport_ride_events (ride_id, created_at);
create index if not exists transport_driver_locations_updated_idx
  on public.transport_driver_locations (updated_at desc);

-- A driver is eligible only when their own authenticated account owns an
-- approved transport-provider application and the registered vehicle is a
-- passenger vehicle. This helper is intentionally kept in the private schema.
create or replace function private.is_eligible_transport_driver(p_provider_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.registration_requests r
    where r.id = p_provider_id
      and r.user_id = (select auth.uid())
      and r.status = 'active'
      and r.provider_type = 'transportProvider'
      and coalesce(r.accepted_contract, false) = true
      and coalesce(r.transport_details ->> 'vehicle_type', '') in ('سيارة ملاكي','تاكسي','ميكروباص')
      and (
        coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'نقل ركاب ومشاوير خاصة'
        or coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'توصيل أفراد'
      )
  );
$function$;

revoke all on function private.is_eligible_transport_driver(text) from public, anon;
grant execute on function private.is_eligible_transport_driver(text) to authenticated;

create or replace function private.is_transport_ride_participant(p_ride_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.transport_rides ride
    where ride.id = p_ride_id
      and (
        ride.passenger_user_id = (select auth.uid())
        or exists (
          select 1 from public.transport_ride_offers offer
          where offer.ride_id = ride.id
            and offer.driver_user_id = (select auth.uid())
        )
        or exists (
          select 1 from public.registration_requests provider
          where provider.id = ride.assigned_driver_provider_id
            and provider.user_id = (select auth.uid())
        )
      )
  );
$function$;

revoke all on function private.is_transport_ride_participant(uuid) from public, anon;
grant execute on function private.is_transport_ride_participant(uuid) to authenticated;

alter table public.transport_rides enable row level security;
alter table public.transport_ride_offers enable row level security;
alter table public.transport_ride_events enable row level security;
alter table public.transport_driver_locations enable row level security;

drop policy if exists transport_rides_participant_read on public.transport_rides;
create policy transport_rides_participant_read
on public.transport_rides for select to authenticated
using (
  passenger_user_id = (select auth.uid())
  or (
    status = 'searching'
    and exists (
      select 1
      from public.registration_requests r
      where r.user_id = (select auth.uid())
        and r.status = 'active'
        and r.provider_type = 'transportProvider'
        and r.governorate_ar = public.transport_rides.governorate_ar
        and coalesce(r.accepted_contract, false) = true
        and coalesce(r.transport_details ->> 'vehicle_type', '') in ('سيارة ملاكي','تاكسي','ميكروباص')
        and (
          coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'نقل ركاب ومشاوير خاصة'
          or coalesce(r.transport_details -> 'services', '[]'::jsonb) ? 'توصيل أفراد'
        )
    )
  )
  or (assigned_driver_provider_id is not null
      and (select private.is_eligible_transport_driver(assigned_driver_provider_id)))
  or (select private.is_transport_ride_participant(public.transport_rides.id))
  or coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin'
);

drop policy if exists transport_ride_offers_participant_read on public.transport_ride_offers;
create policy transport_ride_offers_participant_read
on public.transport_ride_offers for select to authenticated
using (
  driver_user_id = (select auth.uid())
  or (select private.is_transport_ride_participant(ride_id))
  or coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin'
);

drop policy if exists transport_ride_events_participant_read on public.transport_ride_events;
create policy transport_ride_events_participant_read
on public.transport_ride_events for select to authenticated
using (
  (select private.is_transport_ride_participant(ride_id))
  or coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin'
);

drop policy if exists transport_driver_locations_participant_read on public.transport_driver_locations;
create policy transport_driver_locations_participant_read
on public.transport_driver_locations for select to authenticated
using (
  driver_user_id = (select auth.uid())
  or exists (
    select 1 from public.transport_rides r
    where r.assigned_driver_provider_id = driver_provider_id
      and r.passenger_user_id = (select auth.uid())
      and r.status in ('driver_selected','driver_arriving','driver_arrived','in_progress')
  )
  or coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') = 'admin'
);

-- No direct client writes. Mutations will be exposed only through narrowly
-- scoped SECURITY DEFINER RPCs in a follow-up reviewed migration.
revoke all on public.transport_rides from anon, authenticated;
revoke all on public.transport_ride_offers from anon, authenticated;
revoke all on public.transport_ride_events from anon, authenticated;
revoke all on public.transport_driver_locations from anon, authenticated;
grant select on public.transport_rides, public.transport_ride_offers,
  public.transport_ride_events, public.transport_driver_locations to authenticated;
