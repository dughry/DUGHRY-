create table if not exists public.marketplace_purchase_requests (
  id uuid primary key default gen_random_uuid(),
  listing_id text not null references public.market_listings(id) on delete restrict,
  buyer_user_id uuid not null references auth.users(id) on delete restrict,
  seller_user_id uuid not null references auth.users(id) on delete restrict,
  status text not null default 'pending' check (status in ('pending','accepted','rejected','cancelled','completed')),
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  buyer_confirmed_at timestamptz,
  seller_confirmed_at timestamptz,
  completed_at timestamptz,
  constraint marketplace_purchase_requests_not_self check (buyer_user_id <> seller_user_id)
);
create unique index if not exists marketplace_one_active_request_per_listing
  on public.marketplace_purchase_requests(listing_id) where status in ('pending','accepted');
create index if not exists marketplace_purchase_requests_buyer_idx on public.marketplace_purchase_requests(buyer_user_id, created_at desc);
create index if not exists marketplace_purchase_requests_seller_idx on public.marketplace_purchase_requests(seller_user_id, created_at desc);
create table if not exists public.marketplace_messages (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.marketplace_purchase_requests(id) on delete cascade,
  sender_user_id uuid not null references auth.users(id) on delete restrict,
  body text not null check (char_length(trim(body)) between 1 and 3000),
  created_at timestamptz not null default now()
);
create index if not exists marketplace_messages_request_idx on public.marketplace_messages(request_id, created_at);
alter table public.marketplace_purchase_requests enable row level security;
alter table public.marketplace_messages enable row level security;
drop policy if exists "Marketplace participants read their requests" on public.marketplace_purchase_requests;
create policy "Marketplace participants read their requests" on public.marketplace_purchase_requests for select to authenticated
using (auth.uid() in (buyer_user_id, seller_user_id) or ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin' and is_dughry_owner_admin()));
drop policy if exists "Marketplace participants read chat" on public.marketplace_messages;
create policy "Marketplace participants read chat" on public.marketplace_messages for select to authenticated
using (exists (select 1 from public.marketplace_purchase_requests r where r.id=request_id and auth.uid() in (r.buyer_user_id,r.seller_user_id) and r.status in ('accepted','completed')));
drop policy if exists "Marketplace participants send chat" on public.marketplace_messages;
create policy "Marketplace participants send chat" on public.marketplace_messages for insert to authenticated
with check (sender_user_id=auth.uid() and exists (select 1 from public.marketplace_purchase_requests r where r.id=request_id and auth.uid() in (r.buyer_user_id,r.seller_user_id) and r.status='accepted'));
grant select on public.marketplace_purchase_requests to authenticated;
grant select, insert on public.marketplace_messages to authenticated;
create or replace function public.marketplace_create_purchase_request(p_listing_id text) returns uuid
language plpgsql security definer set search_path=public,auth as $$
declare v_listing public.market_listings%rowtype; v_request_id uuid;
begin
 if auth.uid() is null then raise exception 'يجب تسجيل الدخول أولاً'; end if;
 select * into v_listing from public.market_listings where id=p_listing_id and status='approved' for update;
 if not found then raise exception 'الإعلان غير متاح حالياً'; end if;
 if v_listing.owner_user_id=auth.uid() then raise exception 'لا يمكنك طلب شراء إعلانك'; end if;
 insert into public.marketplace_purchase_requests(listing_id,buyer_user_id,seller_user_id) values(p_listing_id,auth.uid(),v_listing.owner_user_id) returning id into v_request_id;
 return v_request_id;
exception when unique_violation then raise exception 'يوجد طلب شراء نشط بالفعل على هذا الإعلان';
end; $$;
create or replace function public.marketplace_respond_purchase_request(p_request_id uuid,p_accept boolean) returns void
language plpgsql security definer set search_path=public,auth as $$
declare v_request public.marketplace_purchase_requests%rowtype;
begin
 select * into v_request from public.marketplace_purchase_requests where id=p_request_id for update;
 if not found or v_request.seller_user_id<>auth.uid() then raise exception 'غير مسموح بهذا الإجراء'; end if;
 if v_request.status<>'pending' then raise exception 'تمت معالجة الطلب بالفعل'; end if;
 update public.marketplace_purchase_requests set status=case when p_accept then 'accepted' else 'rejected' end, accepted_at=case when p_accept then now() else null end where id=p_request_id;
end; $$;
create or replace function public.marketplace_confirm_purchase_completion(p_request_id uuid) returns text
language plpgsql security definer set search_path=public,auth as $$
declare v_request public.marketplace_purchase_requests%rowtype;
begin
 select * into v_request from public.marketplace_purchase_requests where id=p_request_id for update;
 if not found or auth.uid() not in (v_request.buyer_user_id,v_request.seller_user_id) then raise exception 'غير مسموح بهذا الإجراء'; end if;
 if v_request.status<>'accepted' then raise exception 'الطلب ليس في حالة تسمح بتأكيد الإتمام'; end if;
 update public.marketplace_purchase_requests set
 buyer_confirmed_at=case when auth.uid()=buyer_user_id then coalesce(buyer_confirmed_at,now()) else buyer_confirmed_at end,
 seller_confirmed_at=case when auth.uid()=seller_user_id then coalesce(seller_confirmed_at,now()) else seller_confirmed_at end
 where id=p_request_id returning * into v_request;
 if v_request.buyer_confirmed_at is not null and v_request.seller_confirmed_at is not null then
  update public.marketplace_purchase_requests set status='completed',completed_at=now() where id=p_request_id;
  update public.market_listings set status='sold' where id=v_request.listing_id and status='approved';
  return 'completed';
 end if;
 return 'waiting_for_other_party';
end; $$;
revoke all on function public.marketplace_create_purchase_request(text) from public;
revoke all on function public.marketplace_respond_purchase_request(uuid,boolean) from public;
revoke all on function public.marketplace_confirm_purchase_completion(uuid) from public;
grant execute on function public.marketplace_create_purchase_request(text) to authenticated;
grant execute on function public.marketplace_respond_purchase_request(uuid,boolean) to authenticated;
grant execute on function public.marketplace_confirm_purchase_completion(uuid) to authenticated;