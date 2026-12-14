-- Preserve the exact provider contract copy accepted by clothing shop owners.
-- Legacy rows remain NULL when their original historical text is not available.
alter table public.registration_requests
  add column if not exists accepted_contract_text text;

alter table public.registration_requests
  drop constraint if exists registration_requests_accepted_contract_text_check;

alter table public.registration_requests
  add constraint registration_requests_accepted_contract_text_check
  check (
    accepted_contract_text is null
    or char_length(btrim(accepted_contract_text)) between 1 and 20000
  );

comment on column public.registration_requests.accepted_contract_text is
  'Exact versioned provider contract text accepted at registration; null is retained for legacy records whose original text was not stored.';
