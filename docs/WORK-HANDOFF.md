# DUGHRY — Work Handoff & Continuity Checkpoint

Last updated: 2026-12-07

This file is the handoff checkpoint for continuing development across ChatGPT conversations. Read it before making any further code changes.

## 1. Canonical repository and protected baseline

- Canonical repository: `dughry/DUGHRY-`
- Approved baseline branch: `baseline/build-697-user-approved`
- Approved baseline commit: `6812d932c812b351f3376b0f70047f756a9d7fae`
- Active work branch: `work/admin-console-foundation`
- The baseline must remain unchanged. Never develop directly on `main` or on the approved baseline.
- Make future changes on a separate work branch derived from the latest user-approved baseline/work checkpoint. Do not delete old branches, commits, repositories, or backups without explicit permission.
- Side repositories `dughry/dughry` and `dughry/DUGHRY-TEST` are out of scope; do not rename, delete, or modify them.

## 2. Non-negotiable product and cost decisions

- Product: DUGHRY / دوجري — Egyptian multi-service and commerce platform, slogan: «كل احتياجاتك في مكان واحد».
- Customer use remains free: no customer subscription, registration fee, customer commission, or paid SMS/OTP at this stage. Do not require Gmail for customer registration.
- Providers/merchants/doctors/technicians may use email registration temporarily without Gmail confirmation; admin approval and accepted terms are required before activation.
- No paid hosting, plans, APIs, services, or tools without the user's explicit approval. Prefer free options and defer anything that cannot be done free.
- Persist application data in the backend; do not rely on local-only state.
- Work incrementally, preserve known-good checkpoints, and report honestly what was and was not tested or built.

## 3. Critical transport exclusion

The user explicitly confirmed that Transport & Mobility administration is complete and must not be touched. This includes driver/customer flows, orders, commissions, accounting, UI, database tables, policies, triggers, and shared behavior that could alter transport. Do not refactor transport. Keep non-transport provider queries and actions explicitly scoped; regression-check transport if any shared code is changed.

## 4. Agreed admin hierarchy

1. Customer management.
2. Provider management (excluding transport providers).
3. Governorates, cities, centers, coverage.
4. Independent administration for each non-transport service category.
5. General commissions and accounting.
6. General admin / director oversees all areas.

Backend authorization and RLS must enforce access; hiding UI controls alone is not sufficient. Future staff permissions should be limited by section/region, while the general admin oversees all.

## 5. Work completed on active branch

### Documents
- `docs/admin-console-foundation.md` — admin hierarchy, roles, boundaries, execution plan.
- `docs/customer-management-audit-and-spec.md` — customer admin audit and requirements.
- `docs/provider-management-audit.md` — provider lifecycle, catalog, profile change review gaps, provider directory audit and latest UI improvement.

### Customer management
Customer administration work is source/documentation only so far, including improved customer list/search/status filtering/pagination, customer detail view, addresses and read-only recent order history, clear loading/error states, and server refresh after status changes. See the customer audit document for specifics. Do not assume runtime tests have passed.

### Provider management
- Provider detail view is read-only and includes existing registration details and provider catalog/service prices when present.
- Provider catalog uses the existing `provider_catalog_items` data; do not create duplicate price fields or treat DUGHRY commission as the customer-facing service price.
- No hard-delete action is exposed for providers; suspension/reactivation is the safer lifecycle control.
- Doctors/technicians with no catalog rows should show that no price has been specified, not a fabricated/default price.
- Profile-change review now shows current-vs-requested values, requires a live admin session at review and write time, rejects transport records, requires a custom rejection reason, and uses a conditional pending-only update to prevent stale/double rejection. Providers (non-transport only) can see their latest approval/rejection outcome and rejection reason. Approval is intentionally disabled until an atomic database RPC can update the provider record and review row in one transaction. Live read-only inspection on 2026-12-07 found one already-approved request and zero pending requests. The proposed RPC is documented in `docs/provider-profile-change-atomic-rpc-design.md`; it is design-only and not deployed. The current `DEMO-1.0` provider agreement is centralized in a version-keyed source registry, reused by the registration form, and its exact text is shown in admin application review and provider details. This makes the current wording reconstructible from the recorded version, but is not a tamper-proof server-side acceptance snapshot. The existing submitted request payload includes `email` as view-only metadata; the proposed RPC accepts but never writes that key.
- Provider directory now has search by name/phone, role filters (merchant/doctor/technician), status filters (all/active/suspended/pending), role counts, manual server refresh, confirmation dialogs, authenticated-admin/non-preview guard, and conditional status write matching the previous status before updating. After success it refreshes registration records from the backend.
- The provider directory uses existing role scoping that excludes transport providers; preserve and repeat the exclusion at write boundaries.

### Last source commits
- Latest provider directory code commit: `b21988ffad3910ccc337a329ccbe42a78b02adf2`
- Latest admin profile-review code commit: `c84cc77232ec0d2ce411e1d15919e5b37be7d580`
- Latest general provider application review hardening commit: `b27133b870a7ade551e60affd2da28553b0b0a33`
- Latest provider agreement registry code commit: `f4bc361e86abb6c76dda3c096424335a82e197f7`
- Latest admin agreement display code commit: `2941eb5ff541dc80f3194dec2c9fcd52dd2a9b7a`
- Latest provider-side outcome visibility code commit: `67e505cabb5792bfe5600aba6303106718e1213f`
- Latest provider audit documentation commit: `1eaf89ed9778aed62fd5de24549435e2a5505919`
- Latest atomic RPC design document commit: `dbbb0da2cd893c9af7533f26f62773b1849f8ef3`
- Latest provider catalog security audit commit: `b9d45c6f6f90d052d032a7a520d747b43b6f46ab`
- Latest location management audit commit: `83bd81152c61a33a1eb7cd1cc29a26fd1f647624`
- Handoff document was initially added in commit `9e62190c28f1179a50b38127895e77f653a6d68f`; it is updated as work proceeds.
- Latest branch comparison must be refreshed after this handoff update; merge base must remain the approved baseline commit above.

### Provider catalog RLS review — corrected (2026-12-07)

- A follow-up live query explicitly checked `pg_policies.permissive`: `dughry_owner_admin_guard` is **RESTRICTIVE**, not PERMISSIVE, on all 13 public tables where it is installed.
- On `provider_catalog_items`, permissive policies separately enforce provider ownership for writes, active registration, accepted contract, and active publication. Admin writes are constrained by the restrictive owner-admin check.
- The previous handoff statement alleging a cross-provider catalog-write bypass was incorrect and is superseded. No such vulnerability was established by this policy review.
- Do not change these policies based on the earlier interpretation. End-to-end tests with distinct provider accounts are still recommended; no schema/policy/data change was made.
- Full correction and policy inventory are in `docs/provider-management-audit.md`.


### Location coverage data model proposal — design only (2026-12-07)

- Added docs/location-management-data-model.md describing a server-owned geography catalogue, area list, coverage settings, append-only audit log, restrictive admin authorization, RPC-based atomic writes, server-side checkout validation, rollout sequence, and transport isolation.
- This is documentation only. No migration, schema, RLS, RPC, trigger, seed, Flutter code, or live data was changed.
- The proposal preserves all 27 governorates, no forced GPS, Cairo/Giza open, Minya partial (El Adwa), and other areas coming soon, subject to final seed review.
- The prior provider catalog RLS warning was corrected after checking the actual permissive flag; see the corrected section in docs/provider-management-audit.md.

## 6. Current validation status — do not overstate

- No Flutter format/analyze/test command has been run for this work increment.
- No emulator or physical-device regression test has been run.
- No APK or AAB has been built for this work increment.
- No GitHub Actions workflow runs were returned for the latest documentation commit when checked.
- Therefore this is not yet a validated release or installable APK. Do not claim it is.
- No Supabase schema, RLS, trigger, or live provider/customer data was changed by the latest provider directory UI work.

## 7. Next work — continue in this order

1. Review `docs/provider-profile-change-atomic-rpc-design.md` against the live schema, RLS, accepted request payloads, and Supabase documentation. The SQL is design-only and has not been syntax-tested or deployed.
2. If the user approves the reviewed schema change, create a timestamped migration through the Supabase CLI workflow, test it on a disposable/development database, then apply it to the intended project only after explicit approval. Do not use paid Supabase branches; they may incur charges.
3. After the atomic RPC is safely added and verified, reconnect the approval button to it and run tests. Rejection is already a single-row conditional update with a custom reason.
3. Complete provider lifecycle review and update this checkpoint/audit document after each meaningful milestone.
4. Then proceed to governorates/cities/centers management.
5. Then service category administrations one at a time, excluding Transport & Mobility.
6. General commissions/accounting comes last.

## 8. Working protocol for every increment

- Read this handoff file and the relevant audit/spec document first.
- Fetch current source from `work/admin-console-foundation`; do not rely on remembered snippets or old line numbers.
- Inspect the smallest relevant code surface and its callers before editing.
- Keep changes scoped and minimal. No broad refactor.
- Do not change backend schema, policies, or production data without a separate explicit rationale and review.
- Update the relevant audit document and this checkpoint when a stage changes.
- Compare the work branch against `baseline/build-697-user-approved` after changes and verify the baseline SHA is unchanged.
- Check workflow runs; an empty workflow list is not a passing build.
- Report commit(s), files, branch, comparison, and exactly which checks were/weren't run.
- Do not merge into the baseline, create a release APK, or call the branch approved until the user reviews and explicitly accepts it.


## 9. Geography coverage SQL draft — review only (2026-12-07)

- Added `docs/sql-drafts/20261207_geography_coverage_draft.sql` on the work branch.
- Draft includes four non-transport tables, exact 27 governorates from `lib/core/location.dart`, current `majorCities` choices, initial coverage defaults (Cairo/Giza open; Minya closed except El Adwa open), RLS, and an atomic settings+audit RPC.
- Draft intentionally excludes `officialDistricts` and alias consolidation pending a separate review to avoid merging distinct areas or changing user-facing choices.
- Read-only collision check on the live DUGHRY project found no existing proposed table/RPC names. Existing owner-admin policy metadata was inspected: the established owner guard is RESTRICTIVE. The draft uses explicit admin-role AND owner-admin checks in its own write policies.
- The SQL is **not executed and not syntax/runtime tested**. No live schema, RLS, RPC, seed, or data changed.
- Only the live Supabase project is connected. No free disposable development database was confirmed; no paid Supabase branch was created because it may incur charges.
- Deployment must wait until a separate zero-cost test environment is available and the user explicitly approves any live change.
- Transport & Mobility remains untouched; the SQL draft contains no transport object references.

### Current latest source/document commits
- Geography SQL draft latest refinement: `cb57644535e03f06c8e2a93ff76f0f8d39a68db8` (neutral `area` type where the Flutter source does not classify city vs center).
- Data-model documentation latest: `a9a3e4efafb70565d55c2c44e5f48b479cc57361`.
- Location audit follow-up: `87ba7fd8341e3277362728a177ee7983e03501b9`.
- Handoff document is updated separately after these notes.

### Next safe steps
1. Perform another static pass over the SQL draft and verify its exact constraints, RLS policies, grants, RPC signature, and seed counts. Do not execute it on the live project.
2. Find or establish a zero-cost isolated test database only if it can be done without billing or paid branch usage; otherwise keep the SQL as an unexecuted draft.
3. After explicit approval and successful isolated testing, plan the Flutter read-only geography repository and admin RPC UI in a separate increment.
4. Add server-side coverage revalidation for non-transport checkout only after its call path is fully traced and regression boundaries are defined. Never modify transport checkout.
5. Continue to report that Flutter analyze/tests, device regression, APK/AAB build, and SQL runtime validation have not been performed unless they are actually run.


## 10. Latest checkpoint — 2026-12-18 (supersedes earlier baseline notes above)

- User-approved baseline: Build 851, branch `baseline/build-851`, commit `d2693c7534fee5baf6d4ec1d2b56be0adfee471f`.
- New feature branch: `work/doctors-technicians-lawyers-from-851-2026-12-18`, created directly from that exact Build 851 commit. Baseline branch and `main` were not modified.
- Approved scope: implement separate administration for doctors, technicians/workers, and lawyers/legal consultations, sharing safe common administration code while keeping each category scoped independently.
- Source changes so far: lawyer provider role and category added; legal specialty and bar/office registration fields added to provider registration; lawyers category added to customer catalogue and homepage order; three separate admin navigation entries and one shared category-scoped admin panel added; new panel reads provider-specific rates, category-tagged orders, existing financial ledger and previous closings.
- New documents: `docs/professional-departments-plan.md` and review-only SQL draft `docs/sql-drafts/20261218_professional_departments_admin_draft.sql`.
- Read-only live schema review found that `sync_provider_directory_from_registration()` does not yet map `provider_type='lawyer'` to `lawyers`. The SQL draft includes a guarded patch for that mapping and a new category-scoped closing RPC.
- Do not call the existing `close_provider_financial_period(text,date)` from an individual department panel: it closes across the shared provider ledger. The new UI calls `close_provider_department_financial_period`, which does not exist in the live database until its draft is separately reviewed and approved.
- Existing `customer_orders` / `customer_order_items` support category-tagged service orders, but there are no dedicated appointment date/time or consultation-mode fields yet. Those booking-specific fields need a separate design before claiming full appointment scheduling.
- No live Supabase schema, RLS, trigger, RPC, or production data was changed. No migration was deployed.
- Transport source files, transport tables, policies, triggers, RPCs and accounting were not modified.
- The quality-check workflow now includes this work branch, but GitHub returned no workflow run for the latest commit. Flutter formatting, analysis, tests, APK build, and device testing remain unverified.
- Do not merge, promote, or replace Build 851 until the user has tested and explicitly approved the result.


## 11. Continued work checkpoint — 2026-12-18

- The work branch remains based on the exact approved Build 851 baseline. No baseline or main branch was moved.
- Added a dedicated professional-department admin panel with:
  - provider list, search, status and department commission rates;
  - owner-admin approval/rejection of pending applications, requiring accepted contract/version/timestamp and compare-and-set checks;
  - suspend/reactivate controls;
  - provider catalogue entries, service descriptions, prices and units;
  - category-tagged orders, existing financial ledger and prior closings.
- The three provider roles reuse the existing provider catalogue editor: doctors can publish examinations/diagnostics such as X-rays and scans, technicians can publish repair/visit services and rates, and lawyers can publish consultation types and prices. Each item is stored with its provider and category key.
- Lawyers is kept as the final customer category, consistent with the agreed 12-category order. The home category sequence also places legal services last.
- Automated CI findings:
  - On commit `d2693c7`-based branch initial code, Dart formatting and Flutter analyze passed; tests exposed stale expected counts (10 provider types and 11 categories).
  - Those expectations were updated to 11 provider types and 12 categories, and an explicit lawyer provider-record resolution assertion was added.
  - A subsequent CI run caught a UI compile issue: `Wrap(mainAxisSize:...)` used an unsupported parameter. That was corrected to `Wrap(children:...)`.
  - The latest full CI run for the current branch head is pending/has not yet been confirmed; do not claim current branch checks are green until the run for the latest SHA completes.
- Read-only Supabase inspection confirmed the existing schema and policies intentionally store lawyer applications using `role='merchant'` with `provider_type='lawyer'`. This fits the existing role constraints, owner-admin review policies, provider catalog policies, and public directory role constraints. The directory-sync trigger still needs a guarded mapping for `provider_type='lawyer'` to category `lawyers`.
- The category-scoped financial close SQL draft now filters by the durable registration record's `provider_type`, not `provider_directory`, so historical ledger entries remain included even if a provider is suspended and removed from the active directory.
- The existing provider catalogue is suitable for doctor diagnostics, technician services, and legal consultations; appointment/visit date-time and consultation mode are not yet represented as dedicated order fields.
- No live Supabase schema, RLS, trigger, RPC, or production data was changed. SQL remains review-only.
- No APK has been built from this branch. No device testing has been performed.
- Transport source files are still absent from the branch diff; do not modify transport or its accounting.
- Keep `baseline/build-851` unchanged and do not merge/promote until user manual testing and explicit approval.
