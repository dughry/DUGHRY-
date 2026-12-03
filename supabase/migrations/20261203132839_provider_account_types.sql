-- Store each provider's independent account type without changing the
-- existing internal merchant role used by current RLS policies.
alter table public.registration_requests
  add column if not exists provider_type text;

create or replace function public.sync_provider_directory_from_registration()
returns trigger
language plpgsql
set search_path to 'pg_catalog', 'public'
as $function$
declare
  v_category_key text;
  v_center text;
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
  v_category_key := case
    when new.provider_type = 'restaurantOwner' then 'restaurants'
    when new.provider_type = 'clothingShopOwner' then 'clothing'
    when new.provider_type = 'electricalApplianceShopOwner' then 'electrical_appliances'
    when new.provider_type = 'sparePartsShopOwner' then 'spare_parts'
    when new.provider_type = 'homeToolsShopOwner' then 'home_tools'
    when new.provider_type = 'supermarketOwner' then 'supermarkets'
    when new.provider_type = 'transportProvider' then 'transport'
    when new.provider_type = 'hotelOwner' then 'hotels'
    when new.provider_type = 'doctor' or new.role = 'doctor' then 'doctor_booking'
    when new.provider_type = 'technician' or new.role = 'technician' then 'technicians'
    when new.role = 'merchant' and new.primary_detail = 'مطاعم ووجبات' then 'restaurants'
    when new.role = 'merchant' and new.primary_detail = 'مواد غذائية وسوبر ماركت' then 'supermarkets'
    when new.role = 'merchant' and new.primary_detail = 'مستلزمات منزلية وأجهزة' then 'home_tools'
    when new.role = 'merchant' and new.primary_detail = 'ملابس وأحذية' then 'clothing'
    when new.role = 'merchant' and new.primary_detail = 'مواد بناء وتشطيبات' then 'home_tools'
    when new.role = 'merchant' and new.primary_detail = 'إلكترونيات وهواتف' then 'electrical_appliances'
    when new.role = 'merchant' and new.primary_detail = 'قطع غيار سيارات' then 'spare_parts'
    when new.role = 'merchant' and new.primary_detail = 'خدمات إقامة وحجوزات' then 'hotels'
    when new.role = 'merchant' and new.primary_detail = 'خدمات نقل ومشاوير' then 'transport'
    else 'merchant_other'
  end;

  insert into public.provider_directory (
    provider_id, role, display_name, governorate_ar, center_ar,
    category_key, primary_detail, status, updated_at
  ) values (
    new.id, 'merchant', new.full_name, coalesce(new.governorate_ar, ''),
    v_center, v_category_key, coalesce(new.primary_detail, ''),
    'active', now()
  )
  on conflict (provider_id) do update set
    role = excluded.role,
    display_name = excluded.display_name,
    governorate_ar = excluded.governorate_ar,
    center_ar = excluded.center_ar,
    category_key = excluded.category_key,
    primary_detail = excluded.primary_detail,
    status = 'active',
    updated_at = now();

  return new;
end;
$function$;
