-- Two-way private messaging for homepage advertisements.
create table if not exists public.homepage_ad_conversations (
  id uuid primary key default gen_random_uuid(),
  ad_id uuid not null references public.homepage_ads(id) on delete cascade,
  customer_user_id uuid not null references auth.users(id) on delete restrict,
  provider_user_id uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  last_message_at timestamptz not null default now(),
  constraint homepage_ad_conversation_participants_differ
    check (customer_user_id <> provider_user_id),
  constraint homepage_ad_conversation_unique
    unique (ad_id, customer_user_id)
);
create index if not exists homepage_ad_conversations_provider_idx
  on public.homepage_ad_conversations(provider_user_id, last_message_at desc);
create table if not exists public.homepage_ad_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null
    references public.homepage_ad_conversations(id) on delete cascade,
  sender_user_id uuid not null references auth.users(id) on delete restrict,
  body text not null check (char_length(btrim(body)) between 1 and 3000),
  created_at timestamptz not null default now()
);
create index if not exists homepage_ad_messages_conversation_idx
  on public.homepage_ad_messages(conversation_id, created_at);

alter table public.homepage_ad_conversations enable row level security;
alter table public.homepage_ad_messages enable row level security;
revoke all on public.homepage_ad_conversations from anon, authenticated;
revoke all on public.homepage_ad_messages from anon, authenticated;
grant select on public.homepage_ad_conversations to authenticated;
grant select, insert on public.homepage_ad_messages to authenticated;

drop policy if exists "Homepage ad participants read conversations"
  on public.homepage_ad_conversations;
create policy "Homepage ad participants read conversations"
  on public.homepage_ad_conversations for select to authenticated
  using (auth.uid() in (customer_user_id, provider_user_id));

drop policy if exists "Homepage ad participants read messages"
  on public.homepage_ad_messages;
create policy "Homepage ad participants read messages"
  on public.homepage_ad_messages for select to authenticated
  using (exists (
    select 1 from public.homepage_ad_conversations c
    where c.id = conversation_id
      and auth.uid() in (c.customer_user_id, c.provider_user_id)
  ));

drop policy if exists "Homepage ad participants send messages"
  on public.homepage_ad_messages;
create policy "Homepage ad participants send messages"
  on public.homepage_ad_messages for insert to authenticated
  with check (
    sender_user_id = auth.uid()
    and exists (
      select 1 from public.homepage_ad_conversations c
      where c.id = conversation_id
        and auth.uid() in (c.customer_user_id, c.provider_user_id)
    )
  );

create or replace function public.homepage_ad_open_conversation(p_ad_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_ad public.homepage_ads%rowtype;
  v_provider_user_id uuid;
  v_conversation_id uuid;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول أولاً';
  end if;

  select * into v_ad
  from public.homepage_ads
  where id = p_ad_id and is_active = true;

  if not found or v_ad.target_provider_id is null then
    raise exception 'الإعلان أو مقدم الخدمة غير متاح حالياً';
  end if;

  select rr.user_id into v_provider_user_id
  from public.registration_requests rr
  where rr.id = v_ad.target_provider_id
    and rr.status = 'active'
  limit 1;

  if v_provider_user_id is null then
    raise exception 'حساب مقدم الخدمة غير مرتبط بالإعلان';
  end if;

  if auth.uid() = v_provider_user_id then
    select c.id into v_conversation_id
    from public.homepage_ad_conversations c
    where c.ad_id = p_ad_id and c.provider_user_id = auth.uid()
    order by c.last_message_at desc
    limit 1;

    if v_conversation_id is null then
      raise exception 'لا توجد رسائل واردة على هذا الإعلان حتى الآن';
    end if;
    return v_conversation_id;
  end if;

  insert into public.homepage_ad_conversations(
    ad_id, customer_user_id, provider_user_id
  )
  values (p_ad_id, auth.uid(), v_provider_user_id)
  on conflict (ad_id, customer_user_id)
  do update set ad_id = excluded.ad_id
  returning id into v_conversation_id;

  return v_conversation_id;
end;
$$;

revoke all on function public.homepage_ad_open_conversation(uuid) from public;
grant execute on function public.homepage_ad_open_conversation(uuid) to authenticated;

create or replace function public.homepage_ad_touch_conversation()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.homepage_ad_conversations
  set last_message_at = new.created_at
  where id = new.conversation_id;
  return new;
end;
$$;
drop trigger if exists homepage_ad_messages_touch_conversation
  on public.homepage_ad_messages;
create trigger homepage_ad_messages_touch_conversation
  after insert on public.homepage_ad_messages
  for each row execute function public.homepage_ad_touch_conversation();
