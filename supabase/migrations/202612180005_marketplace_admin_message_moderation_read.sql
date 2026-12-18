drop policy if exists "Marketplace admins read all chat messages" on public.marketplace_messages;
create policy "Marketplace admins read all chat messages"
on public.marketplace_messages for select to authenticated
using ((auth.jwt() -> 'app_metadata' ->> 'role')='admin' and is_dughry_owner_admin());