-- Owner-managed homepage advertisements. Additive only; no existing departments are modified.
create table if not exists public.homepage_ads (
  id uuid primary key default gen_random_uuid(),
  slot smallint not null check (slot between 1 and 3),
  provider_request_id text references public.registration_requests(id) on delete set null,
  title text not null check (length(btrim(title)) between 2 and 90),
  subtitle text not null default '' check (length(subtitle) <= 180),
  image_url text not null default '',
  target_phone text not null default '',
  target_provider_id text,
  is_active boolean not null default false,
  sort_order integer not null default 0,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists homepage_ads_active_slot_idx
  on public.homepage_ads(slot, sort_order) where is_active = true;
create unique index if not exists homepage_ads_one_active_per_slot_idx
  on public.homepage_ads(slot) where is_active = true;
alter table public.homepage_ads enable row level security;
revoke all on public.homepage_ads from anon, authenticated;
grant select on public.homepage_ads to anon, authenticated;
grant insert, update, delete on public.homepage_ads to authenticated;
drop policy if exists "Public can view active homepage ads" on public.homepage_ads;
create policy "Public can view active homepage ads" on public.homepage_ads
  for select to anon, authenticated using (is_active = true);
drop policy if exists "Dughry owner manages homepage ads" on public.homepage_ads;
create policy "Dughry owner manages homepage ads" on public.homepage_ads
  for all to authenticated
  using (coalesce(public.is_dughry_owner_admin(), false))
  with check (coalesce(public.is_dughry_owner_admin(), false));
