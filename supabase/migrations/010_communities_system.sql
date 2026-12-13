ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS avatar_url TEXT;

-- 1
CREATE TABLE IF NOT EXISTS public.communities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL UNIQUE,
    description TEXT,
    type TEXT NOT NULL CHECK (type IN ('Public', 'Restricted', 'Private')),
    is_mature BOOLEAN NOT NULL DEFAULT FALSE,
    topics TEXT[] NOT NULL DEFAULT '{}',
    creator_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS communities_creator_id_idx
ON public.communities(creator_id);

CREATE INDEX IF NOT EXISTS communities_name_idx
ON public.communities(name);

-- 2
CREATE TABLE IF NOT EXISTS public.community_members (
    community_id UUID NOT NULL
        REFERENCES public.communities(id) ON DELETE CASCADE,
    user_id UUID NOT NULL
        REFERENCES public.profiles(id) ON DELETE CASCADE,
    role TEXT NOT NULL CHECK (role IN ('creator', 'moderator', 'member')),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (community_id, user_id)
);

CREATE INDEX IF NOT EXISTS community_members_user_id_idx
ON public.community_members(user_id);

-- 3
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_communities_updated_at
ON public.communities;

CREATE TRIGGER trg_communities_updated_at
BEFORE UPDATE ON public.communities
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

-- 4
ALTER TABLE public.communities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_members ENABLE ROW LEVEL SECURITY;

-- 5
DROP POLICY IF EXISTS "Anyone can view public and restricted communities"
ON public.communities;

DROP POLICY IF EXISTS "Members can view private communities"
ON public.communities;

DROP POLICY IF EXISTS "Users can create communities"
ON public.communities;

DROP POLICY IF EXISTS "Creators can update communities"
ON public.communities;

CREATE POLICY "Anyone can view public and restricted communities"
ON public.communities
FOR SELECT
TO anon, authenticated
USING (
    type IN ('Public', 'Restricted')
    OR creator_id = (SELECT auth.uid())
);

CREATE POLICY "Members can view private communities"
ON public.communities
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.community_members cm
        WHERE cm.community_id = id
        AND cm.user_id = (SELECT auth.uid())
    )
);

CREATE POLICY "Users can create communities"
ON public.communities
FOR INSERT
TO authenticated
WITH CHECK (
    creator_id = (SELECT auth.uid())
);

CREATE POLICY "Creators can update communities"
ON public.communities
FOR UPDATE
TO authenticated
USING (
    creator_id = (SELECT auth.uid())
)
WITH CHECK (
    creator_id = (SELECT auth.uid())
);

-- 6
DROP POLICY IF EXISTS "Members can view community membership"
ON public.community_members;

DROP POLICY IF EXISTS "Users can join communities"
ON public.community_members;

DROP POLICY IF EXISTS "Members can leave communities"
ON public.community_members;

CREATE POLICY "Members can view community membership"
ON public.community_members
FOR SELECT
TO authenticated
USING (TRUE);

CREATE POLICY "Users can join communities"
ON public.community_members
FOR INSERT
TO authenticated
WITH CHECK (
    user_id = (SELECT auth.uid())
);

CREATE POLICY "Members can leave communities"
ON public.community_members
FOR DELETE
TO authenticated
USING (
    user_id = (SELECT auth.uid())
);

-- 7
-- Automatically adds creator as community member
CREATE OR REPLACE FUNCTION public.create_community(
    p_name TEXT,
    p_description TEXT,
    p_type TEXT,
    p_is_mature BOOLEAN,
    p_topics TEXT[]
)
RETURNS UUID
LANGUAGE PLPGSQL
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_community_id UUID;
    v_user_id UUID := auth.uid();
BEGIN

    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    IF p_type NOT IN ('Public', 'Restricted', 'Private') THEN
        RAISE EXCEPTION 'Invalid community type';
    END IF;

    INSERT INTO public.communities (
        name,
        description,
        type,
        is_mature,
        topics,
        creator_id
    )
    VALUES (
        TRIM(p_name),
        p_description,
        p_type,
        COALESCE(p_is_mature, FALSE),
        COALESCE(p_topics, '{}'),
        v_user_id
    )
    RETURNING id INTO v_community_id;

    INSERT INTO public.community_members (
        community_id,
        user_id,
        role
    )
    VALUES (
        v_community_id,
        v_user_id,
        'creator'
    );

    RETURN v_community_id;

END;
$$;

REVOKE ALL ON FUNCTION public.create_community(
    TEXT, TEXT, TEXT, BOOLEAN, TEXT[]
) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.create_community(
    TEXT, TEXT, TEXT, BOOLEAN, TEXT[]
) TO authenticated;

-- 8
CREATE TABLE IF NOT EXISTS public.posts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID REFERENCES public.communities(id) ON DELETE CASCADE,
    author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    body_text TEXT,
    image_url TEXT,
    post_type TEXT NOT NULL DEFAULT 'text'
        CHECK (post_type IN ('text', 'photo', 'video', 'link', 'poll')),
    link_url TEXT,
    poll_options TEXT[],
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS posts_community_id_idx
ON public.posts(community_id);

CREATE INDEX IF NOT EXISTS posts_author_id_idx
ON public.posts(author_id);

-- 9
CREATE TABLE IF NOT EXISTS public.post_upvotes (
    post_id UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (post_id, user_id)
);

-- 10
CREATE TABLE IF NOT EXISTS public.post_poll_votes (
    post_id UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    option_index INT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (post_id, user_id)
);

ALTER TABLE public.post_poll_votes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can view poll results"
ON public.post_poll_votes;

DROP POLICY IF EXISTS "Authenticated users can vote"
ON public.post_poll_votes;

DROP POLICY IF EXISTS "Users can change their vote"
ON public.post_poll_votes;

DROP POLICY IF EXISTS "Users can remove their vote"
ON public.post_poll_votes;

CREATE POLICY "Anyone can view poll results"
ON public.post_poll_votes
FOR SELECT
TO anon, authenticated
USING (TRUE);

CREATE POLICY "Authenticated users can vote"
ON public.post_poll_votes
FOR INSERT
TO authenticated
WITH CHECK (
    user_id = (SELECT auth.uid())
);

CREATE POLICY "Users can change their vote"
ON public.post_poll_votes
FOR UPDATE
TO authenticated
USING (
    user_id = (SELECT auth.uid())
)
WITH CHECK (
    user_id = (SELECT auth.uid())
);

CREATE POLICY "Users can remove their vote"
ON public.post_poll_votes
FOR DELETE
TO authenticated
USING (
    user_id = (SELECT auth.uid())
);

-- 11
CREATE TABLE IF NOT EXISTS public.comments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    post_id UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
    author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    parent_id UUID REFERENCES public.comments(id) ON DELETE CASCADE,
    body_text TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS comments_post_id_idx
ON public.comments(post_id);

CREATE INDEX IF NOT EXISTS comments_parent_id_idx
ON public.comments(parent_id);

-- 12
-- Remove the existing function to allow changing its return columns
DROP FUNCTION IF EXISTS public.get_home_feed(INTEGER, INTEGER);

CREATE OR REPLACE FUNCTION public.get_home_feed(
    p_limit INT DEFAULT 20,
    p_offset INT DEFAULT 0
)
RETURNS TABLE (
    id UUID,
    community_id UUID,
    community_name TEXT,
    author_id UUID,
    author_name TEXT,
    author_username TEXT,
    author_avatar_url TEXT,
    title TEXT,
    body_text TEXT,
    image_url TEXT,
    post_type TEXT,
    link_url TEXT,
    poll_options TEXT[],
    poll_results JSONB,
    user_poll_vote INT,
    upvotes_count BIGINT,
    user_has_upvoted BOOLEAN,
    user_is_member BOOLEAN,
    comments_count BIGINT,
    created_at TIMESTAMPTZ
)
LANGUAGE PLPGSQL
SECURITY DEFINER
SET search_path = 'public'
AS $$
BEGIN
    RETURN QUERY
    SELECT
        p.id,
        p.community_id,
        COALESCE(c.name, 'Public Feed')::TEXT as community_name,
        p.author_id,
        COALESCE(pr.first_name || ' ' || pr.last_name, 'Unknown User')::TEXT as author_name,
        COALESCE(pr.username, 'unknown')::TEXT as author_username,
        COALESCE(pr.avatar_url, '')::TEXT as author_avatar_url,
        p.title,
        p.body_text,
        p.image_url,
        p.post_type,
        p.link_url,
        p.poll_options,

        (
            SELECT jsonb_object_agg(v.option_index, v.vote_count)
            FROM (
                SELECT
                    pv.option_index,
                    COUNT(*) AS vote_count
                FROM public.post_poll_votes pv
                WHERE pv.post_id = p.id
                GROUP BY pv.option_index
            ) v
        ) as poll_results,

        (
            SELECT pv.option_index
            FROM public.post_poll_votes pv
            WHERE pv.post_id = p.id
            AND pv.user_id = auth.uid()
        )::INT as user_poll_vote,

        COUNT(DISTINCT u.user_id)::BIGINT as upvotes_count,

        EXISTS (
            SELECT 1
            FROM public.post_upvotes pu
            WHERE pu.post_id = p.id
            AND pu.user_id = auth.uid()
        ) as user_has_upvoted,

        EXISTS (
            SELECT 1
            FROM public.community_members cm
            WHERE cm.community_id = p.community_id
            AND cm.user_id = auth.uid()
        ) as user_is_member,

        COUNT(DISTINCT com.id)::BIGINT as comments_count,
        p.created_at

    FROM public.posts p
    LEFT JOIN public.communities c ON p.community_id = c.id
    LEFT JOIN public.profiles pr ON p.author_id = pr.id
    LEFT JOIN public.post_upvotes u ON p.id = u.post_id
    LEFT JOIN public.comments com ON p.id = com.post_id

    -- Filter: Show global posts OR Public/Restricted communities OR communities I joined
    WHERE (
        p.community_id IS NULL
        OR c.type IN ('Public', 'Restricted')
        OR EXISTS (
            SELECT 1 FROM public.community_members cm
            WHERE cm.community_id = p.community_id AND cm.user_id = auth.uid()
        )
    )

    GROUP BY
        p.id, p.community_id, c.name, c.type, p.author_id, pr.first_name, pr.last_name, pr.username, pr.avatar_url,
        p.title, p.body_text, p.image_url, p.post_type, p.link_url, p.poll_options, p.created_at

    ORDER BY p.created_at DESC
    LIMIT GREATEST(1, LEAST(p_limit, 100))
    OFFSET GREATEST(p_offset, 0);

END;
$$;

GRANT EXECUTE ON FUNCTION public.get_home_feed(INT, INT)
TO anon, authenticated;

-- 13
CREATE OR REPLACE FUNCTION public.toggle_post_upvote(
    p_post_id UUID
)
RETURNS BOOLEAN
LANGUAGE PLPGSQL
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_exists BOOLEAN;
BEGIN

    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.post_upvotes
        WHERE post_id = p_post_id
        AND user_id = auth.uid()
    )
    INTO v_exists;

    IF v_exists THEN

        DELETE FROM public.post_upvotes
        WHERE post_id = p_post_id
        AND user_id = auth.uid();

        RETURN FALSE;

    ELSE

        INSERT INTO public.post_upvotes (
            post_id,
            user_id
        )
        VALUES (
            p_post_id,
            auth.uid()
        );

        RETURN TRUE;

    END IF;

END;
$$;

REVOKE ALL ON FUNCTION public.toggle_post_upvote(UUID)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.toggle_post_upvote(UUID)
TO authenticated;

-- 14
CREATE OR REPLACE FUNCTION public.cast_poll_vote(
    p_post_id UUID,
    p_option_index INT
)
RETURNS VOID
LANGUAGE PLPGSQL
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_options TEXT[];
BEGIN

    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    SELECT poll_options
    INTO v_options
    FROM public.posts
    WHERE id = p_post_id
    AND post_type = 'poll';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Poll not found';
    END IF;

    IF p_option_index < 0
       OR p_option_index >= COALESCE(array_length(v_options, 1), 0) THEN
        RAISE EXCEPTION 'Invalid poll option';
    END IF;

    INSERT INTO public.post_poll_votes (
        post_id,
        user_id,
        option_index
    )
    VALUES (
        p_post_id,
        auth.uid(),
        p_option_index
    )
    ON CONFLICT (post_id, user_id)
    DO UPDATE SET option_index = EXCLUDED.option_index;

END;
$$;

REVOKE ALL ON FUNCTION public.cast_poll_vote(UUID, INT)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.cast_poll_vote(UUID, INT)
TO authenticated;

-- 15
INSERT INTO storage.buckets (
    id,
    name,
    public
)
VALUES (
    'community-attachments',
    'community-attachments',
    TRUE
)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Anyone can view post attachments"
ON storage.objects;

DROP POLICY IF EXISTS "Authenticated users can upload post attachments"
ON storage.objects;

CREATE POLICY "Anyone can view post attachments"
ON storage.objects
FOR SELECT
USING (
    bucket_id = 'community-attachments'
);

CREATE POLICY "Authenticated users can upload post attachments"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'community-attachments'
);

-- 16
ALTER TABLE public.posts ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can view posts"
ON public.posts;

DROP POLICY IF EXISTS "Authenticated users can create posts"
ON public.posts;

DROP POLICY IF EXISTS "Authors can update/delete their posts"
ON public.posts;

DROP POLICY IF EXISTS "Authors can delete their posts"
ON public.posts;

CREATE POLICY "Anyone can view posts"
ON public.posts
FOR SELECT
TO anon, authenticated
USING (
    -- 1. Anyone can see posts that are not in a community
    community_id IS NULL
    OR
    -- 2. Anyone can see posts in Public or Restricted communities
    EXISTS (
        SELECT 1
        FROM public.communities c
        WHERE c.id = posts.community_id
        AND (
            c.type IN ('Public', 'Restricted')
            OR c.creator_id = (SELECT auth.uid())
            OR EXISTS (
                SELECT 1
                FROM public.community_members cm
                WHERE cm.community_id = c.id
                AND cm.user_id = (SELECT auth.uid())
            )
        )
    )
);

CREATE POLICY "Authenticated users can create posts"
ON public.posts
FOR INSERT
TO authenticated
WITH CHECK (
    author_id = (SELECT auth.uid())
    AND (
        community_id IS NULL
        OR EXISTS (
            SELECT 1
            FROM public.community_members cm
            WHERE cm.community_id = posts.community_id
            AND cm.user_id = (SELECT auth.uid())
        )
    )
);

CREATE POLICY "Authors can update/delete their posts"
ON public.posts
FOR UPDATE
TO authenticated
USING (
    author_id = (SELECT auth.uid())
)
WITH CHECK (
    author_id = (SELECT auth.uid())
);

CREATE POLICY "Authors can delete their posts"
ON public.posts
FOR DELETE
TO authenticated
USING (
    author_id = (SELECT auth.uid())
);

-- 17
ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can view comments"
ON public.comments;

DROP POLICY IF EXISTS "Authenticated users can create comments"
ON public.comments;

DROP POLICY IF EXISTS "Authors can update/delete their comments"
ON public.comments;

DROP POLICY IF EXISTS "Authors can delete their comments"
ON public.comments;

CREATE POLICY "Anyone can view comments"
ON public.comments
FOR SELECT
TO anon, authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.posts p
        WHERE p.id = comments.post_id
    )
);

CREATE POLICY "Authenticated users can create comments"
ON public.comments
FOR INSERT
TO authenticated
WITH CHECK (
    author_id = (SELECT auth.uid())
    AND EXISTS (
        SELECT 1
        FROM public.posts p
        WHERE p.id = comments.post_id
    )
);

CREATE POLICY "Authors can update/delete their comments"
ON public.comments
FOR UPDATE
TO authenticated
USING (
    author_id = (SELECT auth.uid())
)
WITH CHECK (
    author_id = (SELECT auth.uid())
);

CREATE POLICY "Authors can delete their comments"
ON public.comments
FOR DELETE
TO authenticated
USING (
    author_id = (SELECT auth.uid())
);

-- 18
DROP FUNCTION IF EXISTS public.get_post_comments(UUID);

CREATE OR REPLACE FUNCTION public.get_post_comments(
    p_post_id UUID
)
RETURNS TABLE (
    id UUID,
    post_id UUID,
    author_id UUID,
    author_name TEXT,
    author_avatar_url TEXT,
    parent_id UUID,
    body_text TEXT,
    created_at TIMESTAMPTZ
)
LANGUAGE PLPGSQL
SECURITY DEFINER
SET search_path = 'public'
AS $$
BEGIN

    RETURN QUERY
    SELECT
        c.id,
        c.post_id,
        c.author_id,
        COALESCE(pr.first_name || ' ' || pr.last_name, 'Unknown User')::TEXT as author_name,
        pr.avatar_url,
        c.parent_id,
        c.body_text,
        c.created_at

    FROM public.comments c

    LEFT JOIN public.profiles pr
        ON c.author_id = pr.id

    WHERE c.post_id = p_post_id

    ORDER BY c.created_at ASC;

END;
$$;

REVOKE ALL ON FUNCTION public.get_post_comments(UUID)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.get_post_comments(UUID)
TO anon, authenticated;

-- 19
DROP TRIGGER IF EXISTS trg_posts_updated_at
ON public.posts;

CREATE TRIGGER trg_posts_updated_at
BEFORE UPDATE ON public.posts
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_comments_updated_at
ON public.comments;

CREATE TRIGGER trg_comments_updated_at
BEFORE UPDATE ON public.comments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

-- 20
DO $$
DECLARE
    t TEXT;
BEGIN

    FOREACH t IN ARRAY ARRAY[
        'posts',
        'comments',
        'post_upvotes'
    ]
    LOOP

        IF NOT EXISTS (
            SELECT 1
            FROM pg_publication_tables
            WHERE pubname = 'supabase_realtime'
            AND schemaname = 'public'
            AND tablename = t
        ) THEN

            EXECUTE format(
                'ALTER PUBLICATION supabase_realtime ADD TABLE public.%I',
                t
            );

        END IF;

    END LOOP;

END $$;

-- 21
ALTER TABLE public.posts REPLICA IDENTITY FULL;
ALTER TABLE public.comments REPLICA IDENTITY FULL;
ALTER TABLE public.post_upvotes REPLICA IDENTITY FULL;

-- 22
GRANT SELECT ON public.communities TO anon, authenticated;
GRANT INSERT, UPDATE ON public.communities TO authenticated;

GRANT SELECT ON public.community_members TO authenticated;
GRANT INSERT, DELETE ON public.community_members TO authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.posts TO authenticated;
GRANT SELECT ON public.posts TO anon;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.post_upvotes TO authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.post_poll_votes TO authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.comments TO authenticated;
GRANT SELECT ON public.comments TO anon;

-- 23
SELECT
    schemaname,
    tablename
FROM pg_publication_tables
WHERE pubname = 'supabase_realtime'
AND schemaname = 'public'
AND tablename IN (
    'posts',
    'comments',
    'post_upvotes'
)
ORDER BY tablename;

-- 24
DROP FUNCTION IF EXISTS public.get_community_posts(UUID, INTEGER, INTEGER);

CREATE OR REPLACE FUNCTION public.get_community_posts(
    p_community_id UUID,
    p_limit INT DEFAULT 20,
    p_offset INT DEFAULT 0
)
RETURNS TABLE (
    id UUID,
    community_id UUID,
    community_name TEXT,
    author_id UUID,
    author_name TEXT,
    author_username TEXT,
    author_avatar_url TEXT,
    title TEXT,
    body_text TEXT,
    image_url TEXT,
    post_type TEXT,
    link_url TEXT,
    poll_options TEXT[],
    poll_results JSONB,
    user_poll_vote INT,
    upvotes_count BIGINT,
    user_has_upvoted BOOLEAN,
    user_is_member BOOLEAN,
    comments_count BIGINT,
    created_at TIMESTAMPTZ
)
LANGUAGE PLPGSQL
SECURITY DEFINER
SET search_path = 'public'
AS $$
BEGIN

    RETURN QUERY
    SELECT
        p.id,
        p.community_id,
        COALESCE(c.name, 'Unknown Community')::TEXT as community_name,
        p.author_id,
        COALESCE(pr.first_name || ' ' || pr.last_name, 'Unknown User')::TEXT as author_name,
        COALESCE(pr.username, 'unknown')::TEXT as author_username,
        pr.avatar_url,
        p.title,
        p.body_text,
        p.image_url,
        p.post_type,
        p.link_url,
        p.poll_options,

        (
            SELECT jsonb_object_agg(v.option_index, v.vote_count)
            FROM (
                SELECT
                    pv.option_index,
                    COUNT(*) AS vote_count
                FROM public.post_poll_votes pv
                WHERE pv.post_id = p.id
                GROUP BY pv.option_index
            ) v
        ) as poll_results,

        (
            SELECT pv.option_index
            FROM public.post_poll_votes pv
            WHERE pv.post_id = p.id
            AND pv.user_id = auth.uid()
        )::INT as user_poll_vote,

        COUNT(DISTINCT u.user_id)::BIGINT as upvotes_count,

        EXISTS (
            SELECT 1
            FROM public.post_upvotes pu
            WHERE pu.post_id = p.id
            AND pu.user_id = auth.uid()
        ) as user_has_upvoted,

        EXISTS (
            SELECT 1
            FROM public.community_members cm
            WHERE cm.community_id = p.community_id
            AND cm.user_id = auth.uid()
        ) as user_is_member,

        COUNT(DISTINCT com.id)::BIGINT as comments_count,
        p.created_at

    FROM public.posts p

    LEFT JOIN public.communities c
        ON p.community_id = c.id

    LEFT JOIN public.profiles pr
        ON p.author_id = pr.id

    LEFT JOIN public.post_upvotes u
        ON p.id = u.post_id

    LEFT JOIN public.comments com
        ON p.id = com.post_id

    WHERE p.community_id = p_community_id

    GROUP BY
        p.id,
        p.community_id,
        c.name,
        p.author_id,
        pr.first_name,
        pr.last_name,
        pr.username,
        pr.avatar_url,
        p.title,
        p.body_text,
        p.image_url,
        p.post_type,
        p.link_url,
        p.poll_options,
        p.created_at

    ORDER BY p.created_at DESC

    LIMIT GREATEST(1, LEAST(p_limit, 100))
    OFFSET GREATEST(p_offset, 0);

END;
$$;

GRANT EXECUTE ON FUNCTION public.get_community_posts(UUID, INT, INT) TO anon, authenticated;
