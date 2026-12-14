begin;
CREATE OR REPLACE FUNCTION private.snapshot_provider_commission_rate()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_rate numeric(5,2);
  v_enabled boolean;
  v_category text;
  v_provider_rate numeric(5,2);
  v_provider_enabled boolean;
begin
  if new.assigned_provider_id is null then
    return new;
  end if;

  select d.category_key into v_category
  from public.provider_directory d
  where d.provider_id = new.assigned_provider_id
  limit 1;

  if v_category = 'restaurants' then
    return new;
  elsif v_category = 'supermarkets' then
    select s.commission_enabled, s.commission_rate
      into v_enabled, v_rate
    from public.supermarket_commission_settings s
    where s.singleton = true;

    select p.commission_enabled, p.commission_rate
      into v_provider_enabled, v_provider_rate
    from public.supermarket_provider_commission_rates p
    where p.provider_id = new.assigned_provider_id;

    if found and coalesce(v_provider_enabled, false) then
      v_enabled := true;
      v_rate := v_provider_rate;
    end if;

    new.commission_rate := case when coalesce(v_enabled, false) then coalesce(v_rate, 0) else 0 end;
    new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    return new;

  elsif v_category = 'electrical_appliances' then
    if tg_op = 'INSERT' or old.assigned_provider_id is distinct from new.assigned_provider_id then
      select s.commission_enabled, s.commission_rate into v_enabled, v_rate
          from public.electrical_appliances_commission_settings s where s.singleton = true;
          if not coalesce(v_enabled, false) then
            new.commission_rate := 0; new.commission_amount := 0; return new;
          end if;
          select p.commission_enabled, p.commission_rate into v_provider_enabled, v_provider_rate
          from public.electrical_appliances_provider_commission_rates p
          where p.provider_id = new.assigned_provider_id;
          if found then
            v_rate := case when coalesce(v_provider_enabled, false)
              then coalesce(v_provider_rate, 0) else 0 end;
          end if;
          new.commission_rate := coalesce(v_rate, 0);
          new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    end if;
    return new;
  elsif v_category = 'spare_parts' then
    if tg_op = 'INSERT' or old.assigned_provider_id is distinct from new.assigned_provider_id then
      select s.commission_enabled, s.commission_rate into v_enabled, v_rate
          from public.spare_parts_commission_settings s where s.singleton = true;
          if not coalesce(v_enabled, false) then
            new.commission_rate := 0; new.commission_amount := 0; return new;
          end if;
          select p.commission_enabled, p.commission_rate into v_provider_enabled, v_provider_rate
          from public.spare_parts_provider_commission_rates p
          where p.provider_id = new.assigned_provider_id;
          if found then
            v_rate := case when coalesce(v_provider_enabled, false)
              then coalesce(v_provider_rate, 0) else 0 end;
          end if;
          new.commission_rate := coalesce(v_rate, 0);
          new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    end if;
    return new;
  elsif v_category = 'home_tools' then
    if tg_op = 'INSERT' or old.assigned_provider_id is distinct from new.assigned_provider_id then
      select s.commission_enabled, s.commission_rate into v_enabled, v_rate
          from public.home_tools_commission_settings s where s.singleton = true;
          if not coalesce(v_enabled, false) then
            new.commission_rate := 0; new.commission_amount := 0; return new;
          end if;
          select p.commission_enabled, p.commission_rate into v_provider_enabled, v_provider_rate
          from public.home_tools_provider_commission_rates p
          where p.provider_id = new.assigned_provider_id;
          if found then
            v_rate := case when coalesce(v_provider_enabled, false)
              then coalesce(v_provider_rate, 0) else 0 end;
          end if;
          new.commission_rate := coalesce(v_rate, 0);
          new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    end if;
    return new;
  elsif v_category = 'clothing' then
    select s.commission_enabled, s.commission_rate
      into v_enabled, v_rate
    from public.clothing_commission_settings s
    where s.singleton = true;

    -- Department switch is authoritative: when off, no clothing store is charged.
    if not coalesce(v_enabled, false) then
      new.commission_rate := 0;
      new.commission_amount := 0;
      return new;
    end if;

    select p.commission_enabled, p.commission_rate
      into v_provider_enabled, v_provider_rate
    from public.clothing_provider_commission_rates p
    where p.provider_id = new.assigned_provider_id;

    if found then
      v_rate := case when coalesce(v_provider_enabled, false) then coalesce(v_provider_rate, 0) else 0 end;
    end if;

    new.commission_rate := coalesce(v_rate, 0);
    new.commission_amount := round(coalesce(new.total_amount, 0) * new.commission_rate / 100, 2);
    return new;
  end if;

  if tg_op = 'INSERT' or old.assigned_provider_id is distinct from new.assigned_provider_id then
    select coalesce(
      (select pr.rate
       from public.provider_commission_rates pr
       where pr.provider_id = new.assigned_provider_id),
      (select cs.default_rate
       from public.dughry_commission_settings cs
       where cs.singleton = true),
      0
    )
    into v_rate;

    new.commission_rate := v_rate;
    new.commission_amount := round(coalesce(new.total_amount, 0) * v_rate / 100, 2);
  end if;

  return new;
end;
$function$;
CREATE OR REPLACE FUNCTION public.sync_provider_directory_from_registration()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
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
    when new.provider_type in ('electricalApplianceShopOwner', 'sparePartsShopOwner', 'homeToolsShopOwner')
      then coalesce(nullif(btrim(new.store_name), ''), new.full_name)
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
commit;