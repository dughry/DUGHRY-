# DUGHRY 131 — Complete Feature Implementation Scope

**Protected reference:** `fix-golden-128-logo-only` (approved build 131).
**Development branch:** `feature/complete-marketplace-admin-services`.
**Rule:** never commit feature work to the protected reference branch. Keep build 131 recoverable.

## Product roles and permissions

- Customer: browse, search, buy/order, create and manage their own open-market listings; no administrator approval required.
- Merchant: registration request, administrator approval, then manage only their own store, catalog, inventory/availability, offers, and incoming orders.
- Technician/service provider: registration request and approval, then create/edit/pause their own services, set prices, service areas, photos, and manage incoming requests.
- Doctor/provider: registration request and approval, then manage clinic profile, specialties, appointment availability and booking requests.
- Administrator: protected sign-in; review/approve/reject/suspend/reactivate accounts; moderate listings and provider content; manage categories, geography, service availability, contracts, and audit history.

## Merchant catalog requirements

Use category-specific fields rather than one generic form:
- Restaurants: meals, drinks, sizes, add-ons, descriptions, photos, regular/offer prices, availability.
- Clothing: item, sizes, colors, photos, prices, stock/availability.
- Electrical appliances: model, specifications, condition, photos, prices, availability.
- Spare parts: part number, compatibility, specifications, photos, price, availability.
- Home goods and other retail: title, description, photos, price, offer, stock/availability.
- Hotels: room type, capacity, amenities, nightly price, availability.
- Each merchant can edit or archive only their own entries. Admin moderation controls publication.

## Services

Technicians and other service providers can add multiple service cards with title, description, photos/work samples, price or visit/inspection fee, governorate and detailed service coverage, schedule/availability, and active/paused state. Incoming service requests have trackable statuses.

## Open marketplace

- Any customer account may create a new/used listing with multiple photos, title, description, condition, price, location, and contact/purchase request method.
- Owners can edit, pause, mark sold, or delete their own listings.
- Buyers can search/filter, view details, save/request purchase, and track their requests.
- Admin moderation, reports, hiding/removal, and listing status are required.
- Listings must be distinguishable from merchant catalog products.

## Geography and availability

- Include all 27 governorates and a hierarchical administrative catalogue appropriate to each governorate (districts/neighborhoods/cities/markaz/villages as applicable).
- Do not label Cairo subdivisions as markaz. Verify official names and hierarchy before declaring the catalogue complete.
- Store a provider/store/service coverage area, not just governorate.
- Customer region selection filters stores, services, and marketplace results by matching coverage.
- Preserve the approved rollout: Cairo and Giza enabled; Minya only El Adwa enabled; other regions visible but coming soon.
- Admin can independently enable/disable governorates and lower-level areas.

## Other required workflows

- Persistent local prototype state for registrations, catalog entries, services, marketplace listings, carts, orders, and moderation state.
- Customer addresses separate from current GPS/device location.
- Cart/order flow, provider order inbox and status transitions.
- Doctor/hotel/transport booking request flows.
- In-app notification inbox state and clear empty/error states.
- Image selection and durable local file references for prototype testing.
- Search/filtering by category and customer-selected service area.
- Validation, empty/loading/error states, Arabic RTL, and accessibility.

## Security and rollout boundary

- No hardcoded administrator passcode and no fake claim of secure authentication.
- Local admin screens are prototype-only until a trusted server auth/RLS policy exists.
- Local data on one phone is not shared with other phones. Cross-device publishing, real OTP, push notifications, secure role enforcement, and shared order delivery require the later Supabase integration.
- Do not collect real customer data or process real purchases in the local-only build.

## Acceptance checks before replacing build 131

1. Build and analyze succeed; all automated tests pass.
2. Customer can create/edit/manage an open-market listing with multiple photos and simulate a purchase request.
3. Merchant can create/edit/disable products using category-specific fields and see incoming test orders.
4. Technician can create/edit/pause services, define coverage and receive test requests.
5. Admin can review provider applications, moderate products/listings/services, manage area availability, and inspect decision history in the local prototype.
6. Area filters show only records assigned to the selected coverage area.
7. Data survives app restart on the same device.
8. Existing 131 home screen, logo, assets, and navigation are regression-tested.
9. Produce a new APK only after successful CI; do not call it production-ready until real-device testing and server integration are complete.
