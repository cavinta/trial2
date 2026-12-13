-- Content Ownership RLS for Posts, Comments, and Messages

-- 1. Ensure authors can only delete their own posts
DROP POLICY IF EXISTS "Authors can delete their posts" ON public.posts;
CREATE POLICY "Authors can delete their posts"
ON public.posts
FOR DELETE
TO authenticated
USING (author_id = auth.uid());

-- 2. Ensure authors can only delete their own comments
DROP POLICY IF EXISTS "Authors can delete their comments" ON public.comments;
CREATE POLICY "Authors can delete their comments"
ON public.comments
FOR DELETE
TO authenticated
USING (author_id = auth.uid());

-- 3. Ensure senders can delete their own messages
DROP POLICY IF EXISTS "messages_delete_policy" ON public.messages;
CREATE POLICY "messages_delete_policy"
ON public.messages
FOR DELETE
TO authenticated
USING (sender_id = auth.uid());

-- Grant delete permission to authenticated users for messages (if not already granted)
GRANT DELETE ON public.messages TO authenticated;
