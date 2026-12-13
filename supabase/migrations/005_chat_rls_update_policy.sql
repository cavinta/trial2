-- 1
drop policy if exists "Users can update is_read in their rooms" on public.messages;
create policy "Users can update is_read in their rooms"
  on public.messages for update
  to authenticated
  using (
    exists (
      select 1 from public.chat_participants
      where room_id = public.messages.room_id
      and user_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.chat_participants
      where room_id = public.messages.room_id
      and user_id = auth.uid()
    )
  );

-- 2
-- This allows the client to receive the full record on UPDATE events
alter table public.messages replica identity full;

-- 3
grant select on public.chat_participants to authenticated;
grant select on public.chat_rooms to authenticated;
