create extension if not exists pgcrypto;

create table if not exists public.users (
  id uuid primary key references auth.users (id) on delete cascade,
  username text unique,
  display_name text not null default 'New user',
  avatar_url text,
  bio text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.contacts (
  owner_id uuid not null references public.users (id) on delete cascade,
  contact_id uuid not null references public.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (owner_id, contact_id),
  check (owner_id <> contact_id)
);

create table if not exists public.chats (
  id uuid primary key default gen_random_uuid(),
  type text not null check (type in ('direct', 'group', 'channel')),
  title text,
  created_by uuid not null references public.users (id),
  is_public boolean not null default false,
  disappearing_messages_seconds integer
    check (
      disappearing_messages_seconds is null
      or disappearing_messages_seconds in (86400, 604800, 7776000)
    ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (type = 'channel' or is_public = false)
);

create table if not exists public.chat_members (
  chat_id uuid not null references public.chats (id) on delete cascade,
  user_id uuid not null references public.users (id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'admin', 'member')),
  joined_at timestamptz not null default now(),
  primary key (chat_id, user_id)
);

create table if not exists public.bots (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.users (id) on delete cascade,
  name text not null,
  username text not null unique,
  webhook_url text,
  webhook_secret text,
  enabled boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  chat_id uuid not null references public.chats (id) on delete cascade,
  sender_id uuid references public.users (id) on delete set null,
  bot_id uuid references public.bots (id) on delete set null,
  message_type text not null default 'text'
    check (message_type in ('text', 'image', 'video', 'file', 'audio', 'system')),
  body text,
  attachment_path text,
  attachment_name text,
  attachment_size bigint check (attachment_size is null or attachment_size >= 0),
  mime_type text,
  duration_ms integer check (duration_ms is null or duration_ms >= 0),
  reply_to_id uuid references public.messages (id) on delete set null,
  pinned_at timestamptz,
  pinned_by uuid references public.users (id) on delete set null,
  created_at timestamptz not null default now(),
  edited_at timestamptz,
  check (sender_id is not null or bot_id is not null),
  check (body is not null or attachment_path is not null or message_type = 'system')
);

create table if not exists public.message_receipts (
  message_id uuid not null references public.messages (id) on delete cascade,
  user_id uuid not null references public.users (id) on delete cascade,
  delivered_at timestamptz,
  read_at timestamptz,
  primary key (message_id, user_id)
);

create table if not exists public.stories (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users (id) on delete cascade,
  story_type text not null check (story_type in ('text', 'image')),
  body text,
  media_path text,
  background_color text,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '24 hours'),
  check (expires_at > created_at and expires_at <= created_at + interval '24 hours'),
  check (
    (story_type = 'text' and body is not null)
    or (story_type = 'image' and media_path is not null)
  )
);

create table if not exists public.story_views (
  story_id uuid not null references public.stories (id) on delete cascade,
  viewer_id uuid not null references public.users (id) on delete cascade,
  viewed_at timestamptz not null default now(),
  primary key (story_id, viewer_id)
);

create table if not exists public.reactions (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.messages (id) on delete cascade,
  user_id uuid not null references public.users (id) on delete cascade,
  emoji text not null check (char_length(emoji) between 1 and 16),
  created_at timestamptz not null default now(),
  unique (message_id, user_id, emoji)
);

create index if not exists chat_members_user_id_idx
  on public.chat_members (user_id, chat_id);
create index if not exists messages_chat_created_idx
  on public.messages (chat_id, created_at desc);
create index if not exists messages_reply_to_idx
  on public.messages (reply_to_id);
create index if not exists receipts_user_id_idx
  on public.message_receipts (user_id, message_id);
create index if not exists stories_user_expiry_idx
  on public.stories (user_id, expires_at desc);
create index if not exists stories_expiry_idx
  on public.stories (expires_at);
create index if not exists reactions_message_id_idx
  on public.reactions (message_id);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists users_set_updated_at on public.users;
create trigger users_set_updated_at
before update on public.users
for each row execute function public.set_updated_at();

drop trigger if exists chats_set_updated_at on public.chats;
create trigger chats_set_updated_at
before update on public.chats
for each row execute function public.set_updated_at();

drop trigger if exists bots_set_updated_at on public.bots;
create trigger bots_set_updated_at
before update on public.bots
for each row execute function public.set_updated_at();

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.users (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(new.raw_user_meta_data ->> 'display_name', ''),
      nullif(split_part(coalesce(new.email, new.phone, 'New user'), '@', 1), ''),
      'New user'
    )
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_auth_user();

create or replace function public.is_chat_member(p_chat_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.chat_members cm
    where cm.chat_id = p_chat_id
      and cm.user_id = (select auth.uid())
  );
$$;

create or replace function public.has_chat_role(
  p_chat_id uuid,
  p_roles text[]
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.chat_members cm
    where cm.chat_id = p_chat_id
      and cm.user_id = (select auth.uid())
      and cm.role = any (p_roles)
  );
$$;

create or replace function public.is_chat_creator(p_chat_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.chats c
    where c.id = p_chat_id
      and c.created_by = (select auth.uid())
  );
$$;

revoke all on function public.is_chat_member(uuid) from public, anon;
revoke all on function public.has_chat_role(uuid, text[]) from public, anon;
revoke all on function public.is_chat_creator(uuid) from public, anon;
grant execute on function public.is_chat_member(uuid) to authenticated;
grant execute on function public.has_chat_role(uuid, text[]) to authenticated;
grant execute on function public.is_chat_creator(uuid) to authenticated;

alter table public.users enable row level security;
alter table public.contacts enable row level security;
alter table public.chats enable row level security;
alter table public.chat_members enable row level security;
alter table public.messages enable row level security;
alter table public.message_receipts enable row level security;
alter table public.stories enable row level security;
alter table public.story_views enable row level security;
alter table public.reactions enable row level security;
alter table public.bots enable row level security;

drop policy if exists "Authenticated users can view profiles" on public.users;
create policy "Authenticated users can view profiles"
on public.users for select to authenticated
using (true);

drop policy if exists "Users can update their profile" on public.users;
create policy "Users can update their profile"
on public.users for update to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

drop policy if exists "Users can view their contacts" on public.contacts;
create policy "Users can view their contacts"
on public.contacts for select to authenticated
using (owner_id = (select auth.uid()));

drop policy if exists "Users can add their contacts" on public.contacts;
create policy "Users can add their contacts"
on public.contacts for insert to authenticated
with check (owner_id = (select auth.uid()));

drop policy if exists "Users can remove their contacts" on public.contacts;
create policy "Users can remove their contacts"
on public.contacts for delete to authenticated
using (owner_id = (select auth.uid()));

drop policy if exists "Members can view chats and public channels" on public.chats;
create policy "Members can view chats and public channels"
on public.chats for select to authenticated
using (
  public.is_chat_member(id)
  or public.is_chat_creator(id)
  or (type = 'channel' and is_public)
);

drop policy if exists "Users can create chats" on public.chats;
create policy "Users can create chats"
on public.chats for insert to authenticated
with check (created_by = (select auth.uid()));

drop policy if exists "Chat admins can update chats" on public.chats;
create policy "Chat admins can update chats"
on public.chats for update to authenticated
using (public.has_chat_role(id, array['owner', 'admin']))
with check (public.has_chat_role(id, array['owner', 'admin']));

drop policy if exists "Chat members can view membership" on public.chat_members;
create policy "Chat members can view membership"
on public.chat_members for select to authenticated
using (
  user_id = (select auth.uid())
  or public.is_chat_member(chat_id)
);

drop policy if exists "Creators and admins can add members" on public.chat_members;
create policy "Creators and admins can add members"
on public.chat_members for insert to authenticated
with check (
  public.is_chat_creator(chat_id)
  or public.has_chat_role(chat_id, array['owner', 'admin'])
  or (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.chats c
      where c.id = chat_id and c.type = 'channel' and c.is_public
    )
  )
);

drop policy if exists "Members can leave and admins can remove members" on public.chat_members;
create policy "Members can leave and admins can remove members"
on public.chat_members for delete to authenticated
using (
  user_id = (select auth.uid())
  or public.has_chat_role(chat_id, array['owner', 'admin'])
);

drop policy if exists "Chat members can view messages" on public.messages;
create policy "Chat members can view messages"
on public.messages for select to authenticated
using (
  public.is_chat_member(chat_id)
  and exists (
    select 1 from public.chats c
    where c.id = messages.chat_id
      and (
        c.disappearing_messages_seconds is null
        or messages.created_at >= now()
          - make_interval(secs => c.disappearing_messages_seconds)
      )
  )
);

drop policy if exists "Members can send their own messages" on public.messages;
create policy "Members can send their own messages"
on public.messages for insert to authenticated
with check (
  sender_id = (select auth.uid())
  and bot_id is null
  and public.is_chat_member(chat_id)
);

drop policy if exists "Authors can edit their own messages" on public.messages;
create policy "Authors can edit their own messages"
on public.messages for update to authenticated
using (sender_id = (select auth.uid()))
with check (
  sender_id = (select auth.uid())
  and bot_id is null
  and public.is_chat_member(chat_id)
);

drop policy if exists "Authors and admins can delete messages" on public.messages;
create policy "Authors and admins can delete messages"
on public.messages for delete to authenticated
using (
  sender_id = (select auth.uid())
  or public.has_chat_role(chat_id, array['owner', 'admin'])
);

drop policy if exists "Participants can view message receipts" on public.message_receipts;
create policy "Participants can view message receipts"
on public.message_receipts for select to authenticated
using (
  user_id = (select auth.uid())
  or exists (
    select 1 from public.messages m
    where m.id = message_id
      and m.sender_id = (select auth.uid())
      and public.is_chat_member(m.chat_id)
  )
);

drop policy if exists "Recipients can create their receipts" on public.message_receipts;
create policy "Recipients can create their receipts"
on public.message_receipts for insert to authenticated
with check (
  user_id = (select auth.uid())
  and exists (
    select 1 from public.messages m
    where m.id = message_id
      and m.sender_id <> (select auth.uid())
      and public.is_chat_member(m.chat_id)
  )
);

drop policy if exists "Recipients can update their receipts" on public.message_receipts;
create policy "Recipients can update their receipts"
on public.message_receipts for update to authenticated
using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

drop policy if exists "Contacts can view unexpired stories" on public.stories;
create policy "Contacts can view unexpired stories"
on public.stories for select to authenticated
using (
  expires_at > now()
  and (
    user_id = (select auth.uid())
    or exists (
      select 1 from public.contacts c
      where c.owner_id = (select auth.uid())
        and c.contact_id = stories.user_id
    )
  )
);

drop policy if exists "Users can create their stories" on public.stories;
create policy "Users can create their stories"
on public.stories for insert to authenticated
with check (user_id = (select auth.uid()));

drop policy if exists "Users can update their stories" on public.stories;
create policy "Users can update their stories"
on public.stories for update to authenticated
using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

drop policy if exists "Users can delete their stories" on public.stories;
create policy "Users can delete their stories"
on public.stories for delete to authenticated
using (user_id = (select auth.uid()));

drop policy if exists "Story owners can view story views" on public.story_views;
create policy "Story owners can view story views"
on public.story_views for select to authenticated
using (
  exists (
    select 1 from public.stories s
    where s.id = story_id and s.user_id = (select auth.uid())
  )
);

drop policy if exists "Users can record views of contacts stories" on public.story_views;
create policy "Users can record views of contacts stories"
on public.story_views for insert to authenticated
with check (
  viewer_id = (select auth.uid())
  and exists (
    select 1 from public.stories s
    where s.id = story_id
      and s.user_id <> (select auth.uid())
      and s.expires_at > now()
  )
);

drop policy if exists "Chat members can view reactions" on public.reactions;
create policy "Chat members can view reactions"
on public.reactions for select to authenticated
using (
  exists (
    select 1 from public.messages m
    where m.id = message_id
      and public.is_chat_member(m.chat_id)
  )
);

drop policy if exists "Members can add their reactions" on public.reactions;
create policy "Members can add their reactions"
on public.reactions for insert to authenticated
with check (
  user_id = (select auth.uid())
  and exists (
    select 1 from public.messages m
    where m.id = message_id
      and public.is_chat_member(m.chat_id)
  )
);

drop policy if exists "Users can remove their reactions" on public.reactions;
create policy "Users can remove their reactions"
on public.reactions for delete to authenticated
using (user_id = (select auth.uid()));

insert into storage.buckets (id, name, public, file_size_limit)
values ('chat-attachments', 'chat-attachments', false, 104857600)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public, file_size_limit)
values ('story-media', 'story-media', false, 52428800)
on conflict (id) do nothing;

drop policy if exists "Members can view chat attachments" on storage.objects;
create policy "Members can view chat attachments"
on storage.objects for select to authenticated
using (
  bucket_id = 'chat-attachments'
  and public.is_chat_member(((storage.foldername(name))[1])::uuid)
);

drop policy if exists "Members can upload their own chat attachments" on storage.objects;
create policy "Members can upload their own chat attachments"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'chat-attachments'
  and (storage.foldername(name))[2] = (select auth.uid())::text
  and public.is_chat_member(((storage.foldername(name))[1])::uuid)
);

drop policy if exists "Uploaders can delete their chat attachments" on storage.objects;
create policy "Uploaders can delete their chat attachments"
on storage.objects for delete to authenticated
using (
  bucket_id = 'chat-attachments'
  and (storage.foldername(name))[2] = (select auth.uid())::text
);

drop policy if exists "Contacts can view story media" on storage.objects;
create policy "Contacts can view story media"
on storage.objects for select to authenticated
using (
  bucket_id = 'story-media'
  and exists (
    select 1 from public.stories s
    where s.media_path = name
      and s.expires_at > now()
      and (
        s.user_id = (select auth.uid())
        or exists (
          select 1 from public.contacts c
          where c.owner_id = (select auth.uid())
            and c.contact_id = s.user_id
        )
      )
  )
);

drop policy if exists "Users can upload their story media" on storage.objects;
create policy "Users can upload their story media"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'story-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Users can delete their story media" on storage.objects;
create policy "Users can delete their story media"
on storage.objects for delete to authenticated
using (
  bucket_id = 'story-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create or replace function public.cleanup_expired_content()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.messages m
  using public.chats c
  where c.id = m.chat_id
    and c.disappearing_messages_seconds is not null
    and m.created_at < now()
      - make_interval(secs => c.disappearing_messages_seconds);

  delete from public.stories
  where expires_at <= now();
end;
$$;

revoke all on function public.cleanup_expired_content() from public, anon, authenticated;
grant execute on function public.cleanup_expired_content() to service_role;

do $$
declare
  table_name text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach table_name in array array[
      'chats',
      'chat_members',
      'messages',
      'message_receipts',
      'stories',
      'story_views',
      'reactions'
    ]
    loop
      if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'public'
          and tablename = table_name
      ) then
        execute format('alter publication supabase_realtime add table public.%I', table_name);
      end if;
    end loop;
  end if;
end;
$$;
