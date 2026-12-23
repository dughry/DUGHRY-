-- Allow marketplace buyer/seller chat as soon as a purchase request exists.
-- Messages remain scoped to the two participants and trigger the existing in-app notification.
drop policy if exists "Marketplace participants read chat" on public.marketplace_messages;
create policy "Marketplace participants read chat"
on public.marketplace_messages
for select to authenticated
using (
  exists (
    select 1
    from public.marketplace_purchase_requests r
    where r.id = request_id
      and auth.uid() in (r.buyer_user_id, r.seller_user_id)
      and r.status in ('pending', 'accepted', 'completed')
  )
);

drop policy if exists "Marketplace participants send chat" on public.marketplace_messages;
create policy "Marketplace participants send chat"
on public.marketplace_messages
for insert to authenticated
with check (
  sender_user_id = auth.uid()
  and exists (
    select 1
    from public.marketplace_purchase_requests r
    where r.id = request_id
      and auth.uid() in (r.buyer_user_id, r.seller_user_id)
      and r.status in ('pending', 'accepted', 'completed')
  )
);
