# DUGHRY — Admin commission rates

Starting point: Build 556 (commit 6799da5126092c65c7e96fb0eb9f7b3b860866f2).
Work branch: feature/admin-provider-commission-rates.

## Admin controls
- Admin dashboard includes a dedicated "نسب دوجري" section.
- The global default starts at 0%.
- The owner admin can change the default from 0% to 100%.
- An active merchant, doctor, or technician can have an agreed provider-specific override.
- Removing an override returns that provider to the current global default.
- Rate changes apply to new orders only; every order stores its rate and calculated amount at checkout.

## Order and finance behavior
- Checkout snapshots the provider override, or global default if no override exists, into customer_orders.commission_rate and commission_amount.
- The financial ledger is captured only when payment_status becomes confirmed after both customer_paid_at and merchant_paid_at are present and the customer has confirmed receipt.
- Cash confirmation records the commission receivable; it does not transfer or automatically deduct physical cash held by the provider.

## Verification required
- Run Dart format, Flutter analyze, automated tests, and release APK build.
- Test owner-admin access to the settings screen and verify a saved default rate.
- Test a provider-specific override and reset to default.
- Verify a new order snapshots the expected rate and amount.
- Verify the ledger is not created on receipt alone or one-sided payment confirmation, and is created once both sides confirm.
- Keep Build 556 unchanged and do not merge this branch until the user tests and approves the APK.
