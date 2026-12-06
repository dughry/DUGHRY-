# DUGHRY — Transport Admin & Driver Settlement
Baseline: Build 657
Base commit: 25fa53b5a46ff04612024b5d3e30b106e7160069
Work branch: feature/transport-admin-settlement-build657

## Core separation
- Customer experience remains exactly as it is. Customer booking, ride status, fare display, map, and checkout do not show or depend on DUGHRY driver commission.
- Commission/accounting is a private financial relationship between DUGHRY administration and the driver only.
- After a driver completes a ride ("تم إنهاء الرحلة"), the ride is added to the driver's private commission statement and the admin's matching statement.
- No commission, DUGHRY share, driver remittance balance, or payment prompt is shown to the passenger.
- Keep this feature separate from commerce order finance and customer payment flows.

## Driver commission statement
- Each completed ride appears as a separate line, including ride number, passenger name, actual fare collected by driver, agreed DUGHRY rate, and DUGHRY amount due.
- Example: passenger paid driver 100 EGP, agreed rate is 5%, DUGHRY due is 5 EGP.
- The driver sees today's ride list, daily total due, previous unpaid balance (if any), and weekly summary.
- Rate is individual per driver. Default is 0%. A new rate requires prior notice and the driver's agreement; store the agreed rate, agreed_at, and effective_at.
- Snapshot the applicable rate when the ride is assigned, and calculate the amount once the ride completes. Never rewrite completed rides or closed periods.
- Only completed rides accrue commission. Cancelled, expired, or incomplete rides accrue zero.

## Daily payment workflow
- Daily statement groups completed rides by completion timestamp in Africa/Cairo local time.
- At end of day, calculate gross fares collected by driver, DUGHRY commission due, amounts already remitted, and outstanding balance.
- Driver can tap "تم الدفع" and submit amount, channel (InstaPay, Etisalat Cash, Vodafone Cash, other), timestamp, and optional transfer reference/proof.
- This creates a payment-pending record; it does NOT mark money as received automatically.
- Admin sees the same statement and can confirm receipt, partially confirm, or reject a payment with a reason. The system records who confirmed and when.
- A new daily collection period is opened for the driver only after admin confirms the due amount is settled (or records an approved partial-payment arrangement). Unpaid balances carry forward and remain visible.
- Daily close creates an immutable snapshot; retrying close must not duplicate totals.

## Driver access restriction — scoped carefully
- If a driver does not settle an amount due, admin may suspend that person's driver/transport privileges until the balance is paid and confirmed.
- Restriction applies only to driver operations (accepting/receiving new ride offers and starting new driver work). It must not block the same person's customer account, browsing, purchases, or ordinary app access.
- This is especially important when one login has both a customer profile and a driver provider profile (e.g. Yusuf). Never lock the shared auth account or customer role because of a driver debt.
- Admin can reinstate driver privileges after confirming payment.
- Display the outstanding amount and reason clearly to the driver. Preserve read-only access to the driver's statements and payment submission screen while restricted.

## Weekly close and archive
- Weekly period is Saturday 00:00 through Friday 23:59 Africa/Cairo.
- Weekly summary reconciles daily ride entries and payments; each ride is counted once only.
- Weekly close is an immutable snapshot per driver. Closing a week does not itself mark it paid.
- Show weekly gross fares, commission due, payments confirmed, and remaining balance.
- Keep daily and weekly statements searchable by date, driver, and ride. Monthly reporting may aggregate closed weekly/daily data.
- Corrections require a separately audited adjustment; never edit original closed statements.

## Admin sections
1. الرحلات: passenger, driver, pickup, destination, agreed fare, start/end timestamps, and state (in progress/completed/cancelled).
2. السائقون: active transport providers, each driver's agreed commission rate, effective date, rate-change history, amount due, and driver-only restriction status.
3. الحساب اليومي: matching per-driver ride lines and daily totals.
4. الحساب الأسبوعي: weekly summary and close status.
5. التسويات: payment submissions, confirmations, partial payments, rejected payments, and outstanding balances.
6. الأرشيف: search closed periods by date, driver, and ride.
7. التقارير: daily, weekly, and monthly summaries.

## Automatic calculation
- "الخصم التلقائي" is an automatic allocation in the private driver/admin ledger after ride completion: commission = round(actual_agreed_fare * rate / 100, 2); driver_net = actual_agreed_fare - commission.
- It is not a passenger charge, card debit, or automatic transfer. The driver collects the fare from the passenger as normal, then remits DUGHRY's due separately.
- Example: fare 100 EGP at 5% => DUGHRY due 5 EGP; driver keeps 95 EGP before any other costs.

## Additive isolated data design
- Add transport-only commission-rate history with provider ID, rate, effective_at, agreed_at, and admin actor.
- Add immutable ride-accounting rows keyed uniquely by ride ID, with passenger/driver snapshots, fare, rate, commission, driver net, completion timestamp, and accounting state.
- Add daily/weekly close headers and per-driver close lines, with unique period/provider keys.
- Add driver payment submissions/remittance records, admin confirmation actor/time, channel, reference, amount, and status.
- Add driver-only financial restriction state/history. Enforce it in transport-driver eligibility/offer RPCs only; never disable the shared auth user or customer capabilities.
- Use narrowly scoped admin-only read/write policies and server-side atomic RPCs. No broad client-side direct writes.
- Use database-side idempotency/unique constraints so duplicate completion events cannot create duplicate commission.
- Do not apply migrations to production as part of implementation without explicit review and approval.

## Delivery and verification
- Implement as a standalone admin panel file, a standalone driver statement panel, and separate additive SQL migration(s) on this branch.
- Add a dedicated admin navigation tile and driver-only statement entry point. Avoid refactoring existing ride/customer flows.
- Test customer screens remain unchanged and never show commission; driver and admin statements match; rate snapshot and effective date; 0% default; duplicate completion; cancelled rides; daily/weekly close idempotency; payment pending/confirmation/partial payment; outstanding balance carry-forward; driver-only suspension; and customer access remains available for a dual-role account.
- Use Yusuf's active transport-provider record only as a read-only UI example. Do not alter his profile or existing test rides and do not book or complete test rides against production.
- Run Dart format, Flutter analyze, tests, SQL review/advisors, and release APK build before asking the user to test.
- Do not merge the branch or apply production SQL until the user approves the reviewed build and migration.
