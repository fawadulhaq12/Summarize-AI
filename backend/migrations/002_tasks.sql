BEGIN;

CREATE TABLE IF NOT EXISTS public.tasks (
    id uuid NOT NULL,
    user_id uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title text NOT NULL CHECK (title = btrim(title) AND title <> '' AND char_length(title) <= 250),
    description text CHECK (char_length(description) <= 4000),
    category text CHECK (char_length(category) <= 100),
    priority text NOT NULL DEFAULT 'medium' CHECK (priority IN ('low', 'medium', 'high')),
    due_date date,
    due_at timestamptz CHECK (due_at IS NULL OR due_date IS NOT NULL),
    reminder_at timestamptz CHECK (reminder_at IS NULL OR (due_date IS NOT NULL AND (due_at IS NULL OR reminder_at <= due_at))),
    created_at timestamptz NOT NULL DEFAULT now(),
    is_completed boolean NOT NULL DEFAULT false,
    completed_at timestamptz,
    PRIMARY KEY (user_id, id),
    CHECK (is_completed = (completed_at IS NOT NULL))
);

CREATE INDEX IF NOT EXISTS tasks_owner_created ON public.tasks (user_id, created_at DESC, id);

ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tasks FROM anon;
REVOKE ALL ON public.tasks FROM authenticated;
GRANT SELECT, DELETE ON public.tasks TO authenticated;
GRANT INSERT (id, user_id, title, description, category, priority, due_date, due_at, reminder_at)
    ON public.tasks TO authenticated;
GRANT UPDATE (title, description, category, priority, due_date, due_at, reminder_at, is_completed, completed_at)
    ON public.tasks TO authenticated;

DROP POLICY IF EXISTS tasks_owner_access ON public.tasks;
CREATE POLICY tasks_owner_access ON public.tasks
    FOR ALL TO authenticated USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

NOTIFY pgrst, 'reload schema';
COMMIT;
