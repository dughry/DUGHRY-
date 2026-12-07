# DUGHRY — Admin Console Foundation

Status: Draft architecture baseline for owner review
Base: APK/build 697
Base branch: `baseline/build-697-user-approved`
Work branch: `work/admin-console-foundation`

## Non-negotiable protection boundary

The Transport & Mobility administration is complete and explicitly out of scope.
- Do not edit transport UI, transport workflows, driver/customer transport flows, transport commissions, transport settlements, transport-specific database objects, or transport migrations.
- Do not refactor shared code in a way that changes transport behavior.
- Any later shared change must be reviewed for transport impact and tested against transport regression scenarios.
- This document does not authorize changes to the transport module.

## Approved top-level administration structure

The owner-approved order is:

1. Customer Management
2. Service Provider Management
3. Governorates, Cities, Centers & Coverage Management
4. Department Management
5. Global Rates & Finance Management

The General Administration / Owner Dashboard is the parent workspace above these five areas. The general administrator has a cross-platform view; delegated staff see only explicitly assigned scope.

## 1. Customer Management

Purpose: manage customer accounts and customer support without charging customers.

Planned screens:
- Customer directory with search and filters.
- Customer profile: display name, profile photo, phone, saved addresses, governorate, city/center, and account status.
- Customer activity: customer orders and relevant service history, with clear links to the owning department.
- Complaints and support notes.
- Account actions: suspend/reactivate and remove where policy permits, with confirmation and audit record.

Rules:
- No customer subscription, registration fee, customer commission, paid OTP, or mandatory Gmail requirement is introduced by this administration work.
- Customer records and addresses remain server-backed.
- Staff access to personal data is limited to the minimum needed for their assigned work.

## 2. Service Provider Management

Purpose: manage merchants, doctors, technicians, workers, and other non-transport providers.

Planned screens:
- Provider directory with provider type, status, category, and service area filters.
- Provider profile: identity/business details, photo, contact information, service categories, service areas, services, and published prices/rates.
- Applications and approval queue.
- Contract/terms record: accepted version, accepted timestamp, and the exact accepted text or immutable reference.
- Provider orders and service history, linked to the relevant department.
- Reviews, complaints, suspension, reactivation, and removal actions.

Rules:
- This management area excludes drivers and transport-provider administration, which remain in the completed Transport & Mobility area.
- Approval is required before a provider becomes publicly active.
- Provider-specific data must not be silently overwritten by global defaults.

## 3. Geography & Coverage Management

Purpose: centrally manage the serviceable geography and its availability.

Planned screens:
- Governorate directory covering all 27 governorates.
- City, center, and village hierarchy.
- Coverage status by governorate/center and by department.
- Department availability within each geographic area.
- Provider coverage lookup by area.
- Future staff assignment to a governorate, center, or approved area scope.

Rules:
- Do not force GPS permission merely to open the app.
- Preserve the agreed launch coverage configuration; changes require owner approval.
- Geography data must be shared consistently by customer addresses, provider service areas, and department availability.

## 4. Department Management

Each non-transport department receives its own administrative workspace. The workspace is not just a catalogue screen; it owns the department's operational view.

Common planned screens inside each department:
- Overview and operational status.
- Providers belonging to the department.
- Customer requests/orders and their lifecycle.
- Department-specific service/catalogue controls where applicable.
- Collections, provider dues, and financial activity for that department.
- Reports and performance by provider and geographic area.
- Complaints, incidents, and unresolved issues.
- Department coverage and availability.
- Department-specific commission/settlement visibility, while global rate policy remains under Global Rates & Finance.

Departments to be connected one at a time:
1. Restaurants
2. Supermarket
3. Clothing
4. Workers & Technicians
5. Electrical Appliances
6. Spare Parts
7. Doctor Booking
8. Hotels
9. Household Supplies
10. Open DUGHRY Market

Transport & Mobility is intentionally omitted from this rollout list because it is complete and protected.

## 5. Global Rates & Finance Management

Purpose: provide the owner with a consolidated financial control area across eligible departments.

Planned screens:
- Global commission/rate policy and defaults.
- Department-specific rate policies where approved.
- Provider-specific agreements/overrides where applicable.
- Order-level rate snapshots and calculated amounts.
- Provider dues, collections, reconciliations, and settlement status.
- Staff financial permissions and audit history.
- Consolidated reports by department and geography.

Rules:
- Rate changes must not rewrite historical orders; each order retains its agreed/snapshotted rate and amount.
- Rate disagreements must not unexpectedly block an otherwise valid operational order. The order workflow and financial agreement workflow remain distinct.
- The Transport & Mobility financial system is not to be reimplemented or altered; it remains under its existing completed administration.

## General administration and delegated access

The General Administration workspace sits above the five areas and provides:
- Cross-department overview for the owner.
- Staff and role assignment.
- Permission review and audit trail.
- Cross-department reports and alerts.
- Configuration controls that are explicitly owner-only.

Initial role model:
- General Owner/Admin: full authorized platform scope.
- Department Manager: only assigned department(s), with explicitly granted actions.
- Governorate/Area Manager: only assigned geographic scope and permitted department views.
- Department + Area Staff: intersection of assigned department and assigned geographic scope.
- Read-only/Audit Staff: read-only access to specifically assigned records.

Access must be enforced by the backend (not merely by hiding buttons in the Flutter UI). Any write action must validate the actor's role and scope server-side and record who performed it.

## Implementation sequence

Phase 0 — Architecture and protection:
- Preserve build 697 baseline.
- Keep this work on a separate branch.
- Confirm existing admin capabilities and avoid duplicating working features.
- Keep Transport & Mobility out of all changes.

Phase 1 — Admin shell and access model:
- Define the general admin landing page and the five top-level entries.
- Define screen navigation, empty/loading/error states, and permission boundaries.
- No operational data mutation until the access model is reviewed.

Phase 2 — Customer Management:
- Map existing customer profile/order/address data to the admin views.
- Add only missing read/management capabilities after schema and policy review.
- Verify customer data persistence and permissions.

Phase 3 — Service Provider Management:
- Reuse existing provider application, approval, profile, and contract records.
- Identify gaps before adding schema or UI.

Phase 4 — Geography & Coverage Management:
- Audit existing governorate/center data and coverage logic before changes.

Phase 5 — Department Management:
- Connect one non-transport department at a time.
- Test customer journey, provider journey, order lifecycle, notifications, and department accounting before proceeding.

Phase 6 — Global Rates & Finance:
- Reuse the existing commission snapshots and ledger behavior where applicable.
- Do not duplicate or modify transport-specific accounting.

## Quality and release gates

For every implementation increment:
- Work on a branch created from the latest owner-approved baseline.
- Review changed-file paths and explicitly reject transport-scoped changes.
- Run Dart format, Flutter analyze, and relevant automated tests.
- Build an APK only after checks pass.
- Provide a concise change list and test evidence for owner testing.
- Do not promote a work branch to the approved baseline until the owner tests and accepts it.
