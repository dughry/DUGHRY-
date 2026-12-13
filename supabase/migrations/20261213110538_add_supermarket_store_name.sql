alter table public.registration_requests
  add column if not exists store_name text;

comment on column public.registration_requests.store_name is
  'Independent public name of a supermarket business; nullable for legacy and non-supermarket provider applications.';

create or replace function public.sync_provider_directory_from_registration()
returns trigger
language plpgsql
security definer
set search_path to 'pg_catalog', 'public'
as $function$
declare
  v_category_key text;
  v_existing_category text;
  v_center text;
  v_display_name text;
begin
  if tg_op = 'DELETE' then
    delete from public.provider_directory where provider_id = old.id;
    return old;
  end if;

  if new.role not in ('merchant', 'doctor', 'technician')
     or new.status <> 'active' then
    delete from public.provider_directory where provider_id = new.id;
    return new;
  end if;

  v_center := btrim(split_part(coalesce(new.address_or_center, ''), ' - ', 1));

  select d.category_key
    into v_existing_category
  from public.provider_directory d
  where d.provider_id = new.id;

  v_category_key := case
    when new.role = 'doctor' or new.provider_type = 'doctor' then 'doctor_booking'
    when new.role = 'technician' or new.provider_type = 'technician' then 'technicians'
    when new.provider_type = 'restaurantOwner' then 'restaurants'
    when new.provider_type = 'clothingShopOwner' then 'clothing'
    when new.provider_type = 'electricalApplianceShopOwner' then 'electrical_appliances'
    when new.provider_type = 'sparePartsShopOwner' then 'spare_parts'
    when new.provider_type = 'homeToolsShopOwner' then 'home_tools'
    when new.provider_type = 'supermarketOwner' then 'supermarkets'
    when new.provider_type = 'transportProvider' then 'transport'
    when new.provider_type = 'hotelOwner' then 'hotels'
    when new.role = 'merchant' and new.primary_detail in ('مطاعم ووجبات', 'صاحب مطعم', 'مطعم', 'مطاعم') then 'restaurants'
    when new.role = 'merchant' and new.primary_detail in ('مواد غذائية وسوبر ماركت', 'صاحب سوبر ماركت', 'سوبر ماركت') then 'supermarkets'
    when new.role = 'merchant' and new.primary_detail in ('مستلزمات منزلية وأجهزة', 'مستلزمات منزلية', 'أجهزة منزلية') then 'home_tools'
    when new.role = 'merchant' and new.primary_detail in ('ملابس وأحذية', 'محل ملابس', 'ملابس') then 'clothing'
    when new.role = 'merchant' and new.primary_detail = 'مواد بناء وتشطيبات' then 'home_tools'
    when new.role = 'merchant' and new.primary_detail in ('إلكترونيات وهواتف', 'إلكترونيات', 'هواتف') then 'electrical_appliances'
    when new.role = 'merchant' and new.primary_detail in ('قطع غيار سيارات', 'قطع غيار') then 'spare_parts'
    when new.role = 'merchant' and new.primary_detail in ('خدمات إقامة وحجوزات', 'فندق', 'فنادق') then 'hotels'
    when new.role = 'merchant' and new.primary_detail in ('خدمات نقل ومشاوير', 'نقل ومشاوير') then 'transport'
    else coalesce(v_existing_category, 'merchant_other')
  end;

  v_display_name := case
    when new.provider_type = 'supermarketOwner'
      then coalesce(nullif(btrim(new.store_name), ''), new.full_name)
    else new.full_name
  end;

  insert into public.provider_directory (
    provider_id, role, display_name, governorate_ar, center_ar,
    category_key, primary_detail, status, updated_at,
    profile_image_path, business_image_path
  ) values (
    new.id, new.role, v_display_name, coalesce(new.governorate_ar, ''),
    v_center, v_category_key, coalesce(new.primary_detail, ''),
    'active', now(), new.profile_image_path, new.business_image_path
  )
  on conflict (provider_id) do update set
    role = excluded.role,
    display_name = excluded.display_name,
    governorate_ar = excluded.governorate_ar,
    center_ar = excluded.center_ar,
    category_key = excluded.category_key,
    primary_detail = excluded.primary_detail,
    status = 'active',
    updated_at = now(),
    profile_image_path = excluded.profile_image_path,
    business_image_path = excluded.business_image_path;

  return new;
end;
$function$;

drop trigger if exists trg_sync_provider_directory on public.registration_requests;

create trigger trg_sync_provider_directory
after insert or delete or update of
  role, provider_type, full_name, store_name, governorate_ar,
  address_or_center, primary_detail, status, profile_image_path, business_image_path
on public.registration_requests
for each row execute function public.sync_provider_directory_from_registration();
