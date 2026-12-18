create table if not exists public.marketplace_fee_ledger (
  id uuid primary key default gen_random_uuid(),
  listing_id text not null unique references public.market_listings(id) on delete restrict,
  owner_user_id uuid not null,
  seller_name text not null default '',
  amount numeric(10,2) not null check (amount >= 0),
  payment_method text not null default 'manual_wallet_transfer',
  payment_proof_path text,
  verified_at timestamptz not null default now(),
  verified_by uuid
);
create index if not exists marketplace_fee_ledger_owner_verified_idx
  on public.marketplace_fee_ledger(owner_user_id, verified_at desc);
alter table public.marketplace_fee_ledger enable row level security;
drop policy if exists "Marketplace fee ledger owner and admin read" on public.marketplace_fee_ledger;
create policy "Marketplace fee ledger owner and admin read"
on public.marketplace_fee_ledger for select to authenticated
using (
  owner_user_id = auth.uid()
  or ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
      and public.is_dughry_owner_admin())
);
create or replace function public.marketplace_record_verified_fee()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  if new.payment_status = 'verified'
     and (tg_op = 'INSERT' or old.payment_status is distinct from new.payment_status) then
    insert into public.marketplace_fee_ledger
      (listing_id, owner_user_id, seller_name, amount, payment_method,
       payment_proof_path, verified_at, verified_by)
    values
      (new.id, new.owner_user_id, coalesce(new.seller_name, ''),
       coalesce(new.payment_fee_amount, 10), 'manual_wallet_transfer',
       new.payment_proof_path, coalesce(new.payment_reviewed_at, now()),
       new.payment_reviewed_by)
    on conflict (listing_id) do update set
      owner_user_id = excluded.owner_user_id,
      seller_name = excluded.seller_name,
      amount = excluded.amount,
      payment_proof_path = excluded.payment_proof_path,
      verified_at = excluded.verified_at,
      verified_by = excluded.verified_by;
  end if;
  return new;
end;
$$;
drop trigger if exists marketplace_record_verified_fee_after_review on public.market_listings;
create trigger marketplace_record_verified_fee_after_review
after insert or update of payment_status on public.market_listings
for each row execute function public.marketplace_record_verified_fee();
insert into public.marketplace_fee_ledger
  (listing_id, owner_user_id, seller_name, amount, payment_method,
   payment_proof_path, verified_at, verified_by)
select id, owner_user_id, coalesce(seller_name, ''),
       coalesce(payment_fee_amount, 10), 'manual_wallet_transfer',
       payment_proof_path, coalesce(payment_reviewed_at, now()),
       payment_reviewed_by
from public.market_listings where payment_status = 'verified'
on conflict (listing_id) do nothing;
