-- Preserve the exact agreement text accepted by each general service provider.
-- This is additive and does not alter transport-provider registration or transport workflows.
alter table public.registration_requests
  add column if not exists contract_text text;

-- Backfill the only agreement version currently shipped by the app.
update public.registration_requests
   set contract_text = 'التسجيل في دوجري مجاني حالياً، والعمولة الحالية 0%. أي رسوم أو نسب مستقبلية يجب توضيحها في اتفاقية جديدة والحصول على موافقتك قبل تطبيقها.'
 where accepted_contract = true
   and contract_version = 'DEMO-1.0'
   and nullif(btrim(contract_text), '') is null
   and coalesce(provider_type, '') <> 'transportProvider';
