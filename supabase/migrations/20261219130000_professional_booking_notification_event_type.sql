-- Allow category-specific in-app notifications for professional booking updates.
ALTER TABLE public.in_app_notifications
  DROP CONSTRAINT IF EXISTS in_app_notifications_event_type_check;

ALTER TABLE public.in_app_notifications
  ADD CONSTRAINT in_app_notifications_event_type_check
  CHECK (event_type = ANY (ARRAY[
    'provider_registration'::text,
    'market_listing_pending'::text,
    'order_pending'::text,
    'merchant_new_order'::text,
    'order_status_update'::text,
    'customer_receipt_confirmation'::text,
    'customer_payment_confirmation'::text,
    'merchant_collection_confirmation'::text,
    'provider_financial_ledger_entry'::text,
    'transport_ride_created'::text,
    'transport_driver_offer'::text,
    'transport_driver_selected'::text,
    'transport_ride_status'::text,
    'professional_booking_update'::text
  ]));
