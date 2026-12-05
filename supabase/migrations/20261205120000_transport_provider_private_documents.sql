alter table public.registration_requests
  add column if not exists transport_details jsonb not null default '{}'::jsonb;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('provider-documents', 'provider-documents', false, 10485760,
        array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict (id) do update
set public = false, file_size_limit = 10485760,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Providers upload own private documents" on storage.objects;
create policy "Providers upload own private documents"
on storage.objects for insert to authenticated
with check (bucket_id = 'provider-documents' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Providers read own private documents" on storage.objects;
create policy "Providers read own private documents"
on storage.objects for select to authenticated
using (bucket_id = 'provider-documents' and (
  (storage.foldername(name))[1] = auth.uid()::text
  or (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
));

drop policy if exists "Providers update own private documents" on storage.objects;
create policy "Providers update own private documents"
on storage.objects for update to authenticated
using (bucket_id = 'provider-documents' and (storage.foldername(name))[1] = auth.uid()::text)
with check (bucket_id = 'provider-documents' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Providers delete own private documents" on storage.objects;
create policy "Providers delete own private documents"
on storage.objects for delete to authenticated
using (bucket_id = 'provider-documents' and (storage.foldername(name))[1] = auth.uid()::text);
