-- 1
create table if not exists public.chat_rooms (
  id uuid primary key default gen_random_uuid(),
  name text, -- Optional name for group chats
  is_group boolean default false,
  last_message_at timestamptz default now(),
  created_at timestamptz default now(),
  created_by uuid references public.profiles(id)
);

-- 2
create table if not exists public.chat_participants (
  room_id uuid references public.chat_rooms(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  joined_at timestamptz default now(),
  primary key (room_id, user_id)
);

-- 3
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  room_id uuid references public.chat_rooms(id) on delete cascade,
  sender_id uuid references public.profiles(id) on delete cascade,
  content text not null,
  message_type text default 'text' check (message_type in ('text', 'image', 'system', 'like')),
  is_read boolean default false,
  created_at timestamptz default now()
);

-- Indexing for performance
create index if not exists messages_room_id_idx on public.messages(room_id);
create index if not exists messages_created_at_idx on public.messages(created_at);
create index if not exists chat_participants_user_id_idx on public.chat_participants(user_id);

-- 4
create or replace function public.update_room_last_message()
returns trigger
language plpgsql
security definer
as $$
begin
  update public.chat_rooms
  set last_message_at = now()
  where id = new.room_id;
  return new;
end;
$$;

create trigger trg_update_room_last_message
  after insert on public.messages
  for each row
  execute function public.update_room_last_message();

-- 5
alter table public.chat_rooms enable row level security;
alter table public.chat_participants enable row level security;
alter table public.messages enable row level security;

-- Rooms: Only participants can view the room
create policy "Participants can view their rooms"
  on public.chat_rooms for select
  to authenticated
  using (
    exists (
      select 1 from public.chat_participants
      where room_id = public.chat_rooms.id
      and user_id = auth.uid()
    )
  );

-- Participants: Users can see who else is in their rooms
create policy "Participants can view other participants in same room"
  on public.chat_participants for select
  to authenticated
  using (
    exists (
      select 1 from public.chat_participants as my_membership
      where my_membership.room_id = public.chat_participants.room_id
      and my_membership.user_id = auth.uid()
    )
  );

-- Participants: Users can add themselves to a room (if they know the ID or it's being created)
create policy "Users can insert their own participation"
  on public.chat_participants for insert
  to authenticated
  with check (auth.uid() = user_id);

-- Messages: Users can see messages in rooms they belong to
create policy "Users can view messages in their rooms"
  on public.messages for select
  to authenticated
  using (
    exists (
      select 1 from public.chat_participants
      where room_id = public.messages.room_id
      and user_id = auth.uid()
    )
  );

-- Messages: Users can send messages to rooms they belong to
create policy "Users can send messages to their rooms"
  on public.messages for insert
  to authenticated
  with check (
    auth.uid() = sender_id
    and exists (
      select 1 from public.chat_participants
      where room_id = public.messages.room_id
      and user_id = auth.uid()
    )
  );

-- 6
-- Update the existing profiles policy to allow searching
drop policy if exists "Users can view all profiles for discovery" on public.profiles;
create policy "Users can view all profiles for discovery"
  on public.profiles for select
  to authenticated
  using (true);

-- 7
create or replace function public.get_or_create_1on1_chat(other_user_id uuid)
returns uuid
language plpgsql
security definer
as $$
declare
  v_room_id uuid;
  v_my_id uuid := auth.uid();
begin
  -- 1. Check if a 1-on-1 room already exists between these two
  select p1.room_id into v_room_id
  from public.chat_participants p1
  join public.chat_participants p2 on p1.room_id = p2.room_id
  join public.chat_rooms r on p1.room_id = r.id
  where p1.user_id = v_my_id
    and p2.user_id = other_user_id
    and r.is_group = false
  limit 1;

  -- 2. If not, create it
  if v_room_id is null then
    insert into public.chat_rooms (is_group, created_by)
    values (false, v_my_id)
    returning id into v_room_id;

    insert into public.chat_participants (room_id, user_id)
    values (v_room_id, v_my_id), (v_room_id, other_user_id);
  end if;

  return v_room_id;
end;
$$;

-- 8
grant select, insert, update on table public.chat_rooms to authenticated;
grant select, insert, delete on table public.chat_participants to authenticated;
grant select, insert, update on table public.messages to authenticated;

grant execute on function public.get_or_create_1on1_chat(uuid) to authenticated;

-- 9
-- Add tables to the supabase_realtime publication to enable Postgres Changes
begin;
  -- Remove if already exists to avoid errors during re-run
  alter publication supabase_realtime drop table if exists public.chat_rooms;
  alter publication supabase_realtime drop table if exists public.messages;

  -- Add tables to publication
  alter publication supabase_realtime add table public.chat_rooms;
  alter publication supabase_realtime add table public.messages;
commit;
