create or replace function public.guard_transport_catalog_item_changes()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $function$
declare
  v_provider_id text;
  v_is_transport boolean := false;
  v_is_admin boolean := false;
begin
  v_is_admin := coalesce(auth.jwt()->'app_metadata'->>'role', '') = 'admin';
  if v_is_admin then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;

  if tg_op = 'DELETE' then
    v_provider_id := old.provider_id;
  else
    v_provider_id := new.provider_id;
  end if;

  select exists (
    select 1 from public.registration_requests r
    where r.id = v_provider_id
      and r.provider_type = 'transportProvider'
      and r.role = 'merchant'
  ) into v_is_transport;

  if not v_is_transport then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;

  if tg_op = 'DELETE' then
    raise exception 'لا يمكن لمقدم خدمة النقل حذف تسعيرته من الحساب. تواصل مع الإدارة عند الحاجة.';
  elsif tg_op = 'INSERT' then
    if new.category_key is distinct from 'transport'
       or new.status is distinct from 'active'
       or new.image_url is not null
       or new.name not in ('خدمة نقل', 'تسعيرة النقل')
       or new.price is null or new.price <= 0
       or new.unit_label not like 'لكل مشوار%'
       or new.description not like 'المسافة المتاحة:%' then
      raise exception 'مقدم خدمة النقل يمكنه إنشاء تسعيرة نقل واحدة فقط.';
    end if;

    if exists (select 1 from public.provider_catalog_items i where i.provider_id = new.provider_id) then
      raise exception 'توجد تسعيرة أو خدمة مسجلة لهذا الحساب بالفعل.';
    end if;
    return new;
  elsif tg_op = 'UPDATE' then
    if new.provider_id is distinct from old.provider_id
       or new.name is distinct from old.name
       or new.category_key is distinct from old.category_key
       or new.status is distinct from old.status
       or new.image_url is distinct from old.image_url then
      raise exception 'بيانات النشاط الأساسية لا تتغير من لوحة التسعير؛ يلزم اعتماد الإدارة.';
    end if;

    if new.price is null or new.price <= 0
       or new.unit_label not like 'لكل مشوار%'
       or new.description not like 'المسافة المتاحة:%' then
      raise exception 'المسموح تعديله هو سعر المشوار والمسافة المتاحة فقط.';
    end if;
    return new;
  end if;
  return new;
end;
$function$;

drop trigger if exists guard_transport_catalog_item_changes on public.provider_catalog_items;
create trigger guard_transport_catalog_item_changes
before insert or update or delete on public.provider_catalog_items
for each row execute function public.guard_transport_catalog_item_changes();
