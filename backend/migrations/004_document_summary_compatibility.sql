-- Upgrade existing document and summary tables without deleting rows or changing RLS policies.
BEGIN;

ALTER TABLE public.documents
  ADD COLUMN IF NOT EXISTS type text DEFAULT 'document',
  ADD COLUMN IF NOT EXISTS status text DEFAULT 'ready',
  ADD COLUMN IF NOT EXISTS file_path text,
  ADD COLUMN IF NOT EXISTS source_type text DEFAULT 'document',
  ADD COLUMN IF NOT EXISTS word_count integer DEFAULT 0,
  ADD COLUMN IF NOT EXISTS size_bytes bigint DEFAULT 0;

ALTER TABLE public.summaries
  ADD COLUMN IF NOT EXISTS source_type text DEFAULT 'document',
  ADD COLUMN IF NOT EXISTS difficulty text DEFAULT 'intermediate',
  ADD COLUMN IF NOT EXISTS formulas jsonb DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS exam_points jsonb DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS simple_explanation text,
  ADD COLUMN IF NOT EXISTS step_by_step jsonb DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS focus_areas jsonb DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS word_count integer DEFAULT 0,
  ADD COLUMN IF NOT EXISTS is_saved boolean DEFAULT false,
  ADD COLUMN IF NOT EXISTS summary_type text DEFAULT 'detailedSummary';

-- The authenticated API uses the backend service role and applies an owner condition
-- to every read, update and deletion. No anonymous/authenticated grants are added.
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.documents, public.summaries TO service_role;

NOTIFY pgrst, 'reload schema';
COMMIT;
