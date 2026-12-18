BEGIN;
-- Background push delivery has no user bearer token. FastAPI verifies scoped
-- task reminder grants and always filters by both owner and task UUID.
GRANT SELECT (user_id, id, title, due_at, reminder_at, is_completed) ON public.tasks TO service_role;
GRANT UPDATE (is_completed, completed_at) ON public.tasks TO service_role;
NOTIFY pgrst, 'reload schema';
COMMIT;
