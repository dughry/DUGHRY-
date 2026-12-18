create or replace function public.marketplace_emit_notification()
returns trigger language plpgsql security definer set search_path=public,auth as $$
declare v_buyer uuid; v_seller uuid; v_listing_title text; v_recipient uuid; v_title text; v_body text;
begin
 if tg_table_name='marketplace_purchase_requests' then
  if tg_op='INSERT' then
   select title into v_listing_title from public.market_listings where id=new.listing_id;
   insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
   values('marketplace_purchase_request','طلب شراء جديد','هناك عميل مهتم بإعلانك: '||coalesce(v_listing_title,'إعلان'),'marketplace_purchase_requests',new.id::text,'user',new.seller_user_id,jsonb_build_object('listing_id',new.listing_id));
   return new;
  end if;
  if tg_op='UPDATE' and old.status is distinct from new.status then
   select title into v_listing_title from public.market_listings where id=new.listing_id;
   if new.status='accepted' then v_recipient:=new.buyer_user_id; v_title:='تم قبول طلب الشراء'; v_body:='وافق البائع على طلبك: '||coalesce(v_listing_title,'إعلان');
   elsif new.status='rejected' then v_recipient:=new.buyer_user_id; v_title:='تم رفض طلب الشراء'; v_body:='لم يوافق البائع على طلبك: '||coalesce(v_listing_title,'إعلان');
   elsif new.status='completed' then
    insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
    values('marketplace_sale_completed','تم تأكيد إتمام البيع','تم تأكيد إتمام البيع من الطرفين.','marketplace_purchase_requests',new.id::text,'user',new.buyer_user_id,jsonb_build_object('listing_id',new.listing_id)),
          ('marketplace_sale_completed','تم تأكيد إتمام البيع','تم تأكيد إتمام البيع من الطرفين.','marketplace_purchase_requests',new.id::text,'user',new.seller_user_id,jsonb_build_object('listing_id',new.listing_id));
    return new;
   else return new; end if;
   insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
   values('marketplace_request_update',v_title,v_body,'marketplace_purchase_requests',new.id::text,'user',v_recipient,jsonb_build_object('listing_id',new.listing_id));
  end if;
  return new;
 elsif tg_table_name='marketplace_messages' and tg_op='INSERT' then
  select buyer_user_id,seller_user_id into v_buyer,v_seller from public.marketplace_purchase_requests where id=new.request_id;
  v_recipient:=case when new.sender_user_id=v_buyer then v_seller else v_buyer end;
  insert into public.in_app_notifications(event_type,title,body,entity_table,entity_id,audience,recipient_user_id,metadata)
  values('marketplace_new_message','رسالة جديدة في السوق المفتوح',left(new.body,160),'marketplace_purchase_requests',new.request_id::text,'user',v_recipient,jsonb_build_object('message_id',new.id));
  return new;
 end if;
 return coalesce(new,old);
end; $$;
drop trigger if exists marketplace_request_notifications on public.marketplace_purchase_requests;
create trigger marketplace_request_notifications after insert or update of status on public.marketplace_purchase_requests for each row execute function public.marketplace_emit_notification();
drop trigger if exists marketplace_message_notifications on public.marketplace_messages;
create trigger marketplace_message_notifications after insert on public.marketplace_messages for each row execute function public.marketplace_emit_notification();
drop policy if exists "Users read own marketplace notifications" on public.in_app_notifications;
create policy "Users read own marketplace notifications" on public.in_app_notifications for select to authenticated using (audience='user' and recipient_user_id=auth.uid() and event_type like 'marketplace_%');
drop policy if exists "Users mark own marketplace notifications read" on public.in_app_notifications;
create policy "Users mark own marketplace notifications read" on public.in_app_notifications for update to authenticated using (audience='user' and recipient_user_id=auth.uid() and event_type like 'marketplace_%') with check (audience='user' and recipient_user_id=auth.uid() and event_type like 'marketplace_%');