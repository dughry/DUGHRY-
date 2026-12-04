# DUGHRY Build 406 — final provider browsing performance pass

## Scope
- Do not download the entire provider catalogue during dashboard startup.
- Do not download the entire public provider directory during dashboard/home startup.
- Load approved provider cards only for the selected category and governorate.
- Keep provider product/service loading deferred until the customer opens a provider page.
- Keep category browsing independent from the full catalogue cache.

## Customer-facing behavior
- Dashboard opens without waiting for bulk provider/catalogue downloads.
- Opening a category requests up to 100 active providers matching that category and governorate.
- The selected center/area is filtered locally from that smaller result set.
- Changing governorate reloads only that category's providers.
- Provider products/services continue to load only after opening the provider.

## Explicitly unchanged
- Customer cart, checkout, payment, order creation/status, merchant handover and customer receipt lifecycle.
- Supabase schema, data, policies and migrations.
- Provider approval and account roles.
- Protected Build 403 and Build 402 branches.
- Build 377 baseline branch: feature/phase1-location-demo-data-377.

## Validation required
- Flutter format, static analysis and automated tests in CI.
- Install and physically test on the user's Android device:
  1. Open app and navigate to Restaurants.
  2. Scroll from first row to all remaining provider cards.
  3. Open a provider and load its menu/products.
  4. Return and repeat navigation several times.
  5. Verify cart, checkout, payment and receipt lifecycle.
- This is a targeted performance reduction, not proof of a crash fix until physical-device testing succeeds.
