# DUGHRY — Doctors, Technicians, and Legal Services

Date: 2026-12-18
Base: `baseline/build-851` at `d2693c7534fee5baf6d4ec1d2b56be0adfee471f`
Work branch: `work/doctors-technicians-lawyers-from-851-2026-12-18`

## Approved scope

Build three separate department administrations on a shared implementation:

- Doctors: medical profile and specialties, clinic details, and service catalogue entries such as examination, ultrasound, X-ray, ECG, and other diagnostics.
- Technicians and workers: trade/specialty, work areas, experience, service catalogue entries, visit/daily/service pricing, and maintenance requests.
- Lawyers: legal specialty, bar registration/office details, consultation types, and consultation service catalogue.

The customer-facing categories and provider profiles remain separate. Shared administration may reuse provider search, provider-specific commission rates, order visibility, the financial ledger, and historical closings.

## Source changes on this branch

- Added `UserRoleType.lawyer`, category key `lawyers`, registration option, and legal consultation item/unit labels.
- Added the lawyers category to the customer category catalogue.
- Extended provider registration with legal specialty and office/bar-registration details.
- Added a shared category-scoped admin panel for doctor, technician, and lawyer providers.
- Added separate admin navigation entries for the three departments.
- The admin panel reads only provider IDs belonging to its category, displays provider status and commission rate, reads category-tagged customer order items, and reads the existing provider financial ledger/closings.
- The panel calls a new category-scoped closing RPC. That RPC is only a draft at this stage and is not present in the live database yet.

## Existing data model reused

- `registration_requests` stores provider applications. New provider accounts are stored with `role='merchant'` and their specific type in `provider_type`.
- `provider_directory` publishes active providers by `category_key`.
- `provider_catalog_items` stores provider services, descriptions, prices, units, and images.
- `customer_order_items.category_id` identifies the customer-facing department for an order item.
- `provider_commission_rates` stores provider-specific commission rates.
- `provider_financial_ledger` is the saved accounting source; the admin panel reads it and does not calculate or create commissions.
- `provider_financial_closings` stores daily/weekly closing snapshots.

## Backend gaps found during read-only inspection

1. The live `sync_provider_directory_from_registration()` trigger function maps doctor and technician types but does not yet map `provider_type='lawyer'` to `category_key='lawyers'`. A reviewed SQL draft is required before lawyer applications can publish correctly.
2. The existing `close_provider_financial_period(text,date)` RPC closes all providers in the shared ledger. It must not be called from any one of these department screens. A category-scoped RPC is drafted separately. Its department filter must use the durable `registration_requests.provider_type` (not the active-only provider directory), so suspended providers' historical ledger entries remain in their department close.
3. The existing `customer_orders` and `customer_order_items` tables support generic category-tagged service orders, but they do not yet contain dedicated appointment/consultation scheduling fields. Doctor appointment time, technician visit scheduling, and lawyer consultation mode/time require a separate booking-flow design before those fields are implemented.

## Safety boundaries

- No Supabase live schema, RLS, trigger, RPC, or production data has been changed.
- The SQL draft is not deployed.
- Do not call the existing all-provider closing RPC from these three panels.
- Do not modify transport source files, tables, policies, triggers, RPCs, or accounting.
- Keep Build 851 and `baseline/build-851` unchanged. Do not merge or promote this branch without the user's explicit approval.
- No paid service or plan is introduced.

## Validation status

- Source commits are present on the work branch.
- GitHub quality workflow has been configured to include this branch, but no workflow run was returned for the latest commit.
- Flutter format/analyze/tests, APK build, and physical-device testing are not yet verified.
- Backend SQL is draft-only and has not been syntax/runtime tested.
