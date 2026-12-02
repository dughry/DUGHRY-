alter function public.create_customer_orders_for_providers(text,text,double precision,double precision,text,jsonb)
  set schema private;

grant usage on schema private to authenticated;
grant execute on function private.create_customer_orders_for_providers(text,text,double precision,double precision,text,jsonb)
  to authenticated;

create or replace function public.create_customer_orders_for_providers(
  p_order_id_prefix text,
  p_governorate_ar text,
  p_latitude double precision,
  p_longitude double precision,
  p_address_text text,
  p_items jsonb
)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.create_customer_orders_for_providers(
    p_order_id_prefix, p_governorate_ar, p_latitude, p_longitude, p_address_text, p_items
  );
$function$;

revoke all on function public.create_customer_orders_for_providers(text,text,double precision,double precision,text,jsonb)
  from public, anon;
grant execute on function public.create_customer_orders_for_providers(text,text,double precision,double precision,text,jsonb)
  to authenticated;