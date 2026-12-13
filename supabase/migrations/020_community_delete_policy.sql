-- Migration 020: Allow creators to delete their communities

-- 1. Grant table privileges and RLS policy
GRANT DELETE ON public.communities TO authenticated;

DROP POLICY IF EXISTS "Creators can delete communities" ON public.communities;
CREATE POLICY "Creators can delete communities"
ON public.communities
FOR DELETE
TO authenticated
USING (creator_id = (SELECT auth.uid()));

-- 2. Create RPC function for community deletion
CREATE OR REPLACE FUNCTION public.delete_community(p_community_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_creator_id UUID;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- Check if community exists and get creator_id
    SELECT creator_id INTO v_creator_id
    FROM public.communities
    WHERE id = p_community_id;

    IF v_creator_id IS NULL THEN
        RAISE EXCEPTION 'Community not found';
    END IF;

    IF v_creator_id != v_user_id THEN
        RAISE EXCEPTION 'Only the community creator can delete this community';
    END IF;

    -- Delete community (cascades to members, posts, comments, chat_rooms)
    DELETE FROM public.communities WHERE id = p_community_id;
END;
$$;

REVOKE ALL ON FUNCTION public.delete_community(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.delete_community(UUID) TO authenticated;
