-- Aggregate each provider's statement once per day and Saturday-Friday week,
-- regardless of whether the commission rate changed between orders.
begin;
create or replace view public.provider_financial_daily_reports
with (security_invoker = true)
as
select provider_id, provider_name, provider_role,
  timezone('Africa/Cairo', completed_at)::date as report_date,
  null::numeric(5,2) as dughry_rate,
  count(*)::integer as completed_services,
  sum(service_value)::numeric(12,2) as service_value_total,
  sum(dughry_amount)::numeric(12,2) as dughry_amount_total
from public.provider_financial_ledger
group by provider_id, provider_name, provider_role,
  timezone('Africa/Cairo', completed_at)::date;

create or replace view public.provider_financial_weekly_reports
with (security_invoker = true)
as
select provider_id, provider_name, provider_role,
  (date_trunc('week', timezone('Africa/Cairo', completed_at) - interval '5 days')
    + interval '5 days')::date as week_start,
  null::numeric(5,2) as dughry_rate,
  count(*)::integer as completed_services,
  sum(service_value)::numeric(12,2) as service_value_total,
  sum(dughry_amount)::numeric(12,2) as dughry_amount_total
from public.provider_financial_ledger
group by provider_id, provider_name, provider_role,
  (date_trunc('week', timezone('Africa/Cairo', completed_at) - interval '5 days')
    + interval '5 days')::date;

comment on view public.provider_financial_daily_reports is
  'One row per provider per Cairo calendar day, aggregating all commission rates.';
comment on view public.provider_financial_weekly_reports is
  'One row per provider per Saturday-Friday Cairo business week, aggregating all commission rates.';
commit;