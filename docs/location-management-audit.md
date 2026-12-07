# DUGHRY — Governorates, Cities, Centers & Coverage Audit

Audit date: 2026-12-07
Branch: `work/admin-console-foundation`
Scope: source inspection plus read-only Supabase schema/data inspection. No live writes.

## Executive finding

The current location experience has a useful static Egyptian geography catalogue and a basic admin interface for opening/closing governorates and centers. However, **coverage decisions are stored only in local SharedPreferences on the device running the app**, not in Supabase. Therefore the admin switches do not publish platform-wide availability to customers or providers on other devices. This is a source-backed functional gap, not a tested runtime result.

## Existing geography source

- `lib/core/location.dart` defines all 27 Egyptian governorates in `DughryLocationStore.governorates`.
- The same file defines `majorCities` for all governorates, and `officialDistricts` with a richer administrative list.
- `areasForGovernorate()` currently reads only `majorCities`, normalizes aliases, and returns the result.
- `officialDistricts` has only its declaration in this file and is not consumed by `areasForGovernorate()`. Thus the richer administrative list does not currently feed the customer/provider selectors or admin center list.
- The current location selector does not force GPS at app open. GPS is user-triggered from the location sheet.
- The baseline defaults are Cairo and Giza available; Minya is treated as partially available, with El Adwa as the default open center; other governorates default closed/coming soon.
- Minya's `majorCities` list contains all nine main centers, while `isCenterAvailable()` defaults only El Adwa to open.

## Current admin UI

In `lib/features/dashboard.dart`, the admin preview panel contains:
- Governorate switches under `_selectedAdminSection == 'governorates'`.
- Governorate selector, search box, count, and center switches under `_selectedAdminSection == 'centers'`.
- The center list is derived from `DughryLocationStore.areasForGovernorate(_areaGovId)`, which means it uses `majorCities`, not `officialDistricts`.

The switch handlers call:
- `DughryLocationStore.setGovernorateAvailability()`
- `DughryLocationStore.setCenterAvailability()`

Both methods update in-memory maps and save boolean overrides to `SharedPreferences` keys (`governorate_enabled_<id>` and `center_enabled_<governorate>::<center>`). `restore()` reloads those keys from the current device. No remote write is performed.

There is no explicit live-admin authentication/preview guard on these two local preference setters. Since they only change local device state today, this is not a backend privilege escalation, but it reinforces that the current screen is a local prototype rather than a shared platform control plane.

## Customer behavior and coverage enforcement

- The location picker displays all 27 governorates and all entries returned by `areasForGovernorate()`.
- It does not filter the center dropdown by `isCenterAvailable()`; users can select a closed center.
- The home view reads `DughryLocationStore.isCurrentAreaAvailable` and can reflect local availability.
- `DughryAppStateStore.checkoutCart()` checks `isCurrentAreaAvailable` before order creation. This prevents checkout when the selected area is closed according to the local device's current static/default/override state.
- Since overrides are device-local, a switch changed on the admin's phone is not guaranteed to affect a customer's device. The customer may still see default values and may be blocked/allowed based on its own local state.
- Category discovery uses the selected governorate and center to filter provider records. It does not itself constitute server-enforced coverage authorization.

## Live backend inspection

Read-only Supabase inspection on 2026-12-07 found:
- No general public-schema tables named for governorates, cities, centers, service areas, or coverage. The only location-named table returned by the scoped search was `transport_driver_locations`, which is transport-specific and explicitly out of scope.
- No general governorate/center/coverage RPC was found. The only location-related function returned by the scoped search was `update_transport_driver_location`, which must not be modified.
- All 2,793 `registration_requests` rows in the inspected table had non-empty `governorate_ar` and `address_or_center`. These are text values, not foreign keys to a normalized geography table.

## Safe target design — proposal only

The eventual platform-wide location control plane should be independent of transport-specific tables and should use normalized, server-owned geography/coverage data, for example:

1. Governorate catalogue: stable ID, Arabic display name, sort order, enabled flag, and audit metadata.
2. Service-area catalogue: stable ID, governorate ID, canonical Arabic name, area type (city/center/district), aliases, and enabled flag.
3. Coverage settings: explicit open/closed status per governorate/area, optionally per non-transport service category if the business later requires that distinction.
4. Audit trail: who changed a coverage setting, old/new values, timestamp, and reason.
5. RLS: public/authenticated read of published geography and coverage; writes only by the authenticated admin role, with a safe owner-admin condition applied as a RESTRICTIVE guard only where its semantics are intended. Avoid permissive guard policies that OR-open access.
6. Client behavior: load published coverage from Supabase, cache read-only data for offline display if desired, and fail closed for order submission when the server cannot confirm an area is open. Never rely on admin-device SharedPreferences for global coverage.
7. Backward compatibility: retain existing Arabic text in registration/order history while adding canonical IDs gradually. Do not bulk rewrite provider, customer, order, or transport records without a reviewed mapping and migration plan.

No tables, columns, RPCs, policies, triggers, migrations, or live rows were created or changed in this audit. In particular, no transport table or function was queried for individual records or modified.

## Required next steps

1. Review and approve the data model before any schema migration.
2. Build the geography admin screens against a development/test schema first, with authenticated admin guards and audit history.
3. Wire customer/provider selectors to published geography/coverage, while preserving the all-27-governorates first screen and no-forced-GPS rule.
4. Test closed-area browsing, cart checkout rejection, partial Minya coverage, offline behavior, and multi-device propagation.
5. Confirm no changes to transport tables, policies, functions, driver locations, or transport booking/accounting flows.
6. Do not claim this area is complete until backend persistence and cross-device behavior are tested.


## Follow-up: SQL draft and deployment boundary (2026-12-07)

- Prepared a review-only SQL draft at `docs/sql-drafts/20261207_geography_coverage_draft.sql`.
- A read-only live schema collision check found no existing objects with the four proposed table names or the proposed coverage RPC names.
- The current owner-admin guard policy semantics were rechecked in `pg_policies`; the existing guard is RESTRICTIVE. The draft uses a separate explicit admin-role AND owner-admin condition for its own write policies rather than copying policy composition by name.
- The draft seeds only the exact 27 governorates and current `majorCities` list from Flutter. It does not seed `officialDistricts` or aliases yet.
- The draft includes no transport object references and does not change any live schema or data.
- Only the live Supabase project is connected. No free disposable development database is available/confirmed, and no paid development branch was created.
- SQL syntax/runtime verification and all Flutter integration work remain pending. The draft has not been executed.
