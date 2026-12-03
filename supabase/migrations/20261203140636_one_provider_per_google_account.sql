create unique index if not exists registration_requests_one_provider_per_user_idx
on public.registration_requests (user_id)
where user_id is not null
  and role in ('merchant', 'doctor', 'technician');
