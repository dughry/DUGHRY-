alter table public.in_app_notifications
  drop constraint if exists in_app_notifications_event_type_check;

alter table public.in_app_notifications
  add constraint in_app_notifications_event_type_check
  check (event_type = any (array[
    'provider_registration',
    'market_listing_pending',
    'order_pending',
    'merchant_new_order',
    'order_status_update',
    'customer_receipt_confirmation',
    'customer_payment_confirmation',
    'merchant_collection_confirmation',
    'provider_financial_ledger_entry',
    'transport_ride_created',
    'transport_driver_offer',
    'transport_driver_selected',
    'transport_ride_status'
  ]::text[]));
