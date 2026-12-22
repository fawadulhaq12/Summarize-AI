BEGIN;

-- Backend profile operations use a server-only service credential and are
-- scoped to the authenticated user's ID by FastAPI.
GRANT SELECT, INSERT, UPDATE ON TABLE public.profiles TO service_role;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Replace the permissive policies from the original setup. A restrictive
-- owner policy also protects against other permissive authenticated policies.
DROP POLICY IF EXISTS "Allow authenticated users to read profiles" ON public.profiles;
CREATE POLICY "Allow authenticated users to read profiles"
  ON public.profiles FOR SELECT TO authenticated USING (auth.uid() = id);
DROP POLICY IF EXISTS "Allow users to insert their own profile" ON public.profiles;
CREATE POLICY "Allow users to insert their own profile"
  ON public.profiles FOR INSERT TO authenticated WITH CHECK (auth.uid() = id);
DROP POLICY IF EXISTS "Profile owner boundary" ON public.profiles;
CREATE POLICY "Profile owner boundary" ON public.profiles AS RESTRICTIVE
  FOR ALL TO authenticated USING (auth.uid() = id) WITH CHECK (auth.uid() = id);

ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
GRANT SELECT (user_id, id, title, due_at, reminder_at, is_completed) ON public.tasks TO service_role;
GRANT UPDATE (is_completed, completed_at) ON public.tasks TO service_role;

NOTIFY pgrst, 'reload schema';
COMMIT;
