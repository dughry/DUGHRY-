# Provider management audit and scope — 2026-12-07

## Scope and safety boundary

This audit covers only the general administration of merchants, doctors, and technicians.

**Transport & Mobility is complete and explicitly excluded.** The transport-provider registration type, driver records, transport screens, transport orders, transport accounting, commissions, migrations, RPCs, notifications, and transport-specific RLS are not part of this work. No transport source file, database object, row, or policy was changed.

The audit and the small UI isolation fix are on `work/admin-console-foundation`, based on the approved `baseline/build-697-user-approved` reference. No merge or baseline update has occurred.

## Existing source behavior

The current admin workspace already has a provider section with:

- Pending provider application review.
- Active and suspended provider account lists.
- Suspend/reactivate actions that update `registration_requests.status`.
- A delete action that deletes the row from `registration_requests` (it does not itself delete the Auth user).
- A queue for provider profile-change requests.
- Review of a requested profile change, with a limited allowlist of editable profile fields.
- Provider catalog data already exists in `provider_catalog_items`; the existing provider-facing catalog UI reads and manages the provider's own items.

The existing `DughryPortalStore.refreshRemoteRequests()` loads `registration_requests` from Supabase using the admin client, converts the remote rows to in-memory records, and persists a local cache. The admin provider UI is currently built from this in-memory list.

The remote record mapper chooses `provider_type` when present, otherwise `role`. This is important because older merchant records have `role='merchant'` and a null `provider_type`, while newer records distinguish account types through `provider_type`.

## Isolation correction committed

The previous general provider section used broad predicates such as `role.isProvider` and `role != customer`. That could include the `transportProvider` role in the general provider counts, pending review list, active list, suspended list, and the generic delete/suspend controls.

The current increment changes only the general provider-admin view:

- The general provider section now includes all provider roles except `transportProvider` (including legacy `merchant`, all merchant category types, doctors, technicians, and hotels).
- Pending review in that section is restricted to non-transport provider roles.
- Active and suspended lists are restricted to non-transport provider roles.
- The pending-applicant dialog opened from the general provider section also excludes transport providers.
- Transport-specific review logic was not edited; the generic provider section simply no longer routes transport records into it.

No transport workflow or database behavior was changed.

## Live Supabase schema reviewed (read-only)

Project: `DUGHRY` (`spgeybmfbxoswauxlboa`).

### `public.registration_requests`

Relevant fields confirmed:

- `id`, `user_id`, `email`
- `role`, `provider_type`, `status`
- `full_name`, `phone`
- `governorate_ar`, `address_or_center`
- `primary_detail`, `secondary_detail`
- `profile_image_path`, `business_image_path`
- `accepted_contract`, `contract_version`, `accepted_at`
- `created_at`, `grace_period_days`
- `transport_details` (transport-specific; not changed)

### `public.provider_directory`

Confirmed fields include:

- `provider_id`, `role`, `display_name`
- `governorate_ar`, `center_ar`, `category_key`
- `primary_detail`, `status`
- `profile_image_path`, `business_image_path`, `updated_at`

This is the public/provider discovery projection, not a substitute for the full application record.

### `public.provider_catalog_items`

Confirmed fields include:

- `id`, `provider_id`, `name`, `description`
- `category_key`, `price`, `unit_label`
- `image_url`, `status`, `created_at`, `updated_at`

### `public.provider_profile_change_requests`

Confirmed fields include:

- `id`, `provider_request_id`, `provider_user_id`
- `requested_changes`, `status`, `rejection_reason`
- `submitted_at`, `reviewed_at`, `reviewed_by`

## RLS observations

Read-only inspection of `pg_policies` confirmed:

- `registration_requests`: admin SELECT/UPDATE/DELETE policies exist, alongside provider-own read and provider-own insert policies. An additional owner-admin guard applies to admin operations.
- `provider_directory`: active directory rows are readable publicly; admin INSERT/UPDATE/DELETE policies exist, with an owner-admin guard.
- `provider_catalog_items`: public read is limited to active items belonging to active merchant/doctor/technician directory records; provider-own policies exist; admin management is guarded.
- `provider_profile_change_requests`: provider-own read/insert and admin review/update policies exist.

The exact effective access must still be verified with the intended live admin identity. No RLS policy or database grant was changed during this audit.

## Important risks and gaps before feature work

1. **Approval must verify contract acceptance.** The application record stores `accepted_contract`, `contract_version`, and `accepted_at`. The review UI displays these values, but the current approval action itself simply updates status. The database insert policy requires contract acceptance at submission, but an admin-side approval guard should be verified before relying on the UI alone.
2. **Status update scope is broad.** The existing generic status helper updates the application row. Any future management workflow must be limited to merchant/doctor/technician IDs and must not be reused for transport records.
3. **Delete is destructive and is not account deletion.** The current delete action deletes the application row, not the Auth identity. Live foreign-key inspection shows that deleting a provider row can cascade-delete its provider directory row, catalog items, provider commission-rate row, provider profile-change requests, and provider reviews. Customer-order provider assignments are set to null. Several transport accounting/driver tables use RESTRICT and can block deletion. Do not use this as a routine removal mechanism; prefer a reviewed suspension/deactivation workflow and keep hard deletion out of scope.
4. **Provider directory consistency needs a dedicated audit.** Confirm how approval, suspension, reactivation, and profile edits affect the matching `provider_directory` row and public visibility. Do not assume changing only `registration_requests.status` is sufficient.
5. **Catalog ownership and pricing need a later screen-level review.** The existing catalog has price, unit, description, image, and active status. Do not duplicate this functionality in the admin panel before mapping current controls and policies.
6. **Role normalization matters.** Legacy rows with null `provider_type` use `role`; newer rows may store the specific type in `provider_type`. All filters and joins must account for both without interpreting `transportProvider` as a merchant.
7. **No destructive cleanup.** No provider or catalog rows were deleted, and no live provider status was changed.

## Next planned audit steps

1. Review the full provider application lifecycle in source: submission, contract snapshot, approval, rejection, suspension, reactivation, and profile-change review.
2. Map how provider directory rows and catalog items are created, updated, hidden, or removed.
3. Verify relevant live row relationships and RLS using read-only queries.
4. Define the provider admin screens, fields, actions, and permissions before adding new features.
5. Keep the general provider section strictly limited to merchants, doctors, and technicians.
6. Leave Transport & Mobility unchanged and test its isolation as a regression requirement.

## Validation boundary

- Source change committed; no Flutter formatter, analyzer, automated tests, emulator/device test, or APK build has run.
- Supabase inspection was read-only; no schema, RLS, Storage policy, or data mutation was performed.
- The work branch is not approved as the new baseline.


## Additional live relationship and trigger findings (read-only)

- The `registration_requests` table has an `AFTER INSERT OR DELETE OR UPDATE OF role, full_name, governorate_ar, address_or_center, primary_detail, status, profile_image_path, business_image_path` trigger named `trg_sync_provider_directory`.
- Its sync function removes a directory row when the registration is not one of the supported stored roles or is not active; otherwise it inserts/updates the matching `provider_directory` projection. This means suspension/reactivation of a supported provider is intended to update public directory visibility automatically through the existing trigger.
- The function currently recognizes `role='merchant'` plus `provider_type='transportProvider'` as a transport category when it builds the directory projection. That transport behavior is existing and was not changed.
- The generic delete action is especially unsuitable as a routine provider-management control: besides the cascades listed above, deleting a registration is not equivalent to deleting/revoking its Auth identity or safely archiving its history.
- Foreign keys to transport accounting and driver-management tables use `ON DELETE RESTRICT`; this is another reason the general provider section must never offer transport-provider deletion.

These findings came from read-only inspection of PostgreSQL triggers, function definitions, and foreign-key constraints. No trigger, function, constraint, or row was changed.


## Contract acceptance verification

A read-only aggregate query over the non-transport provider rows (`merchant`, `doctor`, and `technician`) found that the currently stored active rows all have `accepted_contract=true`, a non-empty `contract_version`, and a non-null `accepted_at`. No pending non-transport provider rows were returned by this aggregate at the time of inspection.

However, the live schema exposes only `accepted_contract` and `contract_version` on `registration_requests`; no provider contract table or accepted-contract-copy column was found in the public schema. The current admin review dialog displays the boolean, version, and timestamp, but does not display a stored snapshot of the exact contract text that was accepted.

**Gap to resolve before final provider-admin approval:** preserve or reference the exact accepted contract copy (for example, an immutable versioned contract document) in addition to the boolean/version/timestamp. Do not add a schema change until the storage approach and migration are reviewed. Existing active records were not modified.


## Follow-up UI safety corrections

A source review of `UserRoleType` showed that merchant categories are stored as distinct roles (restaurant owner, clothing shop, electrical appliances, spare parts, home tools, supermarket, and hotel), not only as the legacy `merchant` role. The general provider filter therefore uses the canonical `role.isProvider && role != transportProvider` rule, so it includes all non-transport provider categories rather than accidentally hiding most merchants.

Additional corrections committed:

- The applicant review method refuses records outside the general provider scope, including transport providers.
- The approval action is disabled unless `accepted_contract=true`, `contract_version` is non-empty, and `accepted_at` is present. Rejection remains available for reviewable pending applications.
- Pending profile-change requests are filtered against known non-transport provider application IDs; the review method repeats the scope guard before writing any profile changes.
- The destructive hard-delete buttons and their provider-admin handler were removed from the general provider lists. Suspension/reactivation remain the reversible account controls. The underlying generic store delete method was not modified because other code may depend on it; it is no longer exposed in this general provider UI.

No transport code or data was changed. No database mutation was performed.


## Registration-form contract evidence detail

The provider registration form currently assigns `contract_version: 'DEMO-1.0'` and captures `accepted_at` at form submission after the user checks the agreement box. It does not persist the rendered agreement text or an immutable document identifier/content hash. Therefore the current approval guard verifies that the existing acceptance metadata is present, but it cannot prove which exact terms the user saw and accepted.

Before the provider-registration workflow is considered production-ready, replace the demo version with a real immutable contract version and store a durable reference/snapshot to the exact accepted text. This needs a deliberate data-model and legal-copy review; no such change was made in this phase.


## Live catalog coverage snapshot (read-only)

A grouped left-join against `provider_catalog_items` found the following current active non-transport records:

- Legacy/merchant provider rows: 2,234 providers, 2,240 active catalog items, and no provider without at least one catalog item.
- Doctor rows: 279 active providers, currently no linked catalog items.
- Technician rows: 279 active providers, currently no linked catalog items.

This does not prove that doctors or technicians have no service/pricing data anywhere else; their service/specialty details may be stored on the registration application or another domain-specific source. It does establish that `provider_catalog_items` is not currently the source of their price/service cards in this snapshot. Before adding doctor consultation prices or technician visit/daily rates to the admin panel, trace the actual provider-side fields and persistence path. No rows were changed.


## Doctor/technician price fields — schema gap

A read-only scan of public-schema column names found no separate doctor consultation-price or technician visit/day-rate columns on `registration_requests` or `provider_directory`. However, the existing generic `provider_catalog_items` table already stores `name`, `description`, `price`, and `unit_label`, so it can represent a doctor's consultation or a technician's service/rate without immediately adding separate columns.

The provider-facing `_ProviderCatalogPanel` in `lib/features/dashboard.dart` is already shared across provider roles and supports adding, editing, publishing, suspending, and deleting catalog entries. The current RLS policy set explicitly allows active, contract-accepted merchants, doctors, and technicians to manage their own catalog rows. Public reads require an active directory entry and active catalog row.

The live coverage snapshot shows 279 active doctors and 279 active technicians but zero catalog rows for both groups. Thus the current gap is primarily operational and administrative: the feature exists in the provider UI and policy layer, but no doctor/technician services or prices have yet been entered in the live catalog snapshot. There is also no corresponding admin-side catalog review/inspection screen in the current `dashboard.dart`; the generic admin provider list does not show catalog items or prices.

Commission-rate fields are DUGHRY's share, not the provider's customer-facing service price; do not confuse them.

**Conclusion:** do not add duplicate pricing columns or a new pricing table yet. First design the admin provider detail screen to read the existing `provider_catalog_items` rows for each merchant/doctor/technician and show their service name, price, unit, availability, and description. Only revisit schema changes if later requirements cannot be represented by the existing generic catalog model. No schema or data was changed.


## Existing provider-side catalog workflow and admin gap

The source audit confirms the provider workspace already presents a common catalog manager for all roles, including doctors and technicians. It uses `provider_catalog_items` and the provider's own authenticated user/application identity. The current generic form asks for item/service name, price in EGP, price unit, optional description, and optional image; edit supports changing name, price, unit, description, and availability state. This is sufficient for a first pass at consultation/service pricing if the provider chooses a clear unit such as `لكل كشف`, `لكل زيارة`, or `لليوم`.

The admin console currently has no equivalent read-only catalog summary under the provider detail/review screen. Add that as a planned admin capability, not a second data-entry system:
- Merchant: product/service rows, price, unit, item availability, description, image.
- Doctor: consultation/service rows, price, unit (e.g. per consultation), specialty and clinic details from the application.
- Technician: service rows, price, unit (e.g. per visit/day), craft and experience details from the application.
- For all: show catalog status and last update, and distinguish provider-entered customer price from DUGHRY commission.

Do not silently invent a price from the provider's registration form. If no catalog row exists, show `لم يحدد سعرًا بعد` and keep the provider record visible.

## Proposed provider admin screen map (design only)

1. **Applications queue** — applicant identity, provider type, location, submitted details, contract acceptance metadata, decision history. Approve only after required contract evidence; reject with a reason. No hard delete.
2. **Provider directory** — active/suspended/rejected status, category, governorate/center, public visibility, last update.
3. **Provider detail** — profile and business images, contact and service-area data, application and approval metadata, contract version/evidence, linked catalog summary, profile-change requests, and a read-only order/financial summary only where already supported and permitted.
4. **Catalog review** — list the provider's current rows, price/unit/status/image/description; future moderation actions require explicit policy and audit trail. Do not reuse the provider's self-service edit/delete actions as admin moderation.
5. **Profile-change queue** — current value versus requested value, submitter/time, approve/reject with reason, and ensure the directory projection updates via the existing trigger.
6. **Account actions** — reversible suspend/reactivate only, with reason and actor/time audit. Hard deletion stays out of scope.

This is a proposed screen map; none of these admin screens beyond the existing application/status/profile-change functions has been implemented in this increment.


## Registration and provider-facing catalog form findings

The current registration form collects the following distinct fields:

- Shared: full name, phone, optional profile image, governorate, center/city, optional detailed address.
- Doctor: specialty, and a combined field labelled "رقم القيد أو بيانات العيادة".
- Technician: craft/specialty, work area or experience notes, and experience years (1–25).
- Provider contract: the visible demo agreement currently says registration is free and current commission is 0%, with future rates requiring a new agreement and consent.

Neither doctor nor technician registration currently asks for a customer-facing price. This is not necessarily a defect because the provider workspace has a separate service catalog form where each entry has a name, EGP price, unit label, description, and optional image.

The generic catalog form is already the correct first place to capture:
- Doctor consultation: a service named for the consultation/specialty, price, and unit such as `لكل كشف`.
- Technician work: service/craft, price, and a unit such as `لكل زيارة` or `لليوم`.

The admin provider-detail screen should read those rows and display the price/unit. Avoid adding a second price field to the registration form, which would duplicate the catalog and make multiple prices per provider impossible.

## Contract text and registration consent

The provider registration UI currently displays a single generic demo agreement with the free-registration / 0% current-commission wording. The acceptance timestamp and `DEMO-1.0` are written to the application record. The current admin review dialog displays those metadata values, not a separately versioned immutable copy of the agreement. Keep the prior contract evidence gap open until an immutable versioned agreement reference or content snapshot is stored and reviewable by admins.

## Read-only provider detail screen — implementation increment

- Added a read-only detail dialog from the active and suspended non-transport provider lists in the general provider administration section.
- The dialog shows the currently persisted common registration data, account status, registration date, and contract acceptance metadata. Existing doctor/technician registration details are shown only where already stored in the common primary/secondary detail fields; missing lifecycle-specific fields are intentionally deferred until the complete doctor and technician workflows are designed.
- The dialog reads the provider's existing `provider_catalog_items` rows and displays service/product name, provider-entered price, unit, status, and description. If no rows exist, it explicitly displays that no services/prices have been specified yet.
- The screen is read-only: no catalog edits, deletes, status changes, schema changes, RLS changes, or data mutations are introduced.
- Access is blocked for local admin preview and requires a real authenticated admin session. The live RLS policy inspection confirmed an admin SELECT path based on `app_metadata.role='admin'`, with the existing owner-admin guard also applying; no policy was modified.
- Transport providers are explicitly rejected by the detail handler and remain outside the general provider list. No transport workflow or code path was intentionally changed.
- Validation boundary: source committed only. Flutter format/analyze/tests, device testing, and APK build have not yet run. The baseline branch remains unchanged.

## Profile-change queue — source and live audit (2026-12-07)

A focused review of the current profile-change workflow found:

- The admin loader selects only requests with `status = 'pending'`, newest first, then limits the visible set to application IDs already classified as non-transport providers.
- The live read-only aggregate check returned no pending profile-change requests in any scope at the time of this audit. This is a point-in-time observation, not a guarantee that no requests will arrive later.
- The review dialog shows the requested values and attached profile/business images, but it does not show the corresponding current values side-by-side. This makes it harder for an administrator to understand exactly what changed.
- Approval currently performs two separate client-side writes: first update the allowed fields on `registration_requests`, then update the profile-change request's status and review metadata. If the first write succeeds and the second fails, the provider profile may change while the request remains pending. The reverse ordering would create a different partial-failure risk; this should be solved transactionally rather than by merely reordering client writes.
- Rejection uses a fixed generic reason rather than collecting a specific reason from the administrator.
- The review handler repeats the non-transport provider scope check, but it should also explicitly require a live authenticated admin session (and reject local preview) at the point of action, not rely solely on the screen's normal navigation path.
- The request update should be guarded against stale/double review by requiring the request to remain pending. A robust final implementation should combine the provider update and request decision atomically, with a durable actor/time/reason audit trail, after confirming the existing schema and RLS model.

### Safe next implementation boundary

Do not change the database schema, RLS, trigger, or any transport-related code as part of this audit. Before implementing the improved workflow:
1. Compare current and requested values in the review dialog.
2. Add an explicit authenticated-admin guard to the review action.
3. Design an atomic approval/rejection operation and audit record using the existing data model where possible; only propose a migration if the current schema cannot safely support it.
4. Require a specific rejection reason and prevent stale/double decisions.
5. Test directory synchronization and verify transport records remain excluded.

No profile-change request, provider profile, provider status, catalog item, schema object, or RLS policy was modified during this audit.

## Provider directory and account-status audit (2026-12-07)

A read-only live aggregate of `registration_requests` was run using the actual available columns (`role`, `provider_type`, and `status`). The first exploratory query referenced a non-existent `account_status` column and failed without changing data; the corrected query completed successfully.

Point-in-time result for non-customer, non-transport provider records:

| Role | Provider type | Status | Count |
|---|---|---|---:|
| merchant | null | active | 2,233 |
| merchant | merchant | active | 1 |
| doctor | null | active | 279 |
| technician | null | active | 279 |

This is 2,792 active provider records in total at the time of the query. The query returned no pending or suspended rows in this scope. This is a live snapshot only and does not imply those states are unsupported.

### Current directory UI observations

- The provider management screen currently presents separate lists for pending applications, active accounts, and suspended accounts, and opens the read-only provider detail from active/suspended cards.
- The active and suspended lists are rendered directly from the in-memory portal record collection. They currently have no dedicated provider search field or role/status filter controls.
- The header count reports all managed providers, with separate doctor and technician counts; merchant count is not separately surfaced.
- The status action buttons are directly embedded in each card. Their handlers call the remote status updater and show success/failure feedback, but the review should confirm a refresh/read-back after each status change so the visible list is guaranteed to reflect the server result.
- No hard deletion is offered in this screen, which remains the safe choice because provider records can be referenced by other platform data.

### Recommended next directory improvement

Add read-only search and filters over the already-loaded non-transport provider list (name/phone, role, and status), plus explicit counts for merchants, doctors, technicians, and the total. Keep status actions separate and confirm them with a short confirmation step. After a successful status change, refresh provider records from the server and display the resulting status. Do not add hard deletion.

This improvement must remain scoped to non-transport roles and must not change transport records, transport tables, policies, or shared transport workflows. No provider status, profile, catalog, schema, or policy was changed during this audit.


## Provider directory search, filters, and guarded status actions — implementation

The provider directory improvement has now been added to the general non-transport provider administration UI:

- Added live in-memory search by provider name or phone, with Arabic letter normalization and diacritic removal.
- Added provider-type filters for merchants, doctors, and technicians.
- Added account-status filters for all, active, suspended, and pending.
- Added explicit directory counts for all managed providers, merchants, doctors, and technicians.
- Added a manual refresh action that reloads registration records from the authenticated admin backend.
- Replaced direct status button callbacks with one guarded handler. It rejects local admin preview, requires an authenticated admin session, checks that the record is a non-transport provider, prevents duplicate concurrent changes, and asks for confirmation.
- The status write is conditional on the record still having the status shown in the card (compare-and-set), preventing a stale screen from overwriting a newer decision. After a successful status write, the handler reloads registration records from Supabase before refreshing the UI. The existing provider-directory synchronization trigger remains responsible for public directory visibility.
- No hard-delete action was added. No schema, RLS, trigger, or data changes were made by this UI increment.
- Transport providers remain excluded by the existing canonical `role.isProvider && role != transportProvider` scope and the handler repeats that exclusion before writing.

### Validation boundary

This is a source-only implementation commit. Flutter formatting, analyzer, automated tests, emulator/device tests, and APK build have not yet run. A GitHub Actions run must be checked separately; absence of a run is not evidence of a passing build. The approved baseline branch remains unchanged.


## Provider directory consolidation follow-up (2026-12-07)

A source review after adding search and filters found that the provider section contained a malformed fragment in the profile-change empty state and remnants of the previous active/suspended account lists after the new filtered directory. The section has now been consolidated into one coherent provider-management block:

- Restored the profile-change empty state and its request cards.
- Restored the separate pending provider-application queue, scoped to `pendingProviders` (non-transport providers only).
- Kept one provider directory with name/phone search and role/status filters; added the rejected status so records in the unfiltered result set are not silently omitted.
- Removed the leftover legacy account lists and their older status callbacks. All active/suspended status actions now route through the guarded confirmation handler.
- Status actions remain disabled unless a live authenticated admin session is present; local admin preview cannot mutate provider status.
- The directory refresh reloads registration records from the authenticated admin backend. A successful status update uses a conditional status match and then reloads those records from the backend before the UI is refreshed.
- Provider records remain scoped by `role.isProvider && role != transportProvider`; no transport files, records, schema, RLS, triggers, or workflows were changed.

Validation remains source-only: no Dart/Flutter SDK is available in this execution environment, so formatting, analyzer, automated tests, device tests, and APK build have not run. The approved baseline remains unchanged.


## Profile-change review hardening — source implementation and live read-only check

Read-only inspection of the live project `spgeybmfbxoswauxlboa` on 2026-12-07 confirmed:

- `provider_profile_change_requests` currently has one row with status `approved`; there are no pending rows at the time of this check.
- The table has `id`, `provider_request_id`, `provider_user_id`, `requested_changes`, `status`, `rejection_reason`, `submitted_at`, `reviewed_at`, and `reviewed_by`.
- The admin SELECT and UPDATE policies require `auth.jwt()->'app_metadata'->>'role' = 'admin'`; the provider insert policy requires ownership, pending status, an active merchant/doctor/technician application, and accepted contract.
- The only trigger found on this table is its admin-notification trigger. No existing database function/RPC was found that atomically updates both the provider registration and its profile-change request.
- The registration table has its existing self-profile guard and provider-directory synchronization trigger. Neither makes the two-table admin review atomic.

The review dialog source was hardened as follows:

- Require a live authenticated admin session and reject local admin preview before opening the review.
- Refresh provider registration records, re-read the request by ID, and require it to remain pending before presenting the review.
- Re-read the associated provider row and reject missing records or transport providers (including `provider_type='transportProvider'`) at the action boundary.
- Show current and requested values side by side for editable fields. Email is shown as view-only; it is not added to the editable allowlist.
- Require a non-empty, manager-entered rejection reason.
- Re-check the live admin session immediately before the write.
- Reject through one conditional update of the profile-change request, matching its ID, provider ID, and current `status='pending'`. An empty RETURNING result is treated as a stale/already-reviewed request and the list is refreshed.
- Refresh the admin request list after a successful rejection.

### Approval is intentionally gated

**Approval is currently disabled in this dialog.** The existing approval path writes `registration_requests` and `provider_profile_change_requests` separately. A failure between the two writes can leave the profile changed while the request remains pending (or otherwise inconsistent). There is no existing RPC/trigger to make these two writes one transaction. The UI now explicitly explains this and does not perform either write on approval.

The safe next implementation is a narrowly scoped, authenticated-admin, `SECURITY INVOKER` database RPC (or equivalent transaction boundary) that:
1. verifies the JWT app_metadata admin role;
2. locks and verifies the profile-change row is still pending;
3. verifies the associated registration belongs to a supported non-transport provider and matches the expected provider identity;
4. applies only the approved field allowlist;
5. changes the request status and review metadata in the same database transaction;
6. raises on any mismatch so the entire transaction rolls back.

Do not use `SECURITY DEFINER` as an RLS shortcut. Before adding/deploying this function, review the exact SQL and grants, add a migration to the repository, and verify it against the intended project. No schema, RLS, trigger, RPC, or live row was changed in this increment.

### Validation boundary

This increment is source-only. Flutter format/analyze/tests, emulator/device tests, and APK/AAB build have not run. No pending live request was available for an end-to-end review-action test. The one existing approved row was not modified.


### Provider-side review outcome visibility

The non-transport provider profile panel now reads the newest pending change first; if none exists, it reads the newest reviewed request (`approved` or `rejected`). It shows the review result and displays the saved rejection reason so the provider knows what to correct before submitting another request. A new edit remains blocked while a request is pending, but can be submitted after a rejection or approval.

The transport-provider panel retains its prior pending-only lookup and behavior; it does not query or display the new reviewed outcomes. No transport workflow was changed.

A read-only inspection of the one existing approved request's JSON keys found string values for: `full_name`, `phone`, `email`, `governorate_ar`, `address_or_center`, `primary_detail`, `secondary_detail`, `profile_image_path`, and `business_image_path`. The current provider form submits `email` as account metadata, but it is not an editable field. The atomic RPC design now explicitly tolerates `email` as view-only metadata and excludes it from the SQL UPDATE allowlist.


### Atomic review RPC — RLS and image-path security review

A further read-only check of the live project confirmed:
- Both review tables have RLS enabled.
- Authenticated admins have SELECT and UPDATE policies on `provider_profile_change_requests`; the UPDATE policy checks JWT `app_metadata.role='admin'` in both USING and WITH CHECK.
- Authenticated admins have SELECT and UPDATE policies on `registration_requests`; its admin UPDATE policy checks the same JWT role. The separate owner-admin guard is permissive and combines with the admin policy under PostgreSQL's default permissive-policy OR semantics; the RPC itself must still enforce the admin claim.
- The provider image bucket `provider-profiles` is public. Both image paths on the one existing request were confirmed to be inside that provider's UID folder and the referenced objects exist. No image content or user-specific path was exposed in this audit.
- The proposed RPC design was tightened to require image paths to stay under the linked provider's UID folder and reference existing objects in `storage.objects`.

This remains design-only. No function, migration, grant, RLS policy, storage object, or live record was changed.


## Provider application decision hardening — source-only

The general provider application review handler was updated after tracing `DughryPortalStore.updateRemoteStatus()`. That shared helper intentionally supports local admin preview and can persist a local-only decision when preview mode is active. The general provider application screen must not use that path for real approvals/rejections.

The handler now:
- requires an authenticated admin session and rejects admin preview before loading a review;
- refreshes server records and re-reads the application row before opening the decision dialog;
- confirms the current database status is still `pendingAdmin`;
- resolves the effective provider role from `provider_type` when present, otherwise `role`, and rejects customers and transport providers;
- uses the refreshed application record for the displayed applicant details;
- checks contract acceptance, version, and timestamp from the fresh server row before enabling approval;
- re-checks the authenticated admin session after the dialog and immediately before writing;
- re-reads the row and verifies pending status, provider role/type, and unchanged contract evidence;
- performs a conditional compare-and-set update matching application ID, `status='pendingAdmin'`, stored role, and provider type (including an explicit NULL filter for legacy rows); approval additionally matches the accepted contract flag, version, and timestamp;
- treats an empty RETURNING result as a stale decision, refreshes the list, and never falls back to local preview persistence;
- refreshes the provider list from Supabase after a successful decision.

This change is limited to the general provider application handler. Transport-specific administration was not changed; transport records are rejected before the general provider review UI can make a decision. The existing `updateRemoteStatus()` helper remains untouched for other call sites.

No live application status was changed. Flutter format/analyze/tests, emulator/device testing, and APK/AAB build have not run.


## Versioned provider agreement text — source-level evidence

The current provider agreement copy has now been centralized as `DughryProviderContract` in `lib/features/accounts.dart`:
- `DEMO-1.0` remains the exact version currently assigned at provider registration.
- The exact existing wording is stored under that version key and is used by the registration form.
- Admin application review and provider details now display the agreement text resolved from the recorded version.
- The version registry rule is: **never edit the text of an existing version; add a new version key for any future wording change.**

This makes the current `DEMO-1.0` text reconstructible from the version recorded on the application, without adding a paid service or changing the database schema.

Important limitation: this is a versioned source-code registry, not a tamper-proof server-side acceptance snapshot or cryptographic proof. It improves audit visibility for the current demo terms but does not close the production legal-evidence gap. Before launch or before replacing DEMO-1.0 with binding terms, the project still needs a reviewed immutable server-side document reference/content hash and a migration/RLS plan. No schema change was made in this increment.


## Provider catalog — live RLS and data-quality finding (2026-12-07)

A read-only inspection of the live `provider_catalog_items` schema and policies found a high-priority authorization defect. **Do not treat provider catalog security as complete until this is reviewed and corrected.**

### RLS policy composition issue

RLS is enabled on `provider_catalog_items`. The table has separate provider ownership policies for SELECT/INSERT/UPDATE/DELETE and an admin-management policy. However, it also has a permissive policy named `dughry_owner_admin_guard` with `FOR ALL TO authenticated`, whose predicate is:

```sql
coalesce(auth.jwt()->'app_metadata'->>'role', '') <> 'admin'
or is_dughry_owner_admin()
```

PostgreSQL combines permissive policies using OR. Consequently, for any authenticated non-admin, the first side of this predicate is true. The policy therefore supplies a permissive path for ALL operations, including writes that the provider-ownership policies were intended to restrict. The active-public SELECT policy can also make active rows visible to authenticated users, so this combination is a material cross-provider catalog-write risk, not merely a theoretical UI issue.

The separate `Admins manage provider catalog items` policy already checks the admin app_metadata role. The owner-admin guard should not be assumed to constrain that policy while it remains permissive. A future correction must be designed deliberately (for example, evaluate whether this guard should be RESTRICTIVE and whether its owner predicate is appropriate), inspect all policies on every affected table, and account for PostgreSQL policy-composition semantics. **Do not patch this policy ad hoc:** the same catalog table contains `category_key='transport'` rows, and the user explicitly prohibited any changes affecting Transport & Mobility. No RLS policy or live row was changed during this audit.

### Catalog data snapshot

- `provider_catalog_items` has columns `id`, `provider_id`, `name`, `description`, `category_key`, `price`, `unit_label`, `image_url`, `status`, `created_at`, and `updated_at`; it has no `role` column.
- Live snapshot: 2,241 rows, all `active`, and 3 with a non-empty `image_url`; no row had a NULL price.
- Category distribution includes 280 transport rows. Transport is recorded only as an audit boundary here; no transport data was edited or inspected at the individual-provider level.
- Non-transport categories are heavily populated with rows created in a narrow test window (mostly Dec 2–3). In most categories the catalog `provider_id` values did not join to `registration_requests.id`; only one distinct linked user was found for most grouped categories, despite 279–285 catalog rows. The sample names also appear to be generated location-labelled test/demo entries. Treat these rows as seeded/demo data, not evidence that hundreds of real providers have supplied live catalog items.
- The app's provider catalog image upload uses the existing public `market-listings` bucket with paths under the authenticated user's UID folder. The bucket is public and its upload policy requires the first folder to match `auth.uid()`; this matches the current app path shape. Do not change this bucket or its policies in the provider review work.
- The catalog admin detail view reads `provider_catalog_items` by provider ID and shows the stored price/unit/status/description. The provider self-service editor already supports add/edit/status/delete; no duplicate price fields should be introduced.

### Required next steps

1. Keep provider catalog security flagged as unresolved until a separate, carefully scoped policy review is approved.
2. Before changing any shared policy, map all tables where `dughry_owner_admin_guard` is attached and determine whether transport rows or workflows are affected. No broad replacement or migration is permitted under the current transport boundary.
3. In the UI and reporting, distinguish seeded/demo catalog rows from real provider-submitted catalog entries. Do not infer provider adoption or availability from raw row totals.
4. Continue the agreed next administration area only after preserving this finding in the handoff. No live schema, policy, bucket, or catalog data was modified by this audit.


## Correction — provider catalog RLS interpretation (2026-12-07)

A follow-up read-only query explicitly selected `pg_policies.permissive` and disproved the earlier concern that `dughry_owner_admin_guard` was permissive. It is **RESTRICTIVE** on every table where it appears. The previous subsection describing a cross-provider catalog-write risk was incorrect and is superseded by this correction.

### Verified current behavior

- The restrictive guard is attached to 13 public tables: `customer_addresses`, `customer_cart_items`, `customer_order_events`, `customer_order_items`, `customer_order_reviews`, `customer_orders`, `customer_profiles`, `in_app_notifications`, `market_listings`, `provider_catalog_items`, `provider_directory`, `provider_financial_ledger`, and `registration_requests`.
- Its predicate allows non-admin JWT roles through this additional restrictive condition, but requires the owner-admin check when the JWT role is `admin`. Because it is restrictive, it does not independently grant access; applicable permissive policies must also allow the operation.
- For `provider_catalog_items`, the live permissive policies include:
  - admin ALL operations for JWT role `admin`, further constrained by the restrictive owner-admin guard;
  - provider SELECT of own rows;
  - provider INSERT only for their own provider ID when their registration is active, role is merchant/doctor/technician, and contract acceptance is true, with new row status required to be active;
  - provider UPDATE/DELETE only for their own rows under the same active/accepted-provider conditions;
  - public SELECT of active catalog rows only when the matching provider directory entry is active and has a merchant/doctor/technician role.
- Therefore the earlier claim that the guard itself creates a cross-provider write path is not supported by the actual policy composition. No cross-provider write vulnerability was established by this audit.
- `is_dughry_owner_admin()` is an owner-identity check in addition to the JWT admin role. The exact owner identity is intentionally not repeated in project documentation.

### Revised conclusion

Do not change `dughry_owner_admin_guard` or the catalog RLS policies based on the earlier mistaken interpretation. The live policy configuration appears intentionally layered: provider ownership is granted by permissive owner policies, while the restrictive guard limits admin-role operations to the designated owner admin. This is a source/configuration review, not a penetration test; end-to-end role tests with separate provider accounts are still recommended before launch.

No live policy, schema, bucket, or data was changed.
