create or replace function private.snapshot_provider_commission_rate()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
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