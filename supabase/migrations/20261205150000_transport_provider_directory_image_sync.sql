-- Keep the public provider directory synchronized when an administrator approves
-- a provider profile or vehicle image change. The approved registration row remains
-- the source of truth; pending change requests do not alter this directory.
drop trigger if exists trg_sync_provider_directory on public.registration_requests;

create trigger trg_sync_provider_directory
after insert or delete or update of
  role, full_name, governorate_ar, address_or_center, primary_detail, status,
  profile_image_path, business_image_path
on public.registration_requests
for each row execute function public.sync_provider_directory_from_registration();
