BEGIN;
CREATE TABLE IF NOT EXISTS public.learning_practice (
  id uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  document_id uuid NOT NULL REFERENCES public.documents(id) ON DELETE CASCADE,
  mode text NOT NULL CHECK (mode IN ('quiz', 'flashcards')),
  title text NOT NULL,
  items jsonb NOT NULL CHECK (jsonb_typeof(items) = 'array' AND jsonb_array_length(items) > 0),
  progress jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(progress) = 'object'),
  revision integer NOT NULL DEFAULT 0 CHECK (revision >= 0),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS learning_practice_owner_document ON public.learning_practice(user_id, document_id, mode);
ALTER TABLE public.learning_practice ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.learning_practice FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public.learning_practice TO service_role;
NOTIFY pgrst, 'reload schema';
COMMIT;
