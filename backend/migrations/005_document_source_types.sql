-- Preserve legacy source kinds and add the source types used by the current API.
BEGIN;
ALTER TABLE public.documents DROP CONSTRAINT IF EXISTS documents_source_type_check;
ALTER TABLE public.documents ADD CONSTRAINT documents_source_type_check
  CHECK (source_type IN ('pdf', 'pptx', 'docx', 'txt', 'url', 'text', 'document', 'pasted_text'));
NOTIFY pgrst, 'reload schema';
COMMIT;
