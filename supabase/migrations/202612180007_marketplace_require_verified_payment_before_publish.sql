create or replace function public.marketplace_require_verified_listing_payment()
returns trigger language plpgsql set search_path=public as $$
begin
 if new.status='approved' and (
   nullif(trim(coalesce(new.payment_proof_path,'')),'') is null
   or new.payment_status <> 'verified'
 ) then
   raise exception 'لا يمكن نشر الإعلان قبل مراجعة إثبات دفع الرسوم';
 end if;
 return new;
end; $$;
drop trigger if exists marketplace_require_verified_payment_before_publish on public.market_listings;
create trigger marketplace_require_verified_payment_before_publish
before insert or update of status,payment_status,payment_proof_path on public.market_listings
for each row execute function public.marketplace_require_verified_listing_payment();