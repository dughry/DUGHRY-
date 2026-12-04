# DUGHRY Build 405 — Provider browsing performance

This isolated change is based on the approved Build 403 baseline through Build 404.

## Scope
- Cache successful public provider-directory reads for 30 seconds and coalesce concurrent refreshes.
- Cache successful full catalogue refreshes for 30 seconds and coalesce concurrent refreshes.
- Load a provider's active catalogue rows by `provider_id` when opening that provider, rather than refreshing and downloading every provider's catalogue.
- Build category provider cards from the lightweight approved public directory; do not fetch the entire catalogue merely to display those cards.
- Decode provider product thumbnails at a bounded 240×240 pixel target to reduce image memory pressure.

## Explicit exclusions
- No changes to customer cart, checkout, payment, order creation, order status, or receipt lifecycle.
- No Supabase schema, policies, migrations, or data changes.
- Build 403 and Build 404 branches remain unchanged.

## Validation required
- Flutter format, static analysis, and automated test suite.
- Install and manually test category browsing, provider open/close, product list scrolling, and repeat navigation on a physical Android device.
- Confirm the customer purchase → payment → handover/receipt lifecycle remains unchanged.
