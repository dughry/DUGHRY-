# Atomic provider profile-change review RPC — design for review

Status: **DESIGN ONLY — NOT A MIGRATION, NOT DEPLOYED**

Date: 2026-12-07

## Why this is needed

The current admin approval flow must update two rows:
1. the provider's `public.registration_requests` row;
2. the corresponding `public.provider_profile_change_requests` review row.

Two independent PostgREST updates are not one transaction. If the first succeeds and the second fails, the provider profile and review queue can disagree. The UI therefore currently disables approval. Rejection is safe as a single conditional update and is implemented separately.

Live read-only inspection found no existing function that performs both updates atomically.

## Proposed function contract

Name: `public.admin_review_provider_profile_change`

Parameters:
- `p_request_id uuid`
- `p_decision text` — only `approved` or `rejected`
- `p_rejection_reason text` — required for rejection; ignored for approval

Return: JSON containing the request ID, provider ID, and final status.

The function must:
- be `SECURITY INVOKER` (never use SECURITY DEFINER as an RLS shortcut);
- set an empty search path and fully qualify every table/function reference;
- require a non-null `auth.uid()` and JWT `app_metadata.role = 'admin'`;
- lock the request row and require its status to still be `pending`;
- lock the linked registration row;
- verify `provider_user_id = registration_requests.user_id`;
- allow only the supported non-transport provider roles (`merchant`, `doctor`, `technician`) and reject `provider_type='transportProvider'`;
- accept the existing editable profile allowlist: `full_name`, `phone`, `governorate_ar`, `address_or_center`, `primary_detail`, `secondary_detail`, `profile_image_path`, `business_image_path`; also tolerate `email` as a view-only metadata key because the current provider form submits it, but never write it back to `registration_requests` from this review RPC;
- reject unknown keys, non-string values, and empty values rather than silently accepting malformed changes;
- on approval, update the provider row and review row in the same function transaction;
- on rejection, update only the review row and require a non-empty reason;
- set `reviewed_at=now()` and `reviewed_by=auth.uid()`;
- use a conditional pending-state update and raise if any expected row is not updated, so PostgreSQL rolls back the entire function call.

The existing `trg_sync_provider_directory` trigger on `registration_requests` should continue synchronizing the public provider projection when the approved profile fields change. No transport-related function or table is part of this design.

## Proposed SQL (for review only)

```sql
create or replace function public.admin_review_provider_profile_change(
  p_request_id uuid,
  p_decision text,
  p_rejection_reason text default null
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_request public.provider_profile_change_requests%rowtype;
  v_provider public.registration_requests%rowtype;
  v_changes jsonb;
  v_unknown_key text;
  v_result_status text;
begin
  if auth.uid() is null
     or (auth.jwt() -> 'app_metadata' ->> 'role') is distinct from 'admin' then
    raise exception 'admin authentication required';
  end if;

  if p_decision is null or p_decision not in ('approved', 'rejected') then
    raise exception 'unsupported review decision';
  end if;

  select *
    into v_request
    from public.provider_profile_change_requests
   where id = p_request_id
     and status = 'pending'
   for update;

  if not found then
    raise exception 'profile change request is missing or no longer pending';
  end if;

  select *
    into v_provider
    from public.registration_requests
   where id = v_request.provider_request_id
   for update;

  if not found
     or v_provider.user_id is distinct from v_request.provider_user_id
     or v_provider.role is null
     or v_provider.role not in ('merchant', 'doctor', 'technician')
     or v_provider.provider_type = 'transportProvider' then
    raise exception 'linked provider is missing or outside the general provider scope';
  end if;

  if p_decision = 'rejected' then
    if nullif(btrim(p_rejection_reason), '') is null then
      raise exception 'a rejection reason is required';
    end if;

    update public.provider_profile_change_requests
       set status = 'rejected',
           rejection_reason = btrim(p_rejection_reason),
           reviewed_at = now(),
           reviewed_by = auth.uid()
     where id = p_request_id
       and status = 'pending';

    if not found then
      raise exception 'profile change request was already reviewed';
    end if;

    return jsonb_build_object(
      'request_id', p_request_id,
      'provider_id', v_provider.id,
      'status', 'rejected'
    );
  end if;

  v_changes := v_request.requested_changes;
  if jsonb_typeof(v_changes) is distinct from 'object'
     or v_changes = '{}'::jsonb then
    raise exception 'profile change payload must be a non-empty JSON object';
  end if;

  select key
    into v_unknown_key
    from jsonb_object_keys(v_changes) as keys(key)
   where keys.key not in (
     'full_name', 'phone', 'governorate_ar', 'address_or_center',
     'primary_detail', 'secondary_detail',
     'profile_image_path', 'business_image_path', 'email'
   )
   limit 1;

  if v_unknown_key is not null then
    raise exception 'unsupported profile field: %', v_unknown_key;
  end if;

  if exists (
    select 1
      from jsonb_each(v_changes) as item(key, value)
     where (item.key = 'email' and jsonb_typeof(item.value) not in ('string', 'null'))
        or (item.key <> 'email' and (
             jsonb_typeof(item.value) is distinct from 'string'
             or nullif(btrim(item.value #>> '{}'), '') is null
        ))
  ) then
    raise exception 'profile field values must be non-empty strings';
  end if;

  -- Image paths must belong to this provider and point to existing objects.
  if (v_changes ? 'profile_image_path' and (
        split_part(v_changes ->> 'profile_image_path', '/', 1) <> v_provider.user_id::text
        or not exists (
          select 1 from storage.objects o
           where o.bucket_id = 'provider-profiles'
             and o.name = v_changes ->> 'profile_image_path'
        )
      ))
     or (v_changes ? 'business_image_path' and (
        split_part(v_changes ->> 'business_image_path', '/', 1) <> v_provider.user_id::text
        or not exists (
          select 1 from storage.objects o
           where o.bucket_id = 'provider-profiles'
             and o.name = v_changes ->> 'business_image_path'
        )
      )) then
    raise exception 'profile image path is invalid or does not belong to this provider';
  end if;

  update public.registration_requests
     set full_name = case when v_changes ? 'full_name' then v_changes ->> 'full_name' else full_name end,
         phone = case when v_changes ? 'phone' then v_changes ->> 'phone' else phone end,
         governorate_ar = case when v_changes ? 'governorate_ar' then v_changes ->> 'governorate_ar' else governorate_ar end,
         address_or_center = case when v_changes ? 'address_or_center' then v_changes ->> 'address_or_center' else address_or_center end,
         primary_detail = case when v_changes ? 'primary_detail' then v_changes ->> 'primary_detail' else primary_detail end,
         secondary_detail = case when v_changes ? 'secondary_detail' then v_changes ->> 'secondary_detail' else secondary_detail end,
         profile_image_path = case when v_changes ? 'profile_image_path' then v_changes ->> 'profile_image_path' else profile_image_path end,
         business_image_path = case when v_changes ? 'business_image_path' then v_changes ->> 'business_image_path' else business_image_path end
   where id = v_provider.id;

  if not found then
    raise exception 'provider profile update failed';
  end if;

  update public.provider_profile_change_requests
     set status = 'approved',
         rejection_reason = null,
         reviewed_at = now(),
         reviewed_by = auth.uid()
   where id = p_request_id
     and status = 'pending';

  if not found then
    raise exception 'profile change request was already reviewed';
  end if;

  return jsonb_build_object(
    'request_id', p_request_id,
    'provider_id', v_provider.id,
    'status', 'approved'
  );
end;
$function$;

revoke all on function public.admin_review_provider_profile_change(uuid, text, text)
  from public, anon;
grant execute on function public.admin_review_provider_profile_change(uuid, text, text)
  to authenticated;
```

## Review checklist before any deployment

1. Confirm the live table column types and constraints match the row types and proposed assignments.
2. Confirm the admin RLS policies on both tables allow SELECT/UPDATE under `SECURITY INVOKER`; the live read-only inspection found admin policies using `app_metadata.role='admin'`.
3. Review whether the current accepted request payloads contain any extra keys or explicit nulls before enforcing the strict JSON allowlist. If so, normalize the request submission contract first; do not silently drop fields.
4. Live column types were verified: profile-change `id` and `provider_user_id` are UUID; `provider_request_id` is text; `requested_changes` is JSONB; `reviewed_by` is UUID. Registration `id` is text, `user_id` is UUID, and the editable profile fields are text. The live `provider-profiles` bucket is public; the existing request's two image paths were confirmed to be under that provider's UID folder and both objects exist. The proposed RPC now checks both ownership prefix and object existence before accepting image paths. The existing request's linked provider identity matches and is an active `merchant` with `provider_type='merchant'`.
5. The existing request payload includes an `email` key. The provider form submits it as account metadata; it is not editable. The proposed function accepts email as a view-only string or JSON null and never writes it back. The existing approved row's values were not displayed or changed.
6. Review grants and public-schema RPC exposure. Do not grant execution to `anon` or `public`.
6. Add the reviewed SQL as a timestamped Supabase migration using the Supabase CLI migration workflow; do not apply this design directly from this document.
7. Test against a disposable/development database first, including rollback on a forced failure between the two updates, stale/double review, wrong provider identity, transport exclusion, missing reason, and unauthorized caller.
8. Only after verification, deploy the migration and change the Flutter approval button to call the RPC.

## Explicit non-actions

- This document does not create or deploy a function.
- No live schema, RLS policy, trigger, grant, provider row, or profile-change request was changed.
- Do not touch Transport & Mobility.
- Approval remains disabled in the app until the reviewed RPC exists and has been verified.
