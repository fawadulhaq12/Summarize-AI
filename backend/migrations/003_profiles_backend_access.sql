BEGIN;

-- FastAPI verifies the caller and scopes profile queries to their user ID.
-- Keep direct browser grants and the current RLS policies as configured.
GRANT SELECT, INSERT, UPDATE ON TABLE public.profiles TO service_role;

NOTIFY pgrst, 'reload schema';
COMMIT;
