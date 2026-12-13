-- Fixes PGRST200: Searched for a foreign key relationship between 'profiles'
-- and 'professional_documents' but no matches were found.
--
-- This change allows PostgREST to perform direct resource embedding from
-- the 'profiles' table to 'professional_documents' without going through
-- 'bicycle_fitter_profiles'.

BEGIN;

-- 1
-- The default name is usually 'professional_documents_user_id_fkey'
ALTER TABLE IF EXISTS public.professional_documents
  DROP CONSTRAINT IF EXISTS professional_documents_user_id_fkey;

-- 2
ALTER TABLE public.professional_documents
  ADD CONSTRAINT professional_documents_user_id_fkey
  FOREIGN KEY (user_id) REFERENCES public.profiles(id)
  ON DELETE CASCADE;

-- 3
CREATE INDEX IF NOT EXISTS professional_documents_user_id_idx
  ON public.professional_documents(user_id);

COMMIT;
