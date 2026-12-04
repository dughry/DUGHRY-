create or replace view public.provider_financial_account_totals
with (security_invoker = true)
as
select
  provider_id,
  (array_agg(provider_name order by completed_at desc))[1] as provider_name,
  (array_agg(provider_role order by completed_at desc))[1] as provider_role,
  count(*)::integer as completed_services,
  sum(service_value)::numeric(12,2) as service_value_total,
  sum(dughry_amount)::numeric(12,2) as dughry_amount_total,
  max(completed_at) as last_completed_at
from public.provider_financial_ledger
group by provider_id;

grant select on public.provider_financial_account_totals to authenticated;
comment on view public.provider_financial_account_totals is
  'One aggregate row per provider. Commission total is the amount owed to DUGHRY, not a provider payout.';