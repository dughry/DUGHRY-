create table if not exists public.customer_order_reviews (
  order_id text primary key references public.customer_orders(order_id) on delete cascade,
  customer_user_id uuid not null references auth.users(id) on delete cascade,
  provider_id text not null references public.registration_requests(id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  review_text text not null default '' check (char_length(btrim(review_text)) <= 1000),
  created_at timestamptz not null default now()
);
create index if not exists customer_order_reviews_provider_created_idx
  on public.customer_order_reviews(provider_id, created_at desc);
alter table public.customer_order_reviews enable row level security;

drop policy if exists "Customers read own order reviews" on public.customer_order_reviews;
create policy "Customers read own order reviews" on public.customer_order_reviews
  for select to authenticated using (customer_user_id = (select auth.uid()));
drop policy if exists "Providers read their order reviews" on public.customer_order_reviews;
create policy "Providers read their order reviews" on public.customer_order_reviews
  for select to authenticated using (exists (
    select 1 from public.registration_requests r
    where r.id = customer_order_reviews.provider_id
      and r.user_id = (select auth.uid()) and r.role = 'merchant' and r.status = 'active'
  ));
drop policy if exists "Admins read order reviews" on public.customer_order_reviews;
create policy "Admins read order reviews" on public.customer_order_reviews
  for select to authenticated using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');
revoke all on public.customer_order_reviews from anon, authenticated;
grant select on public.customer_order_reviews to authenticated;

create or replace function private.submit_customer_order_review(
  p_order_id text, p_rating smallint, p_review_text text default ''
) returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_order public.customer_orders%rowtype;
  v_review public.customer_order_reviews%rowtype;
begin
  if v_user_id is null then raise exception 'يجب تسجيل الدخول بحساب العميل لإرسال التقييم.'; end if;
  if p_rating < 1 or p_rating > 5 then raise exception 'اختر تقييمًا من نجمة إلى خمس نجوم.'; end if;
  if char_length(btrim(coalesce(p_review_text, ''))) > 1000 then raise exception 'التقييم أطول من المسموح.'; end if;
  select * into v_order from public.customer_orders
    where order_id = p_order_id and customer_user_id = v_user_id for update;
  if not found then raise exception 'الطلب غير موجود ضمن طلبات حسابك.'; end if;
  if v_order.delivery_status <> 'delivered' or v_order.customer_received_at is null then
    raise exception 'يمكنك تقييم الطلب بعد تأكيد استلامه فقط.';
  end if;
  if v_order.assigned_provider_id is null then raise exception 'لا يوجد تاجر مرتبط بهذا الطلب.'; end if;
  insert into public.customer_order_reviews(order_id,customer_user_id,provider_id,rating,review_text)
    values(p_order_id,v_user_id,v_order.assigned_provider_id,p_rating,btrim(coalesce(p_review_text,'')))
    returning * into v_review;
  insert into public.customer_order_events(order_id,actor_user_id,actor_role,event_type,old_values,new_values,note)
    values(p_order_id,v_user_id,'customer','customer_order_reviewed','{}'::jsonb,
      jsonb_build_object('rating',p_rating),'أرسل العميل تقييمه بعد استلام الطلب.');
  insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
    values('order_status_update','تقييم جديد لطلبك','أرسل العميل تقييمًا بعد استلام الطلب.',
      'customer_order_reviews',p_order_id,'admin',null,jsonb_build_object('order_id',p_order_id,'rating',p_rating));
  return jsonb_build_object('order_id',v_review.order_id,'rating',v_review.rating,'created_at',v_review.created_at);
end;
$function$;
revoke all on function private.submit_customer_order_review(text,smallint,text) from public,anon,authenticated;

create or replace function public.submit_customer_order_review(
  p_order_id text, p_rating smallint, p_review_text text default ''
) returns jsonb language sql security invoker set search_path = ''
as $function$ select private.submit_customer_order_review(p_order_id,p_rating,p_review_text); $function$;
revoke all on function public.submit_customer_order_review(text,smallint,text) from public,anon;
grant execute on function public.submit_customer_order_review(text,smallint,text) to authenticated;

create or replace function private.confirm_customer_order_received(p_order_id text)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_order public.customer_orders%rowtype;
  v_old jsonb;
  v_new jsonb;
  v_merchant_user_id uuid;
begin
  if v_user_id is null then raise exception 'يجب تسجيل الدخول بحساب العميل.'; end if;
  select * into v_order from public.customer_orders
    where order_id=p_order_id and customer_user_id=v_user_id for update;
  if not found then raise exception 'الطلب غير موجود ضمن طلبات حسابك.'; end if;
  if v_order.delivery_status <> 'delivered' then raise exception 'لا يمكن تأكيد الاستلام قبل تأكيد التاجر للتسليم.'; end if;
  if v_order.customer_received_at is not null then raise exception 'تم تأكيد استلام هذا الطلب من قبل.'; end if;
  v_old := jsonb_build_object('delivery_status',v_order.delivery_status,
    'customer_received_at',v_order.customer_received_at,'payment_status',v_order.payment_status);
  update public.customer_orders set customer_received_at=now(),
    payment_status=case when payment_method='cash_on_delivery' then 'confirmed' else payment_status end
    where order_id=p_order_id returning * into v_order;
  v_new := jsonb_build_object('delivery_status',v_order.delivery_status,
    'customer_received_at',v_order.customer_received_at,'payment_status',v_order.payment_status);
  insert into public.customer_order_events(order_id,actor_user_id,actor_role,event_type,old_values,new_values,note)
    values(p_order_id,v_user_id,'customer','customer_order_received',v_old,v_new,
      case when v_order.payment_method='cash_on_delivery' then 'أكد العميل استلام الطلب والدفع نقدًا عند التسليم.' else 'أكد العميل استلام الطلب.' end);
  insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
    values('order_status_update','تأكيد استلام العميل',
      case when v_order.payment_method='cash_on_delivery' then 'أكد العميل استلام الطلب والدفع نقدًا.' else 'أكد العميل استلام الطلب بنجاح.' end,
      'customer_orders',p_order_id,'admin',null,
      jsonb_build_object('order_id',p_order_id,'status','customer_received','payment_status',v_order.payment_status));
  select r.user_id into v_merchant_user_id from public.registration_requests r
    where r.id=v_order.assigned_provider_id and r.role='merchant' and r.status='active' and r.user_id is not null;
  if v_merchant_user_id is not null then
    insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
      values('order_status_update','تأكيد استلام العميل',
        case when v_order.payment_method='cash_on_delivery' then 'أكد العميل استلام الطلب والدفع نقدًا.' else 'أكد العميل استلام الطلب.' end,
        'customer_orders',p_order_id,'user',v_merchant_user_id,
        jsonb_build_object('order_id',p_order_id,'status','customer_received','payment_status',v_order.payment_status));
  end if;
  return jsonb_build_object('order_id',p_order_id,'customer_received_at',v_order.customer_received_at,'payment_status',v_order.payment_status);
end;
$function$;
revoke all on function private.confirm_customer_order_received(text) from public,anon,authenticated;
grant execute on function private.confirm_customer_order_received(text) to authenticated;
create or replace function public.confirm_customer_order_received(p_order_id text)
returns jsonb language sql security invoker set search_path = ''
as $function$ select private.confirm_customer_order_received(p_order_id); $function$;
revoke all on function public.confirm_customer_order_received(text) from public,anon;
grant execute on function public.confirm_customer_order_received(text) to authenticated;
