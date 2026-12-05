# DUGHRY Transport Integration Plan

## Decision
Continue inside the existing DUGHRY Flutter application. Do not replace DUGHRY with another app or import a separate rider/driver app.

## Existing work to preserve
- Keep the existing DUGHRY account, provider approval, and transport registration flows.
- Keep transport documents in the existing private storage flow and approved vehicle images in the existing provider image flow.
- Keep the current DUGHRY map/location dependencies (flutter_map, latlong2, geolocator, geocoding).
- Keep all ride data separate from commerce tables such as customer_orders and customer_order_items.

## Product rules
- Passenger-car rides only for the first release. Exclude cargo, delivery, tuk-tuk, and other vehicle classes from ride booking.
- Passenger chooses pickup and destination, then proposes a fare.
- Nearby approved drivers can accept, decline, or submit a counter-offer.
- Passenger chooses exactly one driver offer; all competing offers are closed atomically.
- Cash is paid directly between passenger and driver. No passenger wallet, mandatory top-up, or in-app payment.
- No paid SMS/OTP dependency. Reuse DUGHRY account sessions and in-app notifications where appropriate.

## External-source review
- Do not copy code from repositories whose license is absent or unclear.
- OpenRide is AGPL-3.0 and its own status documentation says durable request/quote/agreement execution and ride/location services are incomplete; do not import it as a drop-in solution.
- GoRide's README claims MIT, but the repository metadata has no detected license and the LICENSE file is absent. It also uses mandatory wallet billing and a separate Node/Socket.IO backend; do not copy it as-is.
- The inDrive-style web prototype is useful only as a behavioral reference; it is not a Flutter app and no clear license was found.
- Paid templates are excluded to honor the no-new-cost requirement.

## Implementation sequence
1. Preserve the existing DUGHRY baseline and work only on the transport feature branch.
2. Define an isolated transport data model: ride requests, driver offers, ride events, and live driver positions. Do not reuse commerce order tables.
3. Draft and review RLS policies and server-side atomic operations for offer submission, passenger selection, cancellation, and ride-state transitions.
4. Implement the passenger request/offer-selection screens and driver online/incoming-request/counter-offer screens using the existing DUGHRY visual system.
5. Add realtime updates and location tracking with graceful handling of permissions, connectivity loss, and stale GPS.
6. Add admin review/monitoring and test with two devices before any public rollout.
7. Only after tests and explicit approval: apply database migrations to production and create an APK build.

## Required safety invariants
- Only an approved, eligible passenger-car driver can receive ride requests.
- A driver cannot accept or counter-offer their own request.
- A passenger can select only one valid offer for a ride.
- Selection and offer closure must be atomic to prevent two drivers being assigned.
- Only the assigned driver and passenger can advance ride states; administrative override is audited.
- Private driver documents never appear in public ride or provider responses.
- Ride records remain isolated from DUGHRY commerce orders.
