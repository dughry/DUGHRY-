alter table public.registration_requests
  add constraint registration_requests_store_name_length_check
  check (
    store_name is null
    or char_length(btrim(store_name)) between 1 and 160
  );

alter table public.registration_requests
  add constraint registration_requests_supermarket_store_name_required
  check (
    provider_type is distinct from 'supermarketOwner'
    or nullif(btrim(store_name), '') is not null
  );
