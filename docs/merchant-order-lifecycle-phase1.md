# DUGHRY — Merchant order lifecycle (starting from Build 294)

## Protected baseline
- Approved APK baseline: Build 294 (successful run).
- Baseline commit: `d120bffcefe78b4a3dadabaf092d5fb0adf3e235`.
- Work branch: `feature/merchant-order-lifecycle-from-294`.
- Do not merge this branch or replace the baseline APK until the workflow succeeds and real multi-account tests pass.

## Product rules
- Customer experience remains free; no SMS/OTP or paid notification provider is introduced.
- A cart containing products from multiple providers must be split into one provider-owned order per provider.
- Each provider sees only their own orders and receives a durable in-app notification for each newly assigned order.
- Customers see all their own resulting orders; admins see all orders and the event history.
- Merchant workflow: new order -> accept/reject -> preparing -> ready for pickup or out for delivery -> delivered.
- Do not calculate or expose a customer commission. Commission/settlement remains a later separate phase.
- Do not delete existing test data.

## Completed backend groundwork
1. Added `public.provider_catalog_items` for merchant-owned products/services, with provider ownership, moderation status, category, price, unit label, and optional image URL.
2. Added RLS policies: public can read only active items belonging to active merchants; providers can create pending items and manage only their own pending/rejected items; admins can moderate.
3. Extended in-app notification event types with `merchant_new_order` and `order_status_update`.
4. Added a database trigger that creates a persistent user-audience notification for the assigned active merchant when an order is assigned to them.
5. Added provider-only SELECT policies for orders, order items, and order events assigned to that provider.

## Still required before Build/APK acceptance
- Wire the app's public catalogue to `provider_catalog_items`; do not treat unowned sample catalogue entries as real merchant inventory.
- Include provider IDs in cart entries and validate ownership/activity at checkout.
- Replace the single-order checkout path with a secure server RPC that splits a mixed-provider cart into provider-specific orders and returns every created order.
- Verify the trigger fires exactly once per new provider order and each notification is visible only to its recipient.
- Add provider inbox/realtime notification UI and merchant incoming-order queue.
- Add secure provider actions for accept/reject, preparation, ready, delivery, and payment confirmations; preserve event history.
- Add automated tests for two merchants and one customer, including mixed-provider cart isolation.
- Run format, analyze, tests, release APK build, then verify/download the artifact. No APK is accepted before all of these pass.

## Current verification
- Supabase catalog table and policies exist.
- Merchant notification trigger and private trigger function exist.
- Provider order-read policies exist.
- Existing in-app notification row count remained 40; no old orders or test data were deleted.
- Flutter application code has not yet been wired to the new catalog/checkout/inbox schema; no new APK has been built.
