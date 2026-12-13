-- Enforce mutual contacts for 1-on-1 chats
create or replace function public.get_or_create_1on1_chat(other_user_id uuid)
returns uuid
language plpgsql
security definer
as $$
declare
  v_room_id uuid;
  v_my_id uuid := auth.uid();
  v_is_mutual boolean;
begin
  if v_my_id is null then
    raise exception 'Not authenticated';
  end if;

  if v_my_id = other_user_id then
    raise exception 'Cannot create a chat with yourself';
  end if;

  -- Check if they are mutual contacts
  select exists (
    select 1 from public.contacts c1
    join public.contacts c2 on c1.user_id = c2.contact_id and c1.contact_id = c2.user_id
    where c1.user_id = v_my_id and c1.contact_id = other_user_id
  ) into v_is_mutual;

  if not v_is_mutual then
    raise exception 'You must both be contacts to start a private chat. Request pending or not sent.';
  end if;

  -- 1. Check if a 1-on-1 room already exists
  select r.id into v_room_id
  from public.chat_rooms r
  where r.is_group = false
    and exists (select 1 from public.chat_participants p where p.room_id = r.id and p.user_id = v_my_id)
    and exists (select 1 from public.chat_participants p where p.room_id = r.id and p.user_id = other_user_id)
    and (select count(*) from public.chat_participants p where p.room_id = r.id) = 2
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
