-- Preserve financial history visibility if a provider is later suspended.
begin;

drop policy if exists provider_financial_ledger_provider_read_own
  on public.provider_financial_ledger;
create policy provider_financial_ledger_provider_read_own
  on public.provider_financial_ledger
  for select to authenticated
  using (
    exists (
      select 1
      from public.registration_requests r
      where r.id = provider_financial_ledger.provider_id
        and r.user_id = auth.uid()
        and r.role in ('merchant', 'doctor', 'technician')
    )
  );

create or replace function private.capture_provider_financial_ledger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_provider record;
begin
  if new.customer_received_at is null
     or old.customer_received_at is not null
     or new.delivery_status <> 'delivered'
     or new.assigned_provider_id is null then
    return new;
  end if;

  select
    r.id,
    r.full_name,
    coalesce(nullif(r.provider_type, ''), r.role) as provider_role
  into v_provider
  from public.registration_requests r
  where r.id = new.assigned_provider_id
    and r.role in ('merchant', 'doctor', 'technician')
  limit 1;

  if not found then
    return new;
  end if;

  insert into public.provider_financial_ledger (
    order_id, provider_id, provider_name, provider_role,
    service_summary, governorate_ar, service_value,
    dughry_rate, dughry_amount, completed_at
  ) values (
    new.order_id, v_provider.id, coalesce(v_provider.full_name, ''),
    coalesce(v_provider.provider_role, 'merchant'),
    coalesce(new.summary_text, ''), coalesce(new.governorate_ar, ''),
    new.total_amount, new.commission_rate, new.commission_amount,
    new.customer_received_at
  )
  on conflict (order_id) do nothing;

  return new;
end;
$function$;

revoke all on function private.capture_provider_financial_ledger()
  from public, anon, authenticated;

commit;