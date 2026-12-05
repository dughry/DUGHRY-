-- Apply agreed commission rates to every order creation path, including
-- general service orders assigned to doctors and technicians after submission.
create or replace function private.snapshot_provider_commission_rate()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_rate numeric(5,2);
begin
  if new.assigned_provider_id is null then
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

drop trigger if exists customer_order_snapshot_provider_commission on public.customer_orders;
create trigger customer_order_snapshot_provider_commission
before insert or update of assigned_provider_id on public.customer_orders
for each row
execute function private.snapshot_provider_commission_rate();
