# DUGHRY account-first foundation

This branch changes the initial account flow to use one anonymous Supabase identity for customers and service providers.

## Account data
- Customer and provider basic profiles are stored in `public.customer_profiles`.
- Profile images use the existing private `customer-profiles` bucket, stored under the authenticated user's UUID folder.
- Merchant, doctor, and technician applications are stored in `public.registration_requests` and remain pending until admin review.
- Provider applications retain the accepted contract version and timestamp.

## Marketplace ownership
- Marketplace listings now store `owner_user_id`.
- Listing image objects are stored under the owner's UUID folder.
- Row-level security limits user-created listings and pending edits/deletes to their owner; admins retain moderation access.

## Important operating assumptions
- Anonymous sign-in must be enabled in Supabase Auth before the new account flow can create identities.
- No email, password, SMS, or OTP is requested by the app's customer/provider registration forms.
- Logging out or uninstalling is not an account recovery path in this launch phase. Server-side records remain stored, but a new anonymous identity cannot automatically claim an earlier account.
