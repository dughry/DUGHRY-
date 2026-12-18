alter table public.market_listings
  add column if not exists payment_fee_amount numeric(10,2) not null default 10.00,
  add column if not exists payment_status text not null default 'pending',
  add column if not exists payment_proof_path text,
  add column if not exists payment_reviewed_at timestamptz,
  add column if not exists payment_reviewed_by uuid;

alter table public.market_listings
  drop constraint if exists market_listings_payment_status_check;
alter table public.market_listings
  add constraint market_listings_payment_status_check
  check (payment_status in ('pending','verified','rejected'));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('market-payment-proofs', 'market-payment-proofs', false, 5242880,
        array['image/jpeg','image/png','image/webp'])
on conflict (id) do update
set public = false, file_size_limit = 5242880,
    allowed_mime_types = array['image/jpeg','image/png','image/webp'];

drop policy if exists "Marketplace owners upload own payment proofs" on storage.objects;
create policy "Marketplace owners upload own payment proofs"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'market-payment-proofs'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Marketplace admins view payment proofs" on storage.objects;
create policy "Marketplace admins view payment proofs"
on storage.objects for select to authenticated
using (
  bucket_id = 'market-payment-proofs'
  and (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
  and is_dughry_owner_admin()
);

drop policy if exists "Marketplace owners view own payment proofs" on storage.objects;
create policy "Marketplace owners view own payment proofs"
on storage.objects for select to authenticated
using (
  bucket_id = 'market-payment-proofs'
  and (storage.foldername(name))[1] = auth.uid()::text
);