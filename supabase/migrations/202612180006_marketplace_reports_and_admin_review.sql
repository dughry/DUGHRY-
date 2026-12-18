create table if not exists public.marketplace_reports (
 id uuid primary key default gen_random_uuid(),
 listing_id text not null references public.market_listings(id) on delete restrict,
 request_id uuid references public.marketplace_purchase_requests(id) on delete set null,
 reporter_user_id uuid not null references auth.users(id) on delete restrict,
 reason text not null check (char_length(trim(reason)) between 3 and 120),
 details text not null default '',
 status text not null default 'pending' check (status in ('pending','reviewed','resolved','rejected')),
 created_at timestamptz not null default now(),
 reviewed_at timestamptz,
 reviewed_by uuid
);
create index if not exists marketplace_reports_status_idx on public.marketplace_reports(status,created_at desc);
alter table public.marketplace_reports enable row level security;
drop policy if exists "Users submit own marketplace reports" on public.marketplace_reports;
create policy "Users submit own marketplace reports" on public.marketplace_reports for insert to authenticated
with check (reporter_user_id=auth.uid());
drop policy if exists "Users read own marketplace reports" on public.marketplace_reports;
create policy "Users read own marketplace reports" on public.marketplace_reports for select to authenticated
using (reporter_user_id=auth.uid());
drop policy if exists "Marketplace admins manage reports" on public.marketplace_reports;
create policy "Marketplace admins manage reports" on public.marketplace_reports for all to authenticated
using ((auth.jwt() -> 'app_metadata' ->> 'role')='admin' and is_dughry_owner_admin())
with check ((auth.jwt() -> 'app_metadata' ->> 'role')='admin' and is_dughry_owner_admin());
grant select,insert on public.marketplace_reports to authenticated;
grant update on public.marketplace_reports to authenticated;