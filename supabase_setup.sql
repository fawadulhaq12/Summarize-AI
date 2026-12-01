-- ==============================================================================
-- RecallAI / Summarize AI — Supabase Database Setup & Permission Grants
-- Run this script in the Supabase Dashboard -> SQL Editor (with role 'postgres')
-- ==============================================================================

-- 1. Create public.profiles table (if not exists)
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  email TEXT,
  full_name TEXT,
  phone TEXT,
  avatar_url TEXT,
  profile_type TEXT DEFAULT 'student',
  experience_mode TEXT DEFAULT 'study',
  theme_mode TEXT DEFAULT 'system',
  summary_length TEXT DEFAULT 'medium',
  notifications_enabled BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT timezone('utc'::TEXT, now()) NOT NULL
);

-- 2. Explicitly grant Postgres table privileges to Supabase roles
-- Fixes PostgREST error 42501 (permission denied for table profiles)
GRANT USAGE ON SCHEMA public TO postgres, anon, authenticated, service_role;
GRANT ALL ON TABLE public.profiles TO postgres, anon, authenticated, service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO postgres, anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO postgres, anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO postgres, anon, authenticated, service_role;

-- 3. Enable Row Level Security (RLS)
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Drop existing policies if any to prevent conflicts
DROP POLICY IF EXISTS "Allow authenticated users to read profiles" ON public.profiles;
DROP POLICY IF EXISTS "Allow users to insert their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Allow users to update own profile" ON public.profiles;
DROP POLICY IF EXISTS "Allow service_role full access" ON public.profiles;

-- 4. Create RLS Policies
-- Authenticated users can view profiles
CREATE POLICY "Allow authenticated users to read profiles"
  ON public.profiles FOR SELECT
  TO authenticated
  USING (true);

-- Authenticated users and service role can insert profiles
CREATE POLICY "Allow users to insert their own profile"
  ON public.profiles FOR INSERT
  TO authenticated, service_role
  WITH CHECK (true);

-- Users can update only their own profile row
CREATE POLICY "Allow users to update own profile"
  ON public.profiles FOR UPDATE
  TO authenticated, service_role
  USING (auth.uid() = id);

-- Service role full access
CREATE POLICY "Allow service_role full access"
  ON public.profiles FOR ALL
  TO service_role
  USING (true);

-- 5. Automated Trigger: Automatically populate public.profiles on new Auth user
-- This guarantees user data is stored in Supabase whether they sign up via Email or Google OAuth
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(
      NEW.raw_user_meta_data->>'full_name',
      NEW.raw_user_meta_data->>'name',
      split_part(NEW.email, '@', 1)
    )
  )
  ON CONFLICT (id) DO UPDATE
  SET
    email = EXCLUDED.email,
    full_name = COALESCE(public.profiles.full_name, EXCLUDED.full_name);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Re-create the trigger on auth.users
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Optional: Create storage bucket 'avatars' for profile pictures
INSERT INTO storage.buckets (id, name, public)
VALUES ('avatars', 'avatars', true)
ON CONFLICT (id) DO UPDATE SET public = true;

-- Storage policies for avatars
DROP POLICY IF EXISTS "Public Avatar Read Access" ON storage.objects;
CREATE POLICY "Public Avatar Read Access"
  ON storage.objects FOR SELECT
  TO public
  USING (bucket_id = 'avatars');

DROP POLICY IF EXISTS "Authenticated Users Can Upload Avatars" ON storage.objects;
CREATE POLICY "Authenticated Users Can Upload Avatars"
  ON storage.objects FOR INSERT
  TO authenticated, service_role
  WITH CHECK (bucket_id = 'avatars');

DROP POLICY IF EXISTS "Users Can Update Their Own Avatars" ON storage.objects;
CREATE POLICY "Users Can Update Their Own Avatars"
  ON storage.objects FOR UPDATE
  TO authenticated, service_role
  USING (bucket_id = 'avatars');

-- ==============================================================================
-- 6. Documents and Summaries Tables & RLS Policies
-- ==============================================================================

-- Documents Table
CREATE TABLE IF NOT EXISTS public.documents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  type TEXT DEFAULT 'document',
  size_bytes BIGINT DEFAULT 0,
  status TEXT DEFAULT 'ready',
  file_path TEXT,
  extracted_text TEXT,
  created_at TIMESTAMPTZ DEFAULT timezone('utc'::TEXT, now()) NOT NULL
);

-- Summaries Table
CREATE TABLE IF NOT EXISTS public.summaries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  document_id UUID REFERENCES public.documents(id) ON DELETE SET NULL,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  source_type TEXT DEFAULT 'document',
  length_mode TEXT DEFAULT 'medium',
  difficulty TEXT DEFAULT 'intermediate',
  overview TEXT NOT NULL,
  key_points JSONB DEFAULT '[]'::jsonb,
  definitions JSONB DEFAULT '[]'::jsonb,
  formulas JSONB DEFAULT '[]'::jsonb,
  exam_points JSONB DEFAULT '[]'::jsonb,
  simple_explanation TEXT,
  step_by_step JSONB DEFAULT '[]'::jsonb,
  focus_areas JSONB DEFAULT '[]'::jsonb,
  word_count INT DEFAULT 0,
  is_saved BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT timezone('utc'::TEXT, now()) NOT NULL
);

-- Backward-compatible non-destructive column additions for existing tables
ALTER TABLE public.summaries ADD COLUMN IF NOT EXISTS difficulty TEXT DEFAULT 'intermediate';
ALTER TABLE public.summaries ADD COLUMN IF NOT EXISTS formulas JSONB DEFAULT '[]'::jsonb;
ALTER TABLE public.summaries ADD COLUMN IF NOT EXISTS exam_points JSONB DEFAULT '[]'::jsonb;
ALTER TABLE public.summaries ADD COLUMN IF NOT EXISTS simple_explanation TEXT;
ALTER TABLE public.summaries ADD COLUMN IF NOT EXISTS step_by_step JSONB DEFAULT '[]'::jsonb;
ALTER TABLE public.summaries ADD COLUMN IF NOT EXISTS focus_areas JSONB DEFAULT '[]'::jsonb;

-- Grant privileges on documents and summaries
GRANT ALL ON TABLE public.documents TO postgres, anon, authenticated, service_role;
GRANT ALL ON TABLE public.summaries TO postgres, anon, authenticated, service_role;

-- Enable RLS
ALTER TABLE public.documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.summaries ENABLE ROW LEVEL SECURITY;

-- RLS policies for documents
DROP POLICY IF EXISTS "Users can read own documents" ON public.documents;
CREATE POLICY "Users can read own documents"
  ON public.documents FOR SELECT
  TO authenticated, service_role
  USING (auth.uid() = user_id OR auth.role() = 'service_role');

DROP POLICY IF EXISTS "Users can insert own documents" ON public.documents;
CREATE POLICY "Users can insert own documents"
  ON public.documents FOR INSERT
  TO authenticated, service_role
  WITH CHECK (auth.uid() = user_id OR auth.role() = 'service_role');

-- RLS policies for summaries
DROP POLICY IF EXISTS "Users can read own summaries" ON public.summaries;
CREATE POLICY "Users can read own summaries"
  ON public.summaries FOR SELECT
  TO authenticated, service_role
  USING (auth.uid() = user_id OR auth.role() = 'service_role');

DROP POLICY IF EXISTS "Users can insert own summaries" ON public.summaries;
CREATE POLICY "Users can insert own summaries"
  ON public.summaries FOR INSERT
  TO authenticated, service_role
  WITH CHECK (auth.uid() = user_id OR auth.role() = 'service_role');

DROP POLICY IF EXISTS "Users can delete own summaries" ON public.summaries;
CREATE POLICY "Users can delete own summaries"
  ON public.summaries FOR DELETE
  TO authenticated, service_role
  USING (auth.uid() = user_id OR auth.role() = 'service_role');

