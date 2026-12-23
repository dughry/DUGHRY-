-- Restore the exact versioned agreement text for accepted non-transport legacy merchants.
-- Transport records are intentionally excluded from this migration.
update public.registration_requests
set accepted_contract_text =
  'التسجيل في دوجري مجاني حالياً، والعمولة الحالية 0%. أي رسوم أو نسب مستقبلية يجب توضيحها في اتفاقية جديدة والحصول على موافقتك قبل تطبيقها.'
where accepted_contract = true
  and accepted_at is not null
  and contract_version = 'DEMO-1.0'
  and provider_type in ('merchant', 'supermarketOwner')
  and coalesce(btrim(accepted_contract_text), '') = '';
