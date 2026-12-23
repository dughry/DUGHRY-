-- Harden the open marketplace RPC surface without changing other departments.
-- User-facing purchase actions require a real signed-in account.
create or replace function public.marketplace_confirm_purchase_completion(p_request_id uuid)
returns text
language plpgsql
security definer
set search_path to 'public', 'auth'
as $function$
declare
  v_request public.marketplace_purchase_requests%rowtype;
begin
  select * into v_request
  from public.marketplace_purchase_requests
  where id = p_request_id
  for update;

  if not found
     or auth.uid() is null
     or auth.uid() not in (v_request.buyer_user_id, v_request.seller_user_id) then
    raise exception 'غير مسموح بهذا الإجراء';
  end if;

  if v_request.status <> 'accepted' then
    raise exception 'الطلب ليس في حالة تسمح بتأكيد الإتمام';
  end if;

  update public.marketplace_purchase_requests
  set buyer_confirmed_at = case
        when auth.uid() = buyer_user_id then coalesce(buyer_confirmed_at, now())
        else buyer_confirmed_at
      end,
      seller_confirmed_at = case
        when auth.uid() = seller_user_id then coalesce(seller_confirmed_at, now())
        else seller_confirmed_at
      end
  where id = p_request_id
  returning * into v_request;

  if v_request.buyer_confirmed_at is not null
     and v_request.seller_confirmed_at is not null then
    update public.marketplace_purchase_requests
    set status = 'completed', completed_at = now()
    where id = p_request_id;

    update public.market_listings
    set status = 'sold'
    where id = v_request.listing_id and status = 'approved';

    return 'completed';
  end if;

  return 'waiting_for_other_party';
end;
$function$;

create or replace function public.marketplace_respond_purchase_request(
  p_request_id uuid,
  p_accept boolean
)
returns void
language plpgsql
security definer
set search_path to 'public', 'auth'
as $function$
declare
  v_request public.marketplace_purchase_requests%rowtype;
begin
  select * into v_request
  from public.marketplace_purchase_requests
  where id = p_request_id
  for update;

  if not found
     or auth.uid() is null
     or v_request.seller_user_id <> auth.uid() then
    raise exception 'غير مسموح بهذا الإجراء';
  end if;

  if v_request.status <> 'pending' then
    raise exception 'تمت معالجة الطلب بالفعل';
  end if;

  update public.marketplace_purchase_requests
  set status = case when p_accept then 'accepted' else 'rejected' end,
      accepted_at = case when p_accept then now() else null end
  where id = p_request_id;
end;
$function$;

-- RPCs intentionally callable by signed-in users only.
revoke all on function public.marketplace_create_purchase_request(text) from public, anon;
revoke all on function public.marketplace_confirm_purchase_completion(uuid) from public, anon;
revoke all on function public.marketplace_respond_purchase_request(uuid, boolean) from public, anon;

grant execute on function public.marketplace_create_purchase_request(text) to authenticated, service_role;
grant execute on function public.marketplace_confirm_purchase_completion(uuid) to authenticated, service_role;
grant execute on function public.marketplace_respond_purchase_request(uuid, boolean) to authenticated, service_role;

-- These are trigger handlers, not public RPC endpoints.
revoke all on function public.marketplace_emit_notification() from public, anon, authenticated;
revoke all on function public.marketplace_record_verified_fee() from public, anon, authenticated;
