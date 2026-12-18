BEGIN;

CREATE TABLE IF NOT EXISTS public.study_sources (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    title text NOT NULL,
    word_count integer NOT NULL CHECK (word_count >= 30),
    sections jsonb NOT NULL CHECK (jsonb_typeof(sections) = 'array'),
    UNIQUE (user_id, id)
);

CREATE TABLE IF NOT EXISTS public.study_plans (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    source_id uuid NOT NULL,
    title text NOT NULL,
    status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'paused', 'deleted')),
    config jsonb NOT NULL CHECK (jsonb_typeof(config) = 'object'),
    sessions jsonb NOT NULL CHECK (jsonb_typeof(sessions) = 'array'),
    progress jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(progress) = 'object'),
    revision integer NOT NULL DEFAULT 0 CHECK (revision >= 0),
    created_at timestamptz NOT NULL DEFAULT now(),
    FOREIGN KEY (user_id, source_id) REFERENCES public.study_sources(user_id, id)
);

CREATE INDEX IF NOT EXISTS study_plans_user_status ON public.study_plans(user_id, status);
ALTER TABLE public.study_sources ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_plans ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.study_sources, public.study_plans FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA public TO service_role;
GRANT SELECT, INSERT ON public.study_sources TO service_role;
GRANT SELECT, INSERT, UPDATE ON public.study_plans TO service_role;

-- Standalone planner uploads use study_sources. Summary handoff can also use
-- documents when that existing table has the expected columns.
DO $$
BEGIN
    IF (SELECT count(*) FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'documents'
          AND column_name IN ('id', 'user_id', 'extracted_text')) = 3 THEN
        -- Older deployments use word_count and lack extracted byte-size
        -- metadata. Zero leaves the original size unknown for legacy rows.
        ALTER TABLE public.documents ADD COLUMN IF NOT EXISTS size_bytes bigint DEFAULT 0;
        GRANT SELECT (id, user_id, extracted_text, size_bytes) ON public.documents TO service_role;
    ELSE
        RAISE NOTICE 'Summary handoff requires the existing public.documents source columns.';
    END IF;

    IF (SELECT count(*) FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'documents'
          AND column_name IN ('id', 'user_id', 'title', 'type', 'size_bytes', 'status',
                              'extracted_text', 'created_at')) = 8 THEN
        GRANT INSERT (id, user_id, title, type, size_bytes, status, extracted_text, created_at)
            ON public.documents TO service_role;
    END IF;
END;
$$;

NOTIFY pgrst, 'reload schema';

COMMIT;
