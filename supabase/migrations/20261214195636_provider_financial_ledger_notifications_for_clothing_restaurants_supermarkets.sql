-- Notify the owning provider when a completed order is recorded in the financial ledger.
-- The existing in_app_notifications insert trigger dispatches realtime/push delivery.
create or replace function private.notify_provider_financial_ledger_entry()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user_id uuid;
  v_category text;
  v_department text;
begin
  select r.user_id, d.category_key
    into v_user_id, v_category
  from public.registration_requests r
  left join public.provider_directory d on d.provider_id = r.id
  where r.id = new.provider_id
    and r.role = 'merchant'
    and r.status = 'active'
  limit 1;

  if v_user_id is null or v_category not in ('clothing', 'restaurants', 'supermarkets') then
    return new;
  end if;

  v_department := case v_category
    when 'clothing' then 'الملابس'
    when 'restaurants' then 'المطاعم'
    when 'supermarkets' then 'السوبر ماركت'
    else 'النشاط'
  end;

  insert into public.in_app_notifications (
    event_type, title, body, entity_table, entity_id,
    audience, recipient_user_id, metadata
  ) values (
    'provider_financial_ledger_entry',
    'تم تحديث كشف حساب نشاطك',
    'تم تسجيل أوردر مكتمل في ' || v_department ||
      ' بقيمة ' || coalesce(new.service_value, 0)::text ||
      ' ج.م، وعمولة دوجري ' || coalesce(new.dughry_amount, 0)::text || ' ج.م.',
    'provider_financial_ledger',
    new.order_id,
    'user',
    v_user_id,
    jsonb_build_object(
      'order_id', new.order_id,
      'department', v_category,
      'service_value', new.service_value,
      'dughry_rate', new.dughry_rate,
      'dughry_amount', new.dughry_amount,
      'completed_at', new.completed_at
    )
  );

  return new;
end;
$function$;

drop trigger if exists provider_financial_ledger_notify_provider on public.provider_financial_ledger;
create trigger provider_financial_ledger_notify_provider
after insert on public.provider_financial_ledger
for each row execute function private.notify_provider_financial_ledger_entry();
