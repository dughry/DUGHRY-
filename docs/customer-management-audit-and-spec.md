# DUGHRY — Customer Management: data audit and screen specification

Status: Source implementation committed on the isolated work branch; pending Flutter CI/analyzer/tests and Android device validation
Work branch: `work/admin-console-foundation`
Baseline: `baseline/build-697-user-approved` (build 697)
Parent architecture: `docs/admin-console-foundation.md`

## Scope and protection

This work covers customer administration only.
- The completed Transport & Mobility administration is excluded.
- Do not edit transport screens, transport workflows, driver records, transport finance, transport migrations, or shared code in ways that alter transport behavior.
- Do not change customer signup, login, OTP, Google linking, cart, or checkout as part of this admin-screen design.
- No paid service, SMS, OTP, subscription, or customer fee is introduced.

## Existing customer data sources found in the current Flutter code

The following are directly referenced by the current source:

### `public.customer_profiles`
The customer cloud store reads and writes this table by `user_id`.
Fields explicitly referenced by the app:
- `user_id`
- `full_name`
- `phone`
- `governorate_ar`
- `center_ar`
- `country_ar`
- `workplace_text`
- `profile_image_path`
- `account_status`

The app checks `account_status == 'suspended'` during customer session restoration/sign-in and signs the customer out when suspended. The admin suspension control should therefore use the existing status mechanism only after the actual database constraint/allowed values and RLS policy are verified.

### `public.customer_addresses`
The customer cloud store explicitly reads:
- `id`
- `label`
- `governorate_ar`
- `center_ar`
- `address_text`
- `latitude`
- `longitude`
- `is_default`
- `created_at`
- `user_id` (used for ownership filters)

Customer addresses support create/update, default-address selection, and delete from the customer side. Admin UI should initially display addresses read-only; editing/deleting a customer's saved address is not required for the first customer-management release.

### `public.customer_orders`
The current application has cloud synchronization for customer orders and a dedicated orders screen. Orders should appear in the customer profile as a linked activity/history view, but the exact columns, relationship keys, status lifecycle, and admin read policy must be verified from the complete schema and order workflows before building that view.

### Storage bucket `customer-profiles`
Customer profile photos are uploaded to the existing `customer-profiles` bucket under a user-specific object path. Admin image display must use the existing storage policy and a safe signed-URL flow; do not make the bucket public as a shortcut.

## Important findings and limitations

1. `DughryCustomerAuthStore` is the source of truth in the app for the signed-in customer's profile and addresses.
2. `DughryPortalStore.refreshRemoteRequests()` reads `registration_requests`, which is the provider application/review path. It is not a customer directory and must not be repurposed as one.
3. `DughryPortalStore.deleteRemoteRecord()` deletes a registration request. It is not a safe customer deletion function and must not be used to delete customer accounts.
4. The app already reacts to a suspended customer profile by signing the customer out. A customer admin action can potentially reuse that status, but only after database constraints, RLS, and the exact permitted status values are inspected.
5. The checked-in migration files reviewed so far do not establish the complete DDL/RLS contract for `customer_profiles`, `customer_addresses`, or customer-order administration. Therefore no customer-table migration or write action is authorized by this audit.
6. The current code's customer authentication form still has email/password arguments in its sign-up API. This is outside the present admin-management task and is not changed here.

## Proposed Customer Management screens

### A. Customer directory
Purpose: find and open a customer record.

Initial layout:
- Search by customer name or phone.
- Filters: account status and governorate/center.
- Customer row/card: profile image, name, phone, governorate, center, account status.
- Pagination/incremental loading; do not download the entire customer table at once.
- Explicit loading, empty, and retryable error states.

Data source: `customer_profiles` only. Do not merge provider application records into this directory.

### B. Customer profile
Read-only sections:
- Basic information: name, photo, phone.
- Location: country, governorate, center, workplace text.
- Saved addresses: label, address, default marker, and map coordinates when present.
- Account status and profile creation/update metadata only if those columns are confirmed in the schema.
- Customer order history, after the order schema and safe read access are confirmed.

### C. Customer support/activity
- Customer orders linked to the order details screen.
- Complaints/support notes only if a supported server-side source already exists or is separately designed and approved.
- Do not fabricate complaint, rating, or activity records from local cache.

### D. Account actions
First release:
- View account status.
- Suspend/reactivate only through a server-validated admin operation after confirming the status enum/check constraint and RLS.
- Require a confirmation step and show the resulting server response.
- Record actor, timestamp, target customer, previous status, new status, and reason in an append-only audit record if a suitable audit mechanism exists; otherwise design that mechanism before enabling writes.

Not included in first release:
- Hard deletion of a customer/auth identity.
- Editing a customer's personal details on their behalf.
- Deleting customer addresses or order history.
- Changing order status from the customer directory.

Hard deletion is intentionally deferred because customer orders, payment/finance records, marketplace ownership, and legal/audit history may reference the customer. If account erasure is later required, design a privacy-safe deactivation/anonymization workflow with explicit dependency review; do not issue a blind delete against `auth.users` or `customer_profiles`.

## Authorization requirements

- The UI must require an authenticated owner/admin session.
- Backend RLS or narrowly scoped database functions must enforce admin read/write permissions; hiding controls in Flutter is not authorization.
- Never expose service-role credentials in the app.
- Customer list/profile queries must be paginated and limited to fields needed by the screen.
- If delegated staff are introduced, enforce assigned governorate/center scope on the backend, not only in filters.
- Preview/local admin mode must remain read-only and must never perform remote writes.

## Required schema/security verification before implementation

The next engineering pass must inspect the actual database schema and policies for:
- `customer_profiles`: primary key, constraints, status allowed values, indexes, RLS policies, admin select/update authorization.
- `customer_addresses`: foreign keys, RLS policies, and whether admin read access exists.
- `customer_orders` and related order tables: customer foreign keys, status fields, row visibility, and links to department/provider records.
- `storage.objects` policies for `customer-profiles`.
- Existing audit/event tables or admin RPCs.

If the connector cannot inspect the live Supabase schema/policies, use checked-in migrations and source as evidence but mark unresolved points as blockers; do not guess or write speculative migrations.

## Acceptance checklist for the customer-management implementation

- [ ] Directory lists actual cloud customer profiles, not provider applications or local cache.
- [ ] Search and filters operate on server data with pagination.
- [ ] Profile displays correct photo, phone, country, governorate, center, and workplace.
- [ ] Addresses are displayed with default marker and optional map coordinates.
- [ ] Order history is read-only and linked to the correct customer after relationship verification.
- [ ] Admin-only read access is enforced by the backend.
- [ ] Suspend/reactivate is enabled only after status constraints and RLS/RPC are verified.
- [ ] Every write is auditable and errors are shown without claiming success prematurely.
- [ ] Local preview cannot mutate server data.
- [ ] Customer cart/order behavior remains unchanged.
- [ ] Transport & Mobility screens, database objects, workflows, and accounting remain unchanged.
- [ ] Flutter format/analyze/tests and a regression pass complete before APK delivery.

## Next step

Perform a schema and RLS audit for the customer tables and storage policies. Then implement the directory/profile read-only screens using the verified contract. Do not add migrations or destructive actions until the audit is complete.


## Live Supabase schema and RLS audit (verified 2026-12-07)

Project status: `ACTIVE_HEALTHY`. The following checks were performed against the connected DUGHRY project using read-only schema/policy queries.

### Verified customer profile contract

`public.customer_profiles` columns:
- `user_id` UUID primary key, foreign key to `auth.users(id)` with `ON DELETE CASCADE`.
- `full_name` text, required; check constraint requires 1–160 trimmed characters.
- `phone`, `governorate_ar`, `center_ar`, `country_ar`, `workplace_text` required text fields.
- `profile_image_path` nullable text.
- `account_status` required text; database check allows exactly `active` and `suspended`.
- `created_at` and `updated_at` timestamps.

RLS policies observed:
- Admin SELECT policy checks the JWT `app_metadata.role = 'admin'`.
- Admin UPDATE policy checks the JWT `app_metadata.role = 'admin'`.
- Customer own-row SELECT/UPDATE/INSERT policies are separately present and use the customer's own `auth.uid()` plus the project's Google-authentication helper.
- An additional owner-admin guard policy exists.

Implication: the existing profile status column can support suspend/reactivate without adding a new status value. However, any new UI action must be tested using the real owner/admin session and must preserve every profile field except `account_status`.

### Verified address contract and important limitation

`public.customer_addresses` columns include:
- `id` UUID primary key; `user_id` required UUID referencing `auth.users(id)` with cascade delete.
- `label`, `governorate_ar`, `center_ar`, `address_text`.
- `latitude` and `longitude` nullable.
- `is_default`, `created_at`, `updated_at`.

RLS policies observed:
- Customer-owned address management policy restricts rows to `auth.uid()`.
- The additional `dughry_owner_admin_guard` is the only admin-related policy returned for this table; it permits the owner-admin according to the existing `is_dughry_owner_admin()` check.
- No separate general admin SELECT policy for addresses was found in the policy listing.

Implication: do not assume every admin identity can read customer addresses. The first implementation must either run under the verified owner-admin identity or leave address details unavailable with a clear permission state. Do not broaden address access in this phase.

### Verified order history contract

`public.customer_orders` has:
- `order_id` text primary key.
- `customer_user_id` nullable UUID referencing `auth.users(id)` with `ON DELETE SET NULL`.
- Customer snapshot fields `customer_full_name`, `customer_phone`, `address_text`.
- Order summary, total, timestamps, location, workflow statuses, payment statuses, and commission snapshot fields.
- Existing admin SELECT and UPDATE policies based on the admin JWT role, alongside customer-own-order and assigned-provider read policies.
- `customer_order_items` and `customer_order_events` have admin read policies in addition to customer/provider-scoped read policies.

Implication: order history can be read using `customer_user_id`, but order mutation remains outside Customer Management. Do not alter payment, commission, order status, or event records from the customer profile screen.

### Verified customer image storage access

The `customer-profiles` bucket has an admin SELECT policy based on the admin JWT role and customer-owned policies for the customer's own folder. Use the existing bucket and signed URL mechanism; no bucket visibility change is needed.

### Security note discovered during audit

The live security advisor reports that anonymous-access policy warnings exist on multiple customer tables, including profiles, addresses, cart, orders, and order events, because the app uses anonymous Supabase identities and the relevant RLS policies. This is a broader existing launch/auth design concern, not permission to weaken or rewrite those policies in this task. Keep customer data access owner-scoped and test with actual JWT roles. The advisor also reports other warnings involving existing functions; several relate to the protected Transport & Mobility workflows and are explicitly out of scope here.

## Updated implementation decision

The Customer Management first increment can be read-only:
1. Customer directory from `customer_profiles`, with server-side pagination and search/filter.
2. Customer detail from `customer_profiles`.
3. Order history from `customer_orders` filtered by `customer_user_id`, read-only.
4. Addresses shown only when the current owner-admin session is authorized by the existing address RLS policy.
5. Profile photo through the existing `customer-profiles` bucket.

A separate, minimal status-action increment may follow because the database already constrains `account_status` to `active/suspended`. It must be a targeted update to that one field, confirmed in UI, and verified by reading the updated row. No hard-delete operation is included.

No database migration has been applied. No production data has been modified. No Transport & Mobility object has been changed.


## Existing admin customer UI found in build 697

A second pass through `lib/features/dashboard.dart` found that a basic customer section already exists inside `_AdminPreviewPanel`:
- It loads `customer_profiles` from Supabase.
- It displays the total loaded count, profile photo (signed URL), name, phone, governorate, center, and active/suspended status.
- It provides a confirmation dialog to suspend or reactivate a customer by updating only `account_status`.
- It refuses to run these operations when there is no authenticated admin session.

Therefore, do not create a second customer directory or duplicate the status toggle. The next customer-management increment should extend the existing section into a proper customer profile/detail view, and then add search and pagination. Existing code currently loads the complete customer profile result without pagination and does not provide the complete profile/address/order drill-down.

## Initial gap list at the start of implementation (superseded by the later implementation notes below)

Already present:
- [x] Cloud-backed customer directory query.
- [x] Basic identity/location/status display.
- [x] Customer profile image via signed storage URL.
- [x] Suspend/reactivate confirmation and targeted status update.

Still missing or incomplete:
- [ ] Server-side search by customer name/phone.
- [ ] Server-side governorate/center and status filters.
- [ ] Pagination/incremental loading rather than loading every customer.
- [ ] Customer detail screen/dialog with all profile fields, including country and workplace.
- [ ] Customer saved-address history (subject to owner-admin RLS).
- [ ] Read-only customer order history filtered by `customer_user_id`.
- [ ] A visible permission/error state if address RLS does not authorize the current admin.
- [ ] Regression tests proving the existing customer status action and customer order flows remain unchanged.

The first code change should be additive and confined to the customer section/detail component. Do not refactor the admin shell or transport section as part of that change.


## Customer UI implementation increment (2026-12-07)

A first additive UI increment has been committed to `lib/features/dashboard.dart` on the work branch.

Implemented in source:
- Expanded the customer profile query to include country, workplace, and update timestamp.
- Reworked customer cards for clearer contrast, larger readable text, better spacing, and visible status labels.
- Added name/phone quick filtering over the currently loaded customer list.
- Added a scrollable customer detail dialog with basic profile fields, signed profile photo, saved addresses, and a read-only order history.
- Address permission failures are shown as an explicit unavailable message; no RLS policy was broadened.
- Existing suspend/reactivate operation remains the same targeted update to `account_status`.
- No customer data was written or deleted; no database migration was applied.

Still pending before this increment can be considered release-ready:
- Server-side search/filter and pagination (the quick filter in this increment is local to the loaded list).
- Flutter format, analyze, tests, emulator/device layout review, and a real admin-session check for address visibility.
- Verify the selected order-history fields against live rows and confirm the dialog remains usable on narrow Android screens.
- Regression test customer cart/order behavior and confirm Transport & Mobility remains untouched.

This is source work on the isolated branch only. It is not an APK build and is not approved as the new baseline.


## Server-side directory improvements (2026-12-07)

A follow-up source increment adds:
- Server-side search by customer name or phone (Arabic and English input supported).
- Server-side account-status filter: all, active, or suspended.
- Paginated loading in batches of 20, with an extra-row check to determine whether more results exist.
- A "load more" action that appends the next page without discarding the currently displayed results.
- Search/filter changes restart from the first page; refresh preserves the current search and status filter.

Validation boundary:
- The work branch is not included in the current `.github/workflows/flutter-checks.yml` push branch filters, and no workflow-dispatch action is available through the connected GitHub tools. Therefore no Flutter formatter, analyzer, tests, or APK build has been run for these commits.
- Do not treat the source as release-ready until it is checked on a branch/PR that triggers CI or in a real Flutter environment.
- The live Supabase schema and RLS have not been changed. The feature remains limited to the existing customer directory and detail view; Transport & Mobility remains outside the change set.


Additional safeguard in the latest customer-loader increment:
- Overlapping search/filter/page requests are sequenced so an older response cannot overwrite newer results.
- "Load more" is disabled while another customer-list request is running.
- The displayed count is explicitly labeled as the number of currently loaded customers, not the total database count.


## Customer directory resilience and narrow-screen review (2026-12-07)

A focused source review of the customer directory and detail dialog found and corrected an empty-state condition that accidentally referenced the separate governorate-area search field instead of the customer search/filter state.

Additional corrections:
- The empty-state message now reflects the customer name/phone search and account-status filter.
- A failed customer query no longer falls through to a misleading “no customers” message; the error state includes a retry action.
- Suspend/reactivate now explicitly refuses local admin-preview sessions, in addition to requiring an authenticated admin session.

Layout review from source:
- The directory is inside the existing vertically scrollable admin workspace; customer cards use a constrained row with an expanded text column and compact action icons.
- The customer detail dialog has a maximum width of 560 logical pixels, a height cap of 88% of the screen, and an independently scrollable content area, which is appropriate for narrow phone screens in principle.
- This is a source-level review only. No emulator/device screenshot, Flutter format/analyze/test, or APK build has been performed, so actual rendering and runtime behavior remain unverified.

No database schema, RLS policy, customer record, order, or Transport & Mobility code was changed.


## Customer directory refresh behavior (2026-12-07)

- Opening the Customers section now triggers a fresh server load, rather than relying only on the initial admin workspace refresh.
- After a successful suspend/reactivate action, the directory reloads from Supabase so the active/suspended filter and pagination reflect the server state.
- The status action is disabled while either the first-page load or a load-more request is active, preventing a conflicting update during pagination.

These are Flutter-side changes only. They do not alter customer rows except the existing `account_status` update performed by the admin action, and do not change schema, RLS, order data, or Transport & Mobility. Runtime/device tests and APK build are still pending.
