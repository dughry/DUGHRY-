-- Reproducible DUGHRY demo marketplace dataset for end-to-end customer checkout tests.
-- All names and phone numbers below are synthetic test data, not real businesses.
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
    when new.role = 'doctor' then 'doctor_booking'
    when new.role = 'technician' then 'technicians'
    when new.role = 'merchant' and new.primary_detail = 'مطاعم ووجبات' then 'restaurants'
    when new.role = 'merchant' and new.primary_detail = 'مواد غذائية وسوبر ماركت' then 'supermarkets'
    when new.role = 'merchant' and new.primary_detail = 'ملابس وأحذية' then 'clothing'
    when new.role = 'merchant' and new.primary_detail = 'إلكترونيات وهواتف' then 'electrical_appliances'
    when new.role = 'merchant' and new.primary_detail = 'قطع غيار سيارات' then 'spare_parts'
    when new.role = 'merchant' and new.primary_detail = 'مستلزمات منزلية وأجهزة' then 'home_tools'
    when new.role = 'merchant' and new.primary_detail = 'خدمات إقامة وحجوزات' then 'hotels'
    when new.role = 'merchant' and new.primary_detail = 'خدمات نقل ومشاوير' then 'transport'
    else 'merchant_other'
  end;

  insert into public.provider_directory (
    provider_id, role, display_name, governorate_ar, center_ar,
    category_key, primary_detail, status, updated_at
  ) values (
    new.id, new.role, new.full_name, coalesce(new.governorate_ar, ''),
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

insert into public.registration_requests
(id, role, full_name, phone, governorate_ar, address_or_center, primary_detail,
 secondary_detail, status, accepted_contract, contract_version, accepted_at, user_id, email)
values
('DEMO-M-REST-01','merchant','مطعم دوجري التجريبي','01000000001','القاهرة','مدينة نصر','مطاعم ووجبات','حساب تجريبي لاختبار الطلبات داخل دوجري','active',true,'DUGHRY-DEMO-1.0',now(),null,null),
('DEMO-M-SUPER-01','merchant','سوبر ماركت دوجري التجريبي','01000000002','القاهرة','مدينة نصر','مواد غذائية وسوبر ماركت','حساب تجريبي لاختبار الطلبات داخل دوجري','active',true,'DUGHRY-DEMO-1.0',now(),null,null),
('DEMO-M-CLOTH-01','merchant','متجر ملابس دوجري التجريبي','01000000003','القاهرة','مدينة نصر','ملابس وأحذية','حساب تجريبي لاختبار الطلبات داخل دوجري','active',true,'DUGHRY-DEMO-1.0',now(),null,null),
('DEMO-M-ELEC-01','merchant','متجر أجهزة دوجري التجريبي','01000000004','القاهرة','مدينة نصر','إلكترونيات وهواتف','حساب تجريبي لاختبار الطلبات داخل دوجري','active',true,'DUGHRY-DEMO-1.0',now(),null,null),
('DEMO-M-SPARE-01','merchant','قطع غيار دوجري التجريبي','01000000005','القاهرة','مدينة نصر','قطع غيار سيارات','حساب تجريبي لاختبار الطلبات داخل دوجري','active',true,'DUGHRY-DEMO-1.0',now(),null,null),
('DEMO-M-HOME-01','merchant','مستلزمات منزلية دوجري التجريبي','01000000006','القاهرة','مدينة نصر','مستلزمات منزلية وأجهزة','حساب تجريبي لاختبار الطلبات داخل دوجري','active',true,'DUGHRY-DEMO-1.0',now(),null,null),
('DEMO-M-HOTEL-01','merchant','إقامة دوجري التجريبية','01000000007','القاهرة','مدينة نصر','خدمات إقامة وحجوزات','حساب تجريبي لاختبار الطلبات داخل دوجري','active',true,'DUGHRY-DEMO-1.0',now(),null,null),
('DEMO-M-TRANS-01','merchant','مواصلات دوجري التجريبية','01000000008','القاهرة','مدينة نصر','خدمات نقل ومشاوير','حساب تجريبي لاختبار الطلبات داخل دوجري','active',true,'DUGHRY-DEMO-1.0',now(),null,null),
('DEMO-M-MARKET-01','merchant','بائع سوق دوجري التجريبي','01000000011','القاهرة','مدينة نصر','إلكترونيات وهواتف','حساب تجريبي لقسم السوق المفتوح','active',true,'DUGHRY-DEMO-1.0',now(),null,null),
('DEMO-DOC-01','doctor','دكتور دوجري التجريبي','01000000009','القاهرة','مدينة نصر','طب عام وأسرة','سعر الكشف التجريبي: 250 جنيه','active',true,'DUGHRY-DEMO-1.0',now(),null,null),
('DEMO-TECH-01','technician','فني دوجري التجريبي','01000000010','القاهرة','مدينة نصر','كهرباء منازل وصيانة','أجر الزيارة التجريبي: 200 جنيه','active',true,'DUGHRY-DEMO-1.0',now(),null,null)
on conflict (id) do update set
  role = excluded.role,
  full_name = excluded.full_name,
  phone = excluded.phone,
  governorate_ar = excluded.governorate_ar,
  address_or_center = excluded.address_or_center,
  primary_detail = excluded.primary_detail,
  secondary_detail = excluded.secondary_detail,
  status = excluded.status,
  accepted_contract = excluded.accepted_contract,
  contract_version = excluded.contract_version,
  accepted_at = excluded.accepted_at;

insert into public.provider_catalog_items (provider_id,name,description,category_key,price,unit_label,status)
select v.provider_id,v.name,v.description,v.category_key,v.price,v.unit_label,'active'
from (values
('DEMO-M-REST-01','وجبة مشويات مشكلة','وجبة تجريبية من مطعم دوجري','restaurants',185::numeric,'لكل وجبة'),
('DEMO-M-REST-01','بيتزا خضار وسط','بيتزا تجريبية من مطعم دوجري','restaurants',145::numeric,'لكل بيتزا'),
('DEMO-M-REST-01','ساندوتش فراخ مشوي','ساندوتش تجريبي من مطعم دوجري','restaurants',95::numeric,'لكل ساندوتش'),
('DEMO-M-REST-01','بطاطس ومشروب','إضافة تجريبية للطلب','restaurants',55::numeric,'لكل طلب'),
('DEMO-M-SUPER-01','أرز 1 كجم','منتج تجريبي لاختبار السلة','supermarkets',35::numeric,'لكل كيس'),
('DEMO-M-SUPER-01','زيت طعام 1 لتر','منتج تجريبي لاختبار السلة','supermarkets',75::numeric,'لكل زجاجة'),
('DEMO-M-CLOTH-01','تيشيرت قطني رجالي','مقاس ولون تجريبي','clothing',220::numeric,'لكل قطعة'),
('DEMO-M-ELEC-01','خلاط كهربائي 900 واط','جهاز تجريبي','electrical_appliances',2450::numeric,'لكل قطعة'),
('DEMO-M-SPARE-01','فلتر زيت سيارة','قطعة غيار تجريبية','spare_parts',180::numeric,'لكل قطعة'),
('DEMO-M-HOME-01','طقم أواني طهي','منتج منزلي تجريبي','home_tools',680::numeric,'لكل طقم'),
('DEMO-M-HOTEL-01','إقامة غرفة لليلة','عنصر تجريبي لعرض خدمات الإقامة','hotels',1200::numeric,'لليلة'),
('DEMO-M-TRANS-01','مشوار داخل القاهرة','عنصر تجريبي لعرض خدمات النقل','transport',90::numeric,'لكل مشوار'),
('DEMO-M-MARKET-01','سماعة بلوتوث مستعملة','منتج تجريبي لاختبار عرض السوق المفتوح والشراء','open_market',450::numeric,'لكل قطعة')
) as v(provider_id,name,description,category_key,price,unit_label)
where not exists (
  select 1 from public.provider_catalog_items p
  where p.provider_id = v.provider_id and p.name = v.name
);