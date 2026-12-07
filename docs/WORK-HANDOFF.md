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

### Latest provider catalog security finding (2026-12-07)

- Read-only inspection found RLS enabled on `provider_catalog_items`, but a permissive `FOR ALL TO authenticated` policy named `dughry_owner_admin_guard` evaluates true for every authenticated non-admin (`role <> 'admin' OR is_dughry_owner_admin()`). Since permissive policies combine with OR, this can bypass the separate provider ownership write policies. Treat this as a high-priority cross-provider catalog write risk.
- No policy or data was changed. Do not apply a broad fix: the same catalog table contains transport rows and the user forbids touching Transport & Mobility. First map all affected tables/policies and propose a transport-safe correction.
- Live catalog snapshot: 2,241 active rows, only 3 with images; most non-transport rows use provider IDs not joined to live registration rows and appear to be seeded/demo entries. Do not count them as real provider-supplied catalog adoption. Details in `docs/provider-management-audit.md`.

### Governorates, cities, centers, and coverage — audit checkpoint (2026-12-07)

- Added `docs/location-management-audit.md`.
- All 27 governorates and static `majorCities` are present in `lib/core/location.dart`. A richer `officialDistricts` map exists but is not used by `areasForGovernorate()`.
- Admin governorate/center switches write only to device-local SharedPreferences, not Supabase; this is not a platform-wide coverage control.
- Customer selector lists centers without filtering closed centers; checkout checks local `isCurrentAreaAvailable`. Cross-device enforcement is therefore not reliable.
- Read-only backend inspection found no general geography/coverage table or RPC. Only transport-specific location table/function appeared and must remain untouched.
- All 2,793 registration rows inspected had text governorate and address/center values, not normalized geography foreign keys.
- No code or live schema changes were made for this audit. Proposed backend design and safe migration sequence are in `docs/location-management-audit.md`.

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
