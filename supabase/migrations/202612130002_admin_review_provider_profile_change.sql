-- Atomic review of general provider profile-change requests.
-- Prepared on an isolated work branch. NOT deployed to the live Supabase project.
-- Transport providers are explicitly excluded; transport operations are untouched.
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
  v_image_path text;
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
     or coalesce(v_provider.provider_type, '') = 'transportProvider' then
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
        or (item.key in ('profile_image_path', 'business_image_path')
            and jsonb_typeof(item.value) not in ('string', 'null'))
        or (item.key = 'secondary_detail'
            and (jsonb_typeof(item.value) is distinct from 'string'))
        or (item.key not in ('email', 'profile_image_path', 'business_image_path', 'secondary_detail')
            and (
              jsonb_typeof(item.value) is distinct from 'string'
              or nullif(btrim(item.value #>> '{}'), '') is null
            ))
  ) then
    raise exception 'profile field values are malformed';
  end if;

  foreach v_image_path in array array[
    nullif(v_changes ->> 'profile_image_path', ''),
    nullif(v_changes ->> 'business_image_path', '')
  ] loop
    if v_image_path is not null and (
      split_part(v_image_path, '/', 1) <> v_provider.user_id::text
      or not exists (
        select 1
          from storage.objects o
         where o.bucket_id = 'provider-profiles'
           and o.name = v_image_path
      )
    ) then
      raise exception 'profile image path is invalid or does not belong to this provider';
    end if;
  end loop;

  update public.registration_requests
     set full_name = case when v_changes ? 'full_name' then v_changes ->> 'full_name' else full_name end,
         phone = case when v_changes ? 'phone' then v_changes ->> 'phone' else phone end,
         governorate_ar = case when v_changes ? 'governorate_ar' then v_changes ->> 'governorate_ar' else governorate_ar end,
         address_or_center = case when v_changes ? 'address_or_center' then v_changes ->> 'address_or_center' else address_or_center end,
         primary_detail = case when v_changes ? 'primary_detail' then v_changes ->> 'primary_detail' else primary_detail end,
         secondary_detail = case when v_changes ? 'secondary_detail' then v_changes ->> 'secondary_detail' else secondary_detail end,
         profile_image_path = case when v_changes ? 'profile_image_path'
           then nullif(v_changes ->> 'profile_image_path', '') else profile_image_path end,
         business_image_path = case when v_changes ? 'business_image_path'
           then nullif(v_changes ->> 'business_image_path', '') else business_image_path end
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
