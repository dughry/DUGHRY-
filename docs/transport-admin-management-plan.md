# DUGHRY — Transport Admin & Driver Settlement
Baseline: Build 657
Base commit: 25fa53b5a46ff04612024b5d3e30b106e7160069
Work branch: feature/transport-admin-settlement-build657

## Scope and safety
- Add a separate admin area: "إدارة النقل والمواصلات".
- Do not change customer ride booking, driver ride screens, map, GPS updates, navigation, customer/provider registration, or commerce order finance.
- Keep all transport accounting isolated from customer_orders and provider_financial_ledger.
- Do not apply any migration to production as part of this branch.
- Existing historical/test rides are not charged retroactively. Accounting begins only for eligible rides after the transport finance feature is enabled.
- Keep Build 657 unchanged; all work stays on this branch until review and user testing.

## Admin sections
1. الرحلات: passenger, driver, pickup, destination, agreed fare, start/end timestamps, and state (in progress/completed/cancelled).
2. السائقون: active transport providers, each driver's agreed commission rate, effective date, and rate-change history.
3. الحساب اليومي: completed rides, gross agreed fares, DUGHRY commission, driver net, paid/unpaid totals.
4. الحساب الأسبوعي: same totals grouped by Saturday–Friday in Africa/Cairo time.
5. التسويات: record manual remittance confirmation (InstaPay, Etisalat Cash, Vodafone Cash, or other), timestamp, amount, and optional transaction reference.
6. الأرشيف: search closed periods by date, driver, and ride.
7. التقارير: daily, weekly, and monthly summaries.

## Commission rules
- Default rate for transport drivers is 0%.
- Each driver has an individually agreed rate; changing it requires prior notice and driver agreement.
- A rate change is effective only for rides assigned after its effective timestamp; never rewrite old rides or closed periods.
- At driver assignment, snapshot the agreed rate onto that ride. At ride completion, calculate commission from the actual agreed fare:
  commission = round(agreed_fare * rate / 100, 2)
  driver_net = agreed_fare - commission
- Only completed rides accrue commission. Cancelled, expired, or incomplete rides accrue zero.
- Example: fare 200 EGP at 5% => DUGHRY 10 EGP, driver net 190 EGP.
- "Automatic deduction" means the app automatically allocates the DUGHRY share in the ride ledger and shows the driver's net. It does not move cash or debit a wallet: passenger and driver continue settling cash directly. The driver remits DUGHRY's due separately, and admin confirms receipt.

## Daily/weekly close and settlement
- Completed rides are included by completion timestamp in Egypt local time.
- Daily period: 00:00–23:59 Africa/Cairo.
- Weekly period: Saturday 00:00 through Friday 23:59 Africa/Cairo.
- Closing creates an immutable, idempotent snapshot per driver and period. Repeating a close must not duplicate totals.
- Weekly reports reconcile the underlying daily ride entries; no ride may be counted twice.
- Closing a period does not mark it paid. Admin separately records the amount received and payment channel; outstanding balance remains visible.
- Closed periods remain searchable in the archive. Corrections require a separately audited adjustment, never editing the original closed snapshot.

## Data design (additive only)
- Add transport-only commission-rate history with provider ID, rate, effective_at, agreed_at, and admin actor.
- Add immutable ride-accounting rows keyed uniquely by ride ID, with passenger/driver snapshots, fare, rate, commission, driver net, completion timestamp, and accounting state.
- Add daily/weekly close headers and per-driver close lines, with unique period/provider keys.
- Add remittance records linked to driver and optionally a close line.
- Add narrowly scoped admin-only read/write policies and server-side atomic RPCs. No broad client-side direct writes.
- Use database-side idempotency/unique constraints so duplicate completion events cannot create duplicate commission.

## Delivery and verification
- Implement as a standalone admin panel file and a separate additive SQL migration on this branch.
- Add the dedicated admin navigation tile and panel only; do not refactor the existing ride or commerce panels.
- Test rate snapshot behavior, 0% default, individual driver rate, effective date, duplicate completion, cancelled rides, daily and weekly close idempotency, partial remittance, and archive search.
- Use Yusuf's active transport-provider record only as a read-only UI example. Do not alter his profile or existing test rides and do not book or complete test rides against production.
- Run Dart format, Flutter analyze, tests, SQL review/advisors, and release APK build before asking the user to test.
- Do not merge the branch or apply production SQL until the user approves the reviewed build and migration.
