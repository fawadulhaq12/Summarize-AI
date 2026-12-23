BEGIN;

ALTER TABLE public.tasks
  DROP CONSTRAINT IF EXISTS tasks_priority_check,
  ADD CONSTRAINT tasks_priority_check CHECK (priority IN ('none', 'low', 'medium', 'high'));

-- Some deployed projects predate the worker grants in 008.
GRANT SELECT (user_id, id, title, due_at, reminder_at, is_completed) ON public.tasks TO service_role;
GRANT UPDATE (is_completed, completed_at) ON public.tasks TO service_role;

NOTIFY pgrst, 'reload schema';

COMMIT;
