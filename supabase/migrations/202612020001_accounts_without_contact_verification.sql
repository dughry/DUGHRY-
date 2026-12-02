-- DUGHRY account-first onboarding: anonymous server identities and owner-scoped marketplace records.
-- Additive changes only; existing customer/provider rows and listings are retained.

alter table public.market_listings
  add column if not exists owner_user_id uuid references auth.users(id) on delete set null;

create index if not exists market_listings_owner_user_id_idx
  on public.market_listings(owner_user_id);

-- Providers can now submit an application with an anonymous Supabase identity.
-- Keep the previous email-authenticated path working during the transition.
drop policy if exists "Authenticated providers can submit own application"
  on public.registration_requests;

create policy "Users can submit own provider application"
  on public.registration_requests
  for insert
  to authenticated
  with check (
    user_id = (select auth.uid())
    and role = any (array['merchant'::text, 'doctor'::text, 'technician'::text])
    and status = 'pendingAdmin'::text
    and accepted_contract = true
    and (
      (
        (select auth.jwt() ->> 'is_anonymous') = 'true'
        and email is null
      )
      or
      (
        (select auth.jwt() ->> 'is_anonymous') = 'false'
        and email is not null
        and lower(email) = lower((select auth.jwt() ->> 'email'))
      )
    )
  );

-- Marketplace submissions must be attached to the signed-in app identity.
drop policy if exists "Public can submit marketplace listings"
  on public.market_listings;

create policy "Authenticated users submit own pending marketplace listings"
  on public.market_listings
  for insert
  to authenticated
  with check (
    owner_user_id = (select auth.uid())
    and status = 'pending'::text
  );

create policy "Owners can edit own pending marketplace listings"
  on public.market_listings
  for update
  to authenticated
  using (
    owner_user_id = (select auth.uid())
    and status = 'pending'::text
  )
  with check (
    owner_user_id = (select auth.uid())
    and status = 'pending'::text
  );

create policy "Owners can delete own pending marketplace listings"
  on public.market_listings
  for delete
  to authenticated
  using (
    owner_user_id = (select auth.uid())
    and status = 'pending'::text
  );

-- Store marketplace images under the owner's UUID folder.
drop policy if exists "Public can upload marketplace listing images"
  on storage.objects;

create policy "Users upload own marketplace listing images"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'market-listings'::text
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
