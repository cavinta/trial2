CREATE OR REPLACE FUNCTION public.create_group_chat(
    group_name TEXT,
    participant_ids UUID[]
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_room_id UUID;
    v_my_id UUID := auth.uid();
    v_participant_id UUID;
begin
    IF v_my_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- 1. Create the group room
    INSERT INTO public.chat_rooms (name, is_group, created_by)
    VALUES (group_name, TRUE, v_my_id)
    RETURNING id INTO v_room_id;

    -- 2. Add the creator as a participant
    INSERT INTO public.chat_participants (room_id, user_id)
    VALUES (v_room_id, v_my_id);

    -- 3. Add other participants
    FOREACH v_participant_id IN ARRAY participant_ids
    LOOP
        -- Avoid adding creator twice if they were included in the list
        IF v_participant_id != v_my_id THEN
            INSERT INTO public.chat_participants (room_id, user_id)
            VALUES (v_room_id, v_participant_id)
            ON CONFLICT DO NOTHING;
        END IF;
    END LOOP;

    RETURN v_room_id;
END;
$$;

-- Grant execution permissions
GRANT EXECUTE ON FUNCTION public.create_group_chat(TEXT, UUID[]) TO authenticated;
