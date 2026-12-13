-- 1
CREATE OR REPLACE FUNCTION public.is_room_participant(
  p_room_id uuid,
  p_user_id uuid DEFAULT auth.uid()
)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.chat_participants
    WHERE room_id = p_room_id
      AND user_id = p_user_id
  );
$$;

-- 2
CREATE OR REPLACE FUNCTION public.add_user_to_room(
  p_room_id uuid,
  p_user_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NULL
     OR NOT public.is_room_participant(p_room_id, auth.uid()) THEN
    RAISE EXCEPTION 'Only room participants can add others';
  END IF;

  INSERT INTO public.chat_participants (room_id, user_id)
  VALUES (p_room_id, p_user_id)
  ON CONFLICT DO NOTHING;
END;
$$;

-- 3
DROP POLICY IF EXISTS "chat_rooms_select_policy" ON public.chat_rooms;
DROP POLICY IF EXISTS "chat_rooms_insert_policy" ON public.chat_rooms;

DROP POLICY IF EXISTS "chat_participants_select_policy" ON public.chat_participants;
DROP POLICY IF EXISTS "chat_participants_insert_policy" ON public.chat_participants;

DROP POLICY IF EXISTS "messages_select_policy" ON public.messages;
DROP POLICY IF EXISTS "messages_insert_policy" ON public.messages;
DROP POLICY IF EXISTS "messages_update_policy" ON public.messages;

-- Remove old policies
DROP POLICY IF EXISTS "Participants can view their rooms" ON public.chat_rooms;
DROP POLICY IF EXISTS "Users can view their own participation" ON public.chat_participants;
DROP POLICY IF EXISTS "Users can view other participants in their rooms" ON public.chat_participants;
DROP POLICY IF EXISTS "Users can view other participants in same room" ON public.chat_participants;
DROP POLICY IF EXISTS "Users can view messages in their rooms" ON public.messages;
DROP POLICY IF EXISTS "Users can send messages to their rooms" ON public.messages;
DROP POLICY IF EXISTS "Users can update is_read in their rooms" ON public.messages;

-- 4
CREATE POLICY "chat_rooms_select_policy"
ON public.chat_rooms
FOR SELECT
TO authenticated
USING (public.is_room_participant(id));

CREATE POLICY "chat_rooms_insert_policy"
ON public.chat_rooms
FOR INSERT
TO authenticated
WITH CHECK (auth.uid() = created_by);

-- 5
CREATE POLICY "chat_participants_select_policy"
ON public.chat_participants
FOR SELECT
TO authenticated
USING (public.is_room_participant(room_id));

CREATE POLICY "chat_participants_insert_policy"
ON public.chat_participants
FOR INSERT
TO authenticated
WITH CHECK (
  auth.uid() = user_id
  OR public.is_room_participant(room_id)
);

-- 6
CREATE POLICY "messages_select_policy"
ON public.messages
FOR SELECT
TO authenticated
USING (public.is_room_participant(room_id));

CREATE POLICY "messages_insert_policy"
ON public.messages
FOR INSERT
TO authenticated
WITH CHECK (
  auth.uid() = sender_id
  AND public.is_room_participant(room_id)
);

CREATE POLICY "messages_update_policy"
ON public.messages
FOR UPDATE
TO authenticated
USING (public.is_room_participant(room_id))
WITH CHECK (public.is_room_participant(room_id));

-- 7
GRANT SELECT, INSERT, UPDATE
ON public.chat_rooms TO authenticated;

GRANT SELECT, INSERT, DELETE
ON public.chat_participants TO authenticated;

GRANT SELECT, INSERT, UPDATE
ON public.messages TO authenticated;

GRANT EXECUTE ON FUNCTION public.is_room_participant(uuid, uuid)
TO authenticated;

GRANT EXECUTE ON FUNCTION public.add_user_to_room(uuid, uuid)
TO authenticated;
