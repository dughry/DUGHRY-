-- Clothing-only financial period closing.
-- This is intentionally separate from the global provider closing RPC so a
-- clothing department close can never close restaurants, transport, or other departments.
create or replace function public.close_clothing_financial_period(
  p_period_type text,
  p_period_start date
)
returns integer
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_period_end date;
  v_inserted integer := 0;
begin
  if auth.uid() is null
     or not coalesce((select public.is_dughry_owner_admin()), false) then
    raise exception 'غير مصرح بإقفال حسابات الملابس المالية'
      using errcode = '42501';
  end if;

  if p_period_start is null or p_period_type not in ('daily', 'weekly') then
    raise exception 'نوع أو تاريخ الإقفال غير صحيح'
      using errcode = '22023';
  end if;

  if p_period_type = 'daily' then
    v_period_end := p_period_start;
  else
    if extract(dow from p_period_start) <> 6 then
      raise exception 'بداية الأسبوع المالي يجب أن تكون يوم السبت'
        using errcode = '22023';
    end if;
    v_period_end := p_period_start + 6;
  end if;

  insert into public.provider_financial_closings (
    period_type, period_start, period_end,
    provider_id, provider_name, provider_role,
    completed_orders, service_value_total, dughry_commission_total,
    confirmed_paid_orders, confirmed_paid_service_value_total,
    confirmed_paid_dughry_commission_total,
    unpaid_orders, unpaid_service_value_total, unpaid_dughry_commission_total,
    failed_payment_orders, failed_service_value_total, failed_dughry_commission_total,
    closed_by
  )
  select
    p_period_type, p_period_start, v_period_end,
    l.provider_id, l.provider_name, l.provider_role,
    count(*)::integer,
    coalesce(sum(l.service_value), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'confirmed')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'confirmed'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'confirmed'), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'unpaid')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'unpaid'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'unpaid'), 0)::numeric(12,2),
    count(*) filter (where o.payment_status = 'failed')::integer,
    coalesce(sum(l.service_value) filter (where o.payment_status = 'failed'), 0)::numeric(12,2),
    coalesce(sum(l.dughry_amount) filter (where o.payment_status = 'failed'), 0)::numeric(12,2),
    (select auth.uid())
  from public.provider_financial_ledger l
  join public.customer_orders o on o.order_id = l.order_id
  join public.registration_requests r on r.id = l.provider_id
  left join public.provider_directory d on d.provider_id = l.provider_id
  where (
      coalesce(r.provider_type, '') = 'clothingShopOwner'
      or d.category_key = 'clothing'
    )
    and (timezone('Africa/Cairo', l.completed_at))::date
      between p_period_start and v_period_end
  group by l.provider_id, l.provider_name, l.provider_role
  on conflict (provider_id, period_type, period_start) do nothing;

  get diagnostics v_inserted = row_count;
  return v_inserted;
end;
$function$;

revoke all on function public.close_clothing_financial_period(text, date)
  from public, anon;
grant execute on function public.close_clothing_financial_period(text, date)
  to authenticated;
