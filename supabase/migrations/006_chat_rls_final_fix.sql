-- 1
drop policy if exists "Participants can view other participants in same room" on public.chat_participants;
drop policy if exists "Users can see their own participation" on public.chat_participants;
drop policy if exists "Users can see others in their rooms" on public.chat_participants;

-- Base policy: You can always see your own participation
create policy "Users can view their own participation"
  on public.chat_participants for select
  to authenticated
  using (auth.uid() = user_id);

-- Policy to see others: You can see any participant in a room you belong to
-- We use a subquery on chat_participants but filter it by the current user
-- To avoid recursion, we use a simple check that doesn't trigger the same policy
create policy "Users can view other participants in their rooms"
  on public.chat_participants for select
  to authenticated
  using (
    room_id in (
      select p.room_id
      from public.chat_participants p
      where p.user_id = auth.uid()
    )
  );

-- 2
drop policy if exists "Participants can view their rooms" on public.chat_rooms;
create policy "Participants can view their rooms"
  on public.chat_rooms for select
  to authenticated
  using (
    id in (
      select p.room_id
      from public.chat_participants p
      where p.user_id = auth.uid()
    )
  );

-- 3
drop policy if exists "Users can view messages in their rooms" on public.messages;
create policy "Users can view messages in their rooms"
  on public.messages for select
  to authenticated
  using (
    room_id in (
      select p.room_id
      from public.chat_participants p
      where p.user_id = auth.uid()
    )
  );

drop policy if exists "Users can send messages to their rooms" on public.messages;
create policy "Users can send messages to their rooms"
  on public.messages for insert
  to authenticated
  with check (
    auth.uid() = sender_id
    and room_id in (
      select p.room_id
      from public.chat_participants p
      where p.user_id = auth.uid()
    )
  );

-- 4
alter table public.messages replica identity full;
alter table public.chat_rooms replica identity full;
