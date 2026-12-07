-- DUGHRY geography and coverage draft
-- STATUS: REVIEW ONLY. NOT EXECUTED. Requires a separate zero-cost test database
-- and explicit approval before any application to the live DUGHRY project.
-- Scope is non-transport geography only. No transport objects are referenced.

begin;

create table if not exists public.dughry_governorates (
  id text primary key,
  name_ar text not null,
  sort_order integer not null unique check (sort_order > 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint dughry_governorates_id_format check (id ~ '^[a-z][a-z0-9_]*$')
);

create table if not exists public.dughry_service_areas (
  id uuid primary key default gen_random_uuid(),
  governorate_id text not null references public.dughry_governorates(id) on update cascade on delete restrict,
  canonical_name_ar text not null check (length(btrim(canonical_name_ar)) > 0),
  area_type text not null default 'area' check (area_type in ('city','center','district','area')),
  sort_order integer not null check (sort_order > 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint dughry_service_areas_name_per_governorate unique (governorate_id, canonical_name_ar),
  constraint dughry_service_areas_id_governorate_unique unique (id, governorate_id),
  constraint dughry_service_areas_order_per_governorate unique (governorate_id, sort_order)
);

create table if not exists public.dughry_coverage_settings (
  id uuid primary key default gen_random_uuid(),
  governorate_id text not null references public.dughry_governorates(id) on update cascade on delete restrict,
  service_area_id uuid null,
  is_open boolean not null,
  reason text null check (reason is null or length(reason) <= 1000),
  updated_by uuid null references auth.users(id) on delete restrict,
  updated_at timestamptz not null default now(),
  constraint dughry_coverage_area_governorate_fk foreign key (service_area_id, governorate_id)
    references public.dughry_service_areas(id, governorate_id) on update cascade on delete restrict
);

create unique index if not exists dughry_coverage_one_governorate_default
  on public.dughry_coverage_settings(governorate_id)
  where service_area_id is null;

create unique index if not exists dughry_coverage_one_area_override
  on public.dughry_coverage_settings(service_area_id)
  where service_area_id is not null;

create index if not exists dughry_service_areas_governorate_order_idx
  on public.dughry_service_areas(governorate_id, sort_order);

create table if not exists public.dughry_coverage_audit (
  id bigint generated always as identity primary key,
  governorate_id text not null references public.dughry_governorates(id) on update cascade on delete restrict,
  service_area_id uuid null references public.dughry_service_areas(id) on update cascade on delete restrict,
  previous_is_open boolean null,
  new_is_open boolean not null,
  reason text null,
  actor_user_id uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);

create index if not exists dughry_coverage_audit_created_idx
  on public.dughry_coverage_audit(created_at desc);
create index if not exists dughry_coverage_audit_governorate_idx
  on public.dughry_coverage_audit(governorate_id, created_at desc);

-- Exact governorate IDs, Arabic names and display order from lib/core/location.dart.
insert into public.dughry_governorates (id, name_ar, sort_order, is_active) values
 ('cairo','القاهرة',1,true),
 ('giza','الجيزة',2,true),
 ('alexandria','الإسكندرية',3,true),
 ('qalyubia','القليوبية',4,true),
 ('sharqia','الشرقية',5,true),
 ('dakahlia','الدقهلية',6,true),
 ('gharbia','الغربية',7,true),
 ('monufia','المنوفية',8,true),
 ('beheira','البحيرة',9,true),
 ('kafr_el_sheikh','كفر الشيخ',10,true),
 ('damietta','دمياط',11,true),
 ('port_said','بورسعيد',12,true),
 ('ismailia','الإسماعيلية',13,true),
 ('suez','السويس',14,true),
 ('north_sinai','شمال سيناء',15,true),
 ('south_sinai','جنوب سيناء',16,true),
 ('new_valley','الوادي الجديد',17,true),
 ('matrouh','مطروح',18,true),
 ('fayoum','الفيوم',19,true),
 ('beni_suef','بني سويف',20,true),
 ('minya','المنيا',21,true),
 ('assiut','أسيوط',22,true),
 ('sohag','سوهاج',23,true),
 ('qena','قنا',24,true),
 ('luxor','الأقصر',25,true),
 ('aswan','أسوان',26,true),
 ('red_sea','البحر الأحمر',27,true)
on conflict (id) do update
set name_ar = excluded.name_ar, sort_order = excluded.sort_order, is_active = true, updated_at = now();

-- Initial selectable areas mirror majorCities exactly; officialDistricts and
-- alias collapsing are deliberately excluded until separately mapped/reviewed.
with source(governorate_id, names) as (
  values
  ('cairo', array['مدينة نصر','مصر الجديدة','المعادي','حلوان','شبرا','عين شمس','المطرية','التجمع الخامس','الشروق','بدر','وسط البلد','الزمالك','المقطم','المرج','السلام']::text[]),
  ('giza', array['الدقي','العجوزة','المهندسين','الهرم','فيصل','بولاق الدكرور','إمبابة','الوراق','6 أكتوبر','الشيخ زايد','الحوامدية','البدرشين','الصف','أطفيح','أوسيم','كرداسة','أبو النمرس']::text[]),
  ('alexandria', array['المنتزه','شرق','وسط','غرب','الجمرك','العجمي','العامرية','برج العرب','سيدي جابر','سموحة','محرم بك','العصافرة','ميامي']::text[]),
  ('qalyubia', array['بنها','شبرا الخيمة','قليوب','القناطر الخيرية','الخانكة','كفر شكر','طوخ','قها','شبين القناطر','الخصوص','العبور']::text[]),
  ('sharqia', array['الزقازيق','بلبيس','منيا القمح','فاقوس','أبو كبير','الحسينية','ديرب نجم','ههيا','أبو حماد','الإبراهيمية','كفر صقر','أولاد صقر','مشتول السوق','الصالحية الجديدة']::text[]),
  ('dakahlia', array['المنصورة','طلخا','ميت غمر','دكرنس','أجا','السنبلاوين','منية النصر','بلقاس','شربين','نبروه','الجمالية','تمي الأمديد','بني عبيد','ميت سلسيل','المطرية']::text[]),
  ('gharbia', array['طنطا','المحلة الكبرى','كفر الزيات','زفتى','سمنود','قطور','بسيون','السنطة']::text[]),
  ('monufia', array['شبين الكوم','منوف','السادات','أشمون','قويسنا','تلا','بركة السبع','الباجور','الشهداء','سرس الليان']::text[]),
  ('beheira', array['دمنهور','كفر الدوار','رشيد','إدكو','أبو حمص','أبو المطامير','الدلنجات','المحمودية','حوش عيسى','شبراخيت','إيتاي البارود','كوم حمادة','بدر','وادي النطرون']::text[]),
  ('kafr_el_sheikh', array['كفر الشيخ','دسوق','فوه','مطوبس','بلطيم','الحامول','بيلا','سيدي سالم','قلين','الرياض','سيدي غازي','برج البرلس']::text[]),
  ('damietta', array['دمياط','دمياط الجديدة','فارسكور','الزرقا','كفر سعد','كفر البطيخ','رأس البر','عزبة البرج']::text[]),
  ('port_said', array['بورفؤاد','حي الشرق','حي العرب','حي المناخ','حي الضواحي','حي الزهور','حي الجنوب','حي الغرب']::text[]),
  ('ismailia', array['الإسماعيلية','فايد','القنطرة شرق','القنطرة غرب','التل الكبير','أبو صوير','القصاصين الجديدة']::text[]),
  ('suez', array['حي السويس','الأربعين','عتاقة','فيصل','الجناين']::text[]),
  ('north_sinai', array['العريش','بئر العبد','الشيخ زويد','رفح','الحسنة','نخل']::text[]),
  ('south_sinai', array['الطور','شرم الشيخ','دهب','نويبع','طابا','سانت كاترين','أبو رديس','أبو زنيمة','رأس سدر']::text[]),
  ('new_valley', array['الخارجة','الداخلة','الفرافرة','باريس','بلاط']::text[]),
  ('matrouh', array['مرسى مطروح','الحمام','العلمين','الضبعة','سيدي براني','النجيلة','السلوم','سيوة']::text[]),
  ('fayoum', array['الفيوم','سنورس','إطسا','طامية','أبشواي','يوسف الصديق']::text[]),
  ('beni_suef', array['بني سويف','الواسطى','ناصر','إهناسيا','ببا','سمسطا','الفشن']::text[]),
  ('minya', array['مغاغة','بني مزار','مطاي','سمالوط','المنيا','أبو قرقاص','ملوي','دير مواس','العدوة']::text[]),
  ('assiut', array['أسيوط','ديروط','القوصية','منفلوط','أبنوب','الفتح','ساحل سليم','البداري','صدفا','الغنايم','أبو تيج']::text[]),
  ('sohag', array['سوهاج','أخميم','ساقلته','المراغة','طهطا','طما','جرجا','البلينا','المنشأة','دار السلام']::text[]),
  ('qena', array['قنا','نجع حمادي','دشنا','أبو تشت','فرشوط','قفط','قوص','نقادة','الوقف']::text[]),
  ('luxor', array['الأقصر','القرنة','الزينية','البياضية','الطود','أرمنت','إسنا']::text[]),
  ('aswan', array['أسوان','دراو','كوم أمبو','نصر النوبة','إدفو','أبو سمبل']::text[]),
  ('red_sea', array['الغردقة','رأس غارب','سفاجا','القصير','مرسى علم','الشلاتين','حلايب']::text[])
), expanded as (
  select s.governorate_id, u.name_ar, u.ordinality::integer as sort_order
  from source s cross join lateral unnest(s.names) with ordinality as u(name_ar, ordinality)
)
insert into public.dughry_service_areas (governorate_id, canonical_name_ar, area_type, sort_order)
select governorate_id, name_ar, 'area', sort_order from expanded
on conflict (governorate_id, canonical_name_ar) do nothing;

-- Preserve the current rollout. Cairo/Giza defaults are open; Minya default
-- is closed and only El Adwa receives an explicit open area override.
insert into public.dughry_coverage_settings (governorate_id, service_area_id, is_open, reason, updated_by)
select g.id, null, (g.id in ('cairo','giza')), 
       case when g.id in ('cairo','giza') then 'الافتتاح الأولي' else 'قريباً' end,
       null
from public.dughry_governorates g
on conflict do nothing;

insert into public.dughry_coverage_settings (governorate_id, service_area_id, is_open, reason, updated_by)
select a.governorate_id, a.id, true, 'مركز العدوة متاح حالياً', null
from public.dughry_service_areas a
where a.governorate_id='minya' and a.canonical_name_ar='العدوة'
on conflict do nothing;

alter table public.dughry_governorates enable row level security;
alter table public.dughry_service_areas enable row level security;
alter table public.dughry_coverage_settings enable row level security;
alter table public.dughry_coverage_audit enable row level security;

grant select on public.dughry_governorates, public.dughry_service_areas, public.dughry_coverage_settings to anon, authenticated;
grant select, insert, update on public.dughry_coverage_settings to authenticated;
grant select, insert on public.dughry_coverage_audit to authenticated;
grant usage, select on sequence public.dughry_coverage_audit_id_seq to authenticated;

drop policy if exists dughry_geo_public_read on public.dughry_governorates;
create policy dughry_geo_public_read on public.dughry_governorates
for select to anon, authenticated using (is_active);

drop policy if exists dughry_areas_public_read on public.dughry_service_areas;
create policy dughry_areas_public_read on public.dughry_service_areas
for select to anon, authenticated using (
  is_active and exists (
    select 1 from public.dughry_governorates g
    where g.id = governorate_id and g.is_active
  )
);

drop policy if exists dughry_coverage_public_read on public.dughry_coverage_settings;
create policy dughry_coverage_public_read on public.dughry_coverage_settings
for select to anon, authenticated using (true);

-- Owner-admin authorization is an explicit AND in the permissive write policy.
-- Do not copy the separately observed RESTRICTIVE guard without reviewing its
-- interaction with the authenticated role and public-read policies.
drop policy if exists dughry_coverage_admin_manage on public.dughry_coverage_settings;
create policy dughry_coverage_admin_manage on public.dughry_coverage_settings
for all to authenticated
using (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false)
  and coalesce(public.is_dughry_owner_admin(), false)
)
with check (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false)
  and coalesce(public.is_dughry_owner_admin(), false)
);

drop policy if exists dughry_coverage_audit_admin_read on public.dughry_coverage_audit;
create policy dughry_coverage_audit_admin_read on public.dughry_coverage_audit
for select to authenticated
using (
  coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false)
  and coalesce(public.is_dughry_owner_admin(), false)
);

drop policy if exists dughry_coverage_audit_admin_insert on public.dughry_coverage_audit;
create policy dughry_coverage_audit_admin_insert on public.dughry_coverage_audit
for insert to authenticated
with check (
  actor_user_id = auth.uid()
  and coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false)
  and coalesce(public.is_dughry_owner_admin(), false)
);

create or replace function public.dughry_set_coverage(
  p_governorate_id text,
  p_is_open boolean,
  p_service_area_id uuid default null,
  p_reason text default null
)
returns jsonb
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
declare
  v_actor uuid := auth.uid();
  v_previous boolean;
  v_area_governorate text;
  v_rule_id uuid;
begin
  if v_actor is null
     or coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false) is not true
     or coalesce(public.is_dughry_owner_admin(), false) is not true then
    raise exception 'غير مصرح بتعديل التغطية' using errcode = '42501';
  end if;

  if p_governorate_id is null or p_is_open is null then
    raise exception 'بيانات التغطية غير مكتملة' using errcode = '22023';
  end if;

  perform 1 from public.dughry_governorates
   where id = p_governorate_id and is_active
   for share;
  if not found then
    raise exception 'المحافظة غير موجودة أو غير مفعلة' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(
    p_governorate_id || ':' || coalesce(p_service_area_id::text, 'governorate'), 0
  ));

  if p_service_area_id is not null then
    select governorate_id into v_area_governorate
    from public.dughry_service_areas
    where id = p_service_area_id and is_active;
    if not found or v_area_governorate <> p_governorate_id then
      raise exception 'المنطقة لا تتبع المحافظة المحددة أو غير مفعلة' using errcode = '22023';
    end if;

    select is_open into v_previous
    from public.dughry_coverage_settings
    where service_area_id = p_service_area_id;

    insert into public.dughry_coverage_settings
      (governorate_id, service_area_id, is_open, reason, updated_by, updated_at)
    values
      (p_governorate_id, p_service_area_id, p_is_open, nullif(btrim(p_reason), ''), v_actor, now())
    on conflict (service_area_id) where service_area_id is not null
    do update set is_open = excluded.is_open,
                  reason = excluded.reason,
                  updated_by = excluded.updated_by,
                  updated_at = now()
    returning id into v_rule_id;
  else
    select is_open into v_previous
    from public.dughry_coverage_settings
    where governorate_id = p_governorate_id and service_area_id is null;

    insert into public.dughry_coverage_settings
      (governorate_id, service_area_id, is_open, reason, updated_by, updated_at)
    values
      (p_governorate_id, null, p_is_open, nullif(btrim(p_reason), ''), v_actor, now())
    on conflict (governorate_id) where service_area_id is null
    do update set is_open = excluded.is_open,
                  reason = excluded.reason,
                  updated_by = excluded.updated_by,
                  updated_at = now()
    returning id into v_rule_id;
  end if;

  insert into public.dughry_coverage_audit
    (governorate_id, service_area_id, previous_is_open, new_is_open, reason, actor_user_id)
  values
    (p_governorate_id, p_service_area_id, v_previous, p_is_open, nullif(btrim(p_reason), ''), v_actor);

  return jsonb_build_object(
    'rule_id', v_rule_id,
    'governorate_id', p_governorate_id,
    'service_area_id', p_service_area_id,
    'previous_is_open', v_previous,
    'is_open', p_is_open,
    'updated_at', now()
  );
end;
$$;

revoke all on function public.dughry_set_coverage(text, boolean, uuid, text) from public, anon;
grant execute on function public.dughry_set_coverage(text, boolean, uuid, text) to authenticated;

commit;
