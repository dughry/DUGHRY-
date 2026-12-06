-- DUGHRY transport commission and settlement (additive, isolated draft).
-- This migration is intentionally NOT applied to the live Supabase project.
begin;

create table if not exists public.transport_commission_rate_history (
  id uuid primary key default gen_random_uuid(),
  driver_provider_id text not null references public.registration_requests(id) on delete restrict,
  rate_percent numeric(6,3) not null check (rate_percent between 0 and 100),
  effective_at timestamptz not null default now(),
  agreed_at timestamptz,
  agreement_note text not null default '',
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);
create index if not exists transport_rate_history_effective_idx
  on public.transport_commission_rate_history(driver_provider_id,effective_at desc);

alter table public.transport_rides
  add column if not exists commission_rate_snapshot numeric(6,3),
  add column if not exists commission_rate_snapshot_at timestamptz;

create table if not exists public.transport_ride_accounting (
  ride_id uuid primary key references public.transport_rides(id) on delete restrict,
  driver_provider_id text not null references public.registration_requests(id) on delete restrict,
  driver_user_id uuid not null references auth.users(id) on delete restrict,
  passenger_name text not null default '',
  fare_collected numeric(10,2) not null check (fare_collected >= 0),
  commission_rate numeric(6,3) not null check (commission_rate between 0 and 100),
  commission_amount numeric(10,2) not null check (commission_amount >= 0),
  completed_at timestamptz not null,
  created_at timestamptz not null default now()
);
create index if not exists transport_accounting_driver_completed_idx
  on public.transport_ride_accounting(driver_provider_id,completed_at desc);

create table if not exists public.transport_driver_restrictions (
  driver_provider_id text primary key references public.registration_requests(id) on delete restrict,
  is_restricted boolean not null default false,
  reason text not null default '',
  restricted_at timestamptz,
  restricted_by uuid references auth.users(id) on delete set null,
  reinstated_at timestamptz,
  reinstated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);
create table if not exists public.transport_driver_restriction_events (
  id bigint generated always as identity primary key,
  driver_provider_id text not null references public.registration_requests(id) on delete restrict,
  action text not null check(action in ('restricted','reinstated')),
  reason text not null default '',
  actor_user_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.transport_payment_submissions (
  id uuid primary key default gen_random_uuid(),
  driver_provider_id text not null references public.registration_requests(id) on delete restrict,
  driver_user_id uuid not null references auth.users(id) on delete restrict,
  amount_submitted numeric(10,2) not null check(amount_submitted > 0),
  payment_channel text not null check(payment_channel in ('instapay','etisalat_cash','vodafone_cash','other')),
  transaction_reference text not null default '',
  proof_path text,
  driver_note text not null default '',
  status text not null default 'pending' check(status in ('pending','confirmed','partially_confirmed','rejected')),
  amount_confirmed numeric(10,2) not null default 0 check(amount_confirmed >= 0),
  admin_note text not null default '',
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id) on delete set null
);
create index if not exists transport_payment_driver_time_idx
  on public.transport_payment_submissions(driver_provider_id,submitted_at desc);

create table if not exists public.transport_period_closes (
  id uuid primary key default gen_random_uuid(),
  period_type text not null check(period_type in ('daily','weekly')),
  period_start timestamptz not null,
  period_end timestamptz not null,
  closed_by uuid not null references auth.users(id) on delete restrict,
  closed_at timestamptz not null default now(),
  unique(period_type,period_start,period_end),
  check(period_end > period_start)
);
create table if not exists public.transport_period_close_lines (
  id bigint generated always as identity primary key,
  close_id uuid not null references public.transport_period_closes(id) on delete restrict,
  driver_provider_id text not null references public.registration_requests(id) on delete restrict,
  rides_count integer not null,
  fare_total numeric(12,2) not null,
  commission_total numeric(12,2) not null,
  paid_total numeric(12,2) not null,
  outstanding_total numeric(12,2) not null,
  unique(close_id,driver_provider_id)
);

create or replace function private.transport_is_admin()
returns boolean language sql stable security definer set search_path=''
as $fn$
  select coalesce((select auth.jwt()->'app_metadata'->>'role'),'')='admin';
$fn$;

create or replace function private.transport_current_driver_provider()
returns text language sql stable security definer set search_path=''
as $fn$
  select r.id from public.registration_requests r
  where r.user_id=(select auth.uid()) and r.provider_type='transportProvider'
    and r.status='active'
  order by r.created_at desc limit 1;
$fn$;

create or replace function private.transport_driver_is_restricted(p_provider_id text)
returns boolean language sql stable security definer set search_path=''
as $fn$
  select coalesce((select x.is_restricted from public.transport_driver_restrictions x
    where x.driver_provider_id=p_provider_id),false);
$fn$;

create or replace function private.transport_snapshot_rate_on_assignment()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_rate numeric(6,3);
begin
  if new.assigned_driver_provider_id is distinct from old.assigned_driver_provider_id
     and new.assigned_driver_provider_id is not null then
    select h.rate_percent into v_rate
    from public.transport_commission_rate_history h
    where h.driver_provider_id=new.assigned_driver_provider_id
      and h.effective_at <= coalesce(new.selected_at,now())
      and h.agreed_at is not null
    order by h.effective_at desc,h.created_at desc limit 1;
    new.commission_rate_snapshot := coalesce(v_rate,0);
    new.commission_rate_snapshot_at := coalesce(new.selected_at,now());
  end if;
  return new;
end;
$fn$;
drop trigger if exists transport_snapshot_rate_on_assignment on public.transport_rides;
create trigger transport_snapshot_rate_on_assignment
before update of assigned_driver_provider_id on public.transport_rides
for each row execute function private.transport_snapshot_rate_on_assignment();

create or replace function private.transport_guard_restricted_driver()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_provider text;
begin
  if tg_table_name='transport_ride_offers' then
    v_provider := new.driver_provider_id;
  elsif new.assigned_driver_provider_id is not null
        and new.status in ('driver_arriving','driver_arrived','in_progress') then
    select r.id into v_provider from public.registration_requests r
    where r.id=new.assigned_driver_provider_id and r.user_id=(select auth.uid());
  end if;
  if v_provider is not null and private.transport_driver_is_restricted(v_provider) then
    raise exception 'تم إيقاف صلاحيات السواقة مؤقتًا لحين تسوية المستحقات. يمكنك فتح كشف الحساب وإرسال إثبات الدفع.';
  end if;
  return new;
end;
$fn$;
drop trigger if exists transport_guard_restricted_offer on public.transport_ride_offers;
create trigger transport_guard_restricted_offer before insert on public.transport_ride_offers
for each row execute function private.transport_guard_restricted_driver();
drop trigger if exists transport_guard_restricted_ride on public.transport_rides;
create trigger transport_guard_restricted_ride before update of status on public.transport_rides
for each row execute function private.transport_guard_restricted_driver();

create or replace function private.transport_record_completed_ride()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_driver_user uuid; v_fare numeric(10,2); v_rate numeric(6,3);
begin
  if new.status='completed' and old.status is distinct from 'completed'
     and new.assigned_driver_provider_id is not null then
    select r.user_id into v_driver_user from public.registration_requests r
    where r.id=new.assigned_driver_provider_id and r.provider_type='transportProvider';
    v_fare := coalesce(new.agreed_fare,new.proposed_fare);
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
drop trigger if exists transport_record_completed_ride on public.transport_rides;
create trigger transport_record_completed_ride
after update of status on public.transport_rides
for each row execute function private.transport_record_completed_ride();

create or replace function public.submit_transport_payment(
  p_amount numeric,p_channel text,p_reference text default '',p_note text default ''
) returns uuid language plpgsql security definer set search_path=''
as $fn$
declare v_provider text; v_id uuid;
begin
  v_provider:=private.transport_current_driver_provider();
  if v_provider is null then raise exception 'لا يوجد حساب سائق نقل معتمد.'; end if;
  insert into public.transport_payment_submissions(
    driver_provider_id,driver_user_id,amount_submitted,payment_channel,
    transaction_reference,driver_note
  ) values(v_provider,(select auth.uid()),p_amount,p_channel,
    coalesce(p_reference,''),coalesce(p_note,'')) returning id into v_id;
  return v_id;
end;
$fn$;

create or replace function public.admin_review_transport_payment(
  p_submission_id uuid,p_action text,p_confirmed_amount numeric default 0,p_note text default ''
) returns void language plpgsql security definer set search_path=''
as $fn$
declare v_row public.transport_payment_submissions%rowtype;
begin
  if not private.transport_is_admin() then raise exception 'admin only'; end if;
  select * into v_row from public.transport_payment_submissions
  where id=p_submission_id for update;
  if not found or v_row.status<>'pending' then raise exception 'طلب الدفع غير متاح للمراجعة.'; end if;
  if p_action not in ('confirm','partial','reject') then raise exception 'إجراء غير صحيح.'; end if;
  if p_action='reject' then
    update public.transport_payment_submissions set status='rejected',
      admin_note=coalesce(p_note,''),reviewed_at=now(),reviewed_by=(select auth.uid())
      where id=p_submission_id;
  else
    if p_confirmed_amount<=0 or p_confirmed_amount>v_row.amount_submitted then
      raise exception 'قيمة التحصيل غير صحيحة.';
    end if;
    update public.transport_payment_submissions set
      status=case when p_confirmed_amount=v_row.amount_submitted then 'confirmed' else 'partially_confirmed' end,
      amount_confirmed=p_confirmed_amount,admin_note=coalesce(p_note,''),
      reviewed_at=now(),reviewed_by=(select auth.uid())
      where id=p_submission_id;
    if p_action='confirm' and p_confirmed_amount=v_row.amount_submitted then
      update public.transport_driver_restrictions set is_restricted=false,
        reason='',reinstated_at=now(),reinstated_by=(select auth.uid()),updated_at=now()
      where driver_provider_id=v_row.driver_provider_id;
      insert into public.transport_driver_restriction_events(driver_provider_id,action,actor_user_id)
      values(v_row.driver_provider_id,'reinstated',(select auth.uid()));
    end if;
  end if;
end;
$fn$;

create or replace function public.admin_set_transport_driver_rate(
  p_driver_provider_id text,p_rate numeric,p_agreed boolean,p_note text default ''
) returns uuid language plpgsql security definer set search_path=''
as $fn$
declare v_id uuid;
begin
  if not private.transport_is_admin() then raise exception 'admin only'; end if;
  if not p_agreed then raise exception 'لا يمكن تفعيل النسبة قبل توثيق موافقة السائق.'; end if;
  insert into public.transport_commission_rate_history(
    driver_provider_id,rate_percent,effective_at,agreed_at,agreement_note,created_by
  ) values(p_driver_provider_id,p_rate,now(),now(),coalesce(p_note,''),(select auth.uid()))
  returning id into v_id;
  return v_id;
end;
$fn$;

create or replace function public.admin_set_transport_driver_restriction(
  p_driver_provider_id text,p_restricted boolean,p_reason text default ''
) returns void language plpgsql security definer set search_path=''
as $fn$
begin
  if not private.transport_is_admin() then raise exception 'admin only'; end if;
  insert into public.transport_driver_restrictions(
    driver_provider_id,is_restricted,reason,restricted_at,restricted_by,updated_at
  ) values(p_driver_provider_id,p_restricted,coalesce(p_reason,''),
    case when p_restricted then now() end,
    case when p_restricted then (select auth.uid()) end,now())
  on conflict(driver_provider_id) do update set
    is_restricted=excluded.is_restricted,reason=excluded.reason,
    restricted_at=case when excluded.is_restricted then now() else transport_driver_restrictions.restricted_at end,
    restricted_by=case when excluded.is_restricted then (select auth.uid()) else transport_driver_restrictions.restricted_by end,
    reinstated_at=case when not excluded.is_restricted then now() else transport_driver_restrictions.reinstated_at end,
    reinstated_by=case when not excluded.is_restricted then (select auth.uid()) else transport_driver_restrictions.reinstated_by end,
    updated_at=now();
  insert into public.transport_driver_restriction_events(driver_provider_id,action,reason,actor_user_id)
  values(p_driver_provider_id,case when p_restricted then 'restricted' else 'reinstated' end,
    coalesce(p_reason,''),(select auth.uid()));
end;
$fn$;

alter table public.transport_ride_accounting enable row level security;
alter table public.transport_payment_submissions enable row level security;
alter table public.transport_driver_restrictions enable row level security;
alter table public.transport_driver_restriction_events enable row level security;
alter table public.transport_commission_rate_history enable row level security;
alter table public.transport_period_closes enable row level security;
alter table public.transport_period_close_lines enable row level security;

drop policy if exists transport_accounting_private_read on public.transport_ride_accounting;
create policy transport_accounting_private_read on public.transport_ride_accounting
for select to authenticated using(driver_user_id=(select auth.uid()) or private.transport_is_admin());
drop policy if exists transport_payment_private_read on public.transport_payment_submissions;
create policy transport_payment_private_read on public.transport_payment_submissions
for select to authenticated using(driver_user_id=(select auth.uid()) or private.transport_is_admin());
drop policy if exists transport_restriction_private_read on public.transport_driver_restrictions;
create policy transport_restriction_private_read on public.transport_driver_restrictions
for select to authenticated using(
  exists(select 1 from public.registration_requests r where r.id=driver_provider_id and r.user_id=(select auth.uid()))
  or private.transport_is_admin()
);
drop policy if exists transport_rate_private_read on public.transport_commission_rate_history;
create policy transport_rate_private_read on public.transport_commission_rate_history
for select to authenticated using(
  exists(select 1 from public.registration_requests r where r.id=driver_provider_id and r.user_id=(select auth.uid()))
  or private.transport_is_admin()
);
drop policy if exists transport_period_close_admin_read on public.transport_period_closes;
create policy transport_period_close_admin_read on public.transport_period_closes
for select to authenticated using(private.transport_is_admin());
drop policy if exists transport_period_lines_admin_read on public.transport_period_close_lines;
create policy transport_period_lines_admin_read on public.transport_period_close_lines
for select to authenticated using(private.transport_is_admin());

revoke all on public.transport_ride_accounting,public.transport_payment_submissions,
 public.transport_driver_restrictions,public.transport_driver_restriction_events,
 public.transport_commission_rate_history,public.transport_period_closes,
 public.transport_period_close_lines from anon,authenticated;
grant select on public.transport_ride_accounting,public.transport_payment_submissions,
 public.transport_driver_restrictions,public.transport_commission_rate_history,
 public.transport_period_closes,public.transport_period_close_lines to authenticated;
revoke all on function public.submit_transport_payment(numeric,text,text,text) from public,anon;
revoke all on function public.admin_review_transport_payment(uuid,text,numeric,text) from public,anon,authenticated;
revoke all on function public.admin_set_transport_driver_rate(text,numeric,boolean,text) from public,anon,authenticated;
revoke all on function public.admin_set_transport_driver_restriction(text,boolean,text) from public,anon,authenticated;
grant execute on function public.submit_transport_payment(numeric,text,text,text) to authenticated;
grant execute on function public.admin_review_transport_payment(uuid,text,numeric,text) to authenticated;
grant execute on function public.admin_set_transport_driver_rate(text,numeric,boolean,text) to authenticated;
grant execute on function public.admin_set_transport_driver_restriction(text,boolean,text) to authenticated;

commit;
