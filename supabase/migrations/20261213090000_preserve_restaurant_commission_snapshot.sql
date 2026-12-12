-- Preserve the restaurant-wide commission snapshot written by
-- private.create_customer_orders_for_providers().
-- The generic provider commission trigger must not overwrite it with the
-- provider-specific rate used for non-restaurant merchants.

create or replace function private.snapshot_provider_commission_rate()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_rate numeric(5,2);
begin
  if new.assigned_provider_id is null then
    return new;
  end if;

  -- Restaurant orders use the single global restaurant_commission_settings
  -- rate. The order-creation RPC has already placed that snapshot on NEW.
  if exists (
    select 1
    from public.provider_directory d
    where d.provider_id = new.assigned_provider_id
      and d.category_key = 'restaurants'
  ) then
    return new;
  end if;

  if tg_op = 'INSERT'
     or old.assigned_provider_id is distinct from new.assigned_provider_id then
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
