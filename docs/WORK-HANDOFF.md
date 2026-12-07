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
- Profile-change review gaps remain documented: current-vs-requested comparison, transactional update of profile plus review status, custom rejection reason, live-admin guard, and stale/double decision prevention. No live pending rows were seen at the time of the recorded snapshot.
- Provider directory now has search by name/phone, role filters (merchant/doctor/technician), status filters (all/active/suspended/pending), role counts, manual server refresh, confirmation dialogs, authenticated-admin/non-preview guard, and conditional status write matching the previous status before updating. After success it refreshes registration records from the backend.
- The provider directory uses existing role scoping that excludes transport providers; preserve and repeat the exclusion at write boundaries.

### Last source commits
- Latest provider status stale-write guard code commit: `b21988ffad3910ccc337a329ccbe42a78b02adf2`
- Latest provider audit documentation commit: `d0d720fe9ad227d7d3cfe4d12dcdc2e28f7e443d`
- Current comparison of active branch against approved baseline: ahead 46, behind 0. Merge base remains the approved baseline commit above.
- The current branch has four changed paths relative to the approved baseline: the three docs above and `lib/features/dashboard.dart`.

## 6. Current validation status — do not overstate

- No Flutter format/analyze/test command has been run for this work increment.
- No emulator or physical-device regression test has been run.
- No APK or AAB has been built for this work increment.
- No GitHub Actions workflow runs were returned for the latest documentation commit when checked.
- Therefore this is not yet a validated release or installable APK. Do not claim it is.
- No Supabase schema, RLS, trigger, or live provider/customer data was changed by the latest provider directory UI work.

## 7. Next work — continue in this order

1. Continue provider-management review, focusing on profile-change approval/rejection correctness and atomicity. First inspect the current code and existing backend capabilities. Do not change schema/RLS unless necessary and explicitly reviewed; never implement a two-write workflow that can leave partial state.
2. Inspect whether the app already has a safe transaction/RPC path. If not, document the gap and propose the smallest safe free solution rather than pretending sequential writes are atomic.
3. Check live-admin authorization at the actual action boundary, stale pending status guards, and custom rejection reasons.
4. Complete provider lifecycle review and update this checkpoint/audit document after each meaningful milestone.
5. Then proceed to governorates/cities/centers management.
6. Then service category administrations one at a time, excluding Transport & Mobility.
7. General commissions/accounting comes last.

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
