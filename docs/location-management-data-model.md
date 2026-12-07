# DUGHRY — Proposed Server-Side Geography & Coverage Model

Status: DESIGN ONLY — NOT A MIGRATION, NOT DEPLOYED
Date: 2026-12-07
Branch: work/admin-console-foundation

## Purpose

Replace device-local governorate/center availability overrides with a server-owned, auditable coverage control plane shared by customers, providers, and administrators. Preserve the existing Egyptian geography catalogue and customer experience while avoiding all transport & mobility data and code.

This document is a proposal for review. It does not authorize a schema change.

## Current source-backed behavior

See docs/location-management-audit.md for the full audit. In short:
- DughryLocationStore.governorates contains the 27 governorates and stable string IDs.
- majorCities drives areasForGovernorate(); officialDistricts exists but is not currently used by that method.
- Governorate/center availability overrides are saved only to SharedPreferences.
- Customer selection does not filter out closed centers.
- Cart checkout currently checks the local isCurrentAreaAvailable value before creating an order.
- There is no general public geography/coverage table or RPC in the inspected backend.
- Existing registration rows keep governorate and center as Arabic text, not normalized foreign keys.

## Proposed tables (non-transport only)

Names are provisional and must be checked against the full live schema before any migration.

### 1. dughry_governorates

| Column | Purpose |
|---|---|
| id text primary key | Stable slug matching existing Flutter IDs (for example cairo, minya) |
| name_ar text | Canonical Arabic display name |
| sort_order int | Existing preferred governorate ordering |
| is_active boolean | Whether the geography entry is published |
| created_at, updated_at | Audit timestamps |

Seed exactly the existing 27 governorates from source. Do not derive IDs from Arabic labels at runtime.

### 2. dughry_service_areas

| Column | Purpose |
|---|---|
| id uuid primary key | Stable area identity |
| governorate_id text FK | Parent governorate |
| canonical_name_ar text | Canonical center/city/district name |
| area_type text | center, city, or district |
| sort_order int | Stable display ordering |
| is_active boolean | Whether the area is selectable/published |
| created_at, updated_at | Audit timestamps |

Add a separate alias table if needed after reviewing existing canonicalAreaLabel() mappings. Never merge distinct areas solely because normalized strings happen to match.

### 3. dughry_coverage_settings

| Column | Purpose |
|---|---|
| id uuid primary key | Rule identity |
| governorate_id text FK | Required parent governorate |
| service_area_id uuid nullable FK | NULL means governorate default; otherwise a center/area override |
| is_open boolean | Published availability |
| reason text nullable | Admin note, e.g. phased rollout or temporary pause |
| updated_by uuid | Authenticated administrator |
| updated_at timestamptz | Change timestamp |

Use a uniqueness constraint for one governorate default and one override per service area. Define effective coverage as: explicit area override if present, otherwise governorate default. A closed governorate always closes all its areas regardless of an area override.

For the initial scope, coverage is global for the non-transport DUGHRY marketplace. Do not add category-specific coverage until there is an approved business requirement and separate design review.

### 4. dughry_coverage_audit

Append-only audit history:
- governorate and optional service-area IDs;
- previous and new open/closed values;
- reason;
- actor user ID;
- timestamp;
- optional request/correlation ID.

Do not permit client-side update/delete of audit rows.

## Access control design

- Public/anonymous and authenticated users may read only published geography and effective coverage.
- Direct client writes to coverage settings are denied.
- Coverage changes go through one server-side RPC that:
  1. validates the authenticated admin role and owner-admin authorization using the project's established admin policy convention;
  2. validates governorate/area relationship and prevents changing transport-specific coverage;
  3. locks or serializes the target rule to avoid conflicting updates;
  4. writes the new setting and audit event in one database transaction;
  5. returns the effective resulting state.
- The RPC should reject unknown IDs and invalid combinations instead of silently creating geography.
- Reuse established owner-admin guard semantics correctly: inspect pg_policies.permissive and preserve intended restrictive/permissive composition. Do not copy policies by name alone.
- Future employee scopes require a separate authorization table and RPC checks. Do not let UI-only role hiding act as access control.

## Client behavior after a future approved implementation

1. Keep the first screen showing all 27 governorates. Do not force GPS at app launch.
2. Show open, partially open, and coming-soon states clearly.
3. Keep closed areas visible for discovery if desired, but disable selecting them for new service requests or clearly mark them unavailable.
4. Load effective coverage from Supabase and refresh after admin changes. A local cache may support display while offline, but cached state must never authorize checkout.
5. Revalidate coverage on the server at order creation, not only in Flutter. If coverage cannot be verified, fail closed with a clear Arabic message and preserve the cart.
6. Existing saved addresses and historical orders must continue displaying their original Arabic text even if the canonical catalogue is later updated.
7. Gradually map existing customer/provider records to canonical IDs only after a reviewed alias mapping. Do not bulk overwrite legacy text.

## Initial seed mapping

- Use the exact 27 governorate IDs/names/order from DughryLocationStore.governorates.
- Use current majorCities entries as the initial area list to avoid dropping choices customers already see.
- Review officialDistricts and canonicalAreaLabel() together before adding district-level options. The source comments indicate the district data is combined with existing major-city choices, so avoid duplicate aliases and duplicate visible entries.
- Preserve the initial rollout: Cairo and Giza open; Minya governorate partially open with El Adwa only; remaining governorates closed/coming soon. Seed values must be verified against the user-approved business rollout before deployment.
- Never include transport module location data or transport coverage logic in these tables or migrations.

## Migration and rollout sequence

1. Full schema-name collision check and review of existing RLS conventions.
2. Approve this model and exact 27-governorate/area seed mapping.
3. Create tables, indexes, constraints, RLS, and RPC in a development/test project first.
4. Seed and compare geography catalogue to Flutter static data; verify no missing or duplicate user-facing choices.
5. Build read-only Flutter repository/service to fetch published geography and coverage.
6. Build admin UI to update coverage through the RPC only, with confirmation and reason.
7. Add server-side checkout coverage validation for non-transport orders, preserving cart contents on rejection.
8. Test with separate admin, customer, and provider accounts across two devices; test offline cache, governorate close, area close, Minya partial coverage, and re-open.
9. Review the diff and prove transport code, tables, policies, RPCs, driver locations, booking, and financial flows are unchanged before release.

## Explicit non-goals

- No changes to transport & mobility.
- No rewriting existing customer/provider addresses or order history.
- No forced GPS.
- No paid services, SMS, OTP, or external location API.
- No schema, RLS, RPC, trigger, seed, or live-data changes as part of this design document.


## SQL draft prepared — review only (2026-12-07)

A standalone SQL draft is now stored at `docs/sql-drafts/20261207_geography_coverage_draft.sql`.

What the draft contains:
- Four new non-transport tables for the 27-governorate catalogue, service areas, coverage settings, and append-only coverage audit.
- Governorate IDs, Arabic names, and ordering copied from `DughryLocationStore.governorates`.
- Initial service-area rows copied from `majorCities` only. Because the source list does not classify every label as a city versus center, rows use a neutral `area` type. `officialDistricts` and alias normalization are intentionally excluded until a separate deduplication/mapping review.
- Initial coverage defaults: Cairo and Giza open; all other governorates closed; Minya's El Adwa area explicitly open.
- Public read policies, owner-admin-only write policies, and a transaction-scoped RPC that updates one rule and inserts its audit row atomically.
- Composite foreign-key validation prevents an area override from being paired with the wrong governorate.

Static review notes:
- The live DUGHRY project was checked read-only. None of the four proposed table names or the proposed RPC names currently exists.
- Existing admin policies were inspected through `pg_policies`: the owner guard used on existing tables is RESTRICTIVE. The draft deliberately does not blindly copy that guard; the new settings write policy uses an explicit authenticated admin-role AND owner-admin check. Public read policies remain separate.
- The draft's bootstrap `updated_by` is nullable so initial seed rows can be inserted by a migration runner without an end-user JWT. All subsequent RPC writes set it to `auth.uid()`.
- The draft does not reference or modify transport tables, functions, policies, driver locations, or transport coverage.
- This was a source/schema/static review only. SQL was not executed, syntax was not validated against a disposable database, and no Flutter client has been connected to these tables.

**Deployment blocker:** only the live DUGHRY Supabase project is currently available. No separate zero-cost development database was confirmed. Supabase development branches may incur charges, so none was created. Do not run this draft against the live project until a suitable free test environment and explicit user approval exist.
