BEGIN;

-- The backend supplies the verified authenticated owner. Neither public nor
-- client roles can invoke these functions. Existing RLS policies remain intact.
CREATE OR REPLACE FUNCTION public.library_deletion_preview(p_owner uuid, p_ids uuid[] DEFAULT NULL)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  WITH sources AS (
    SELECT id, title FROM public.documents WHERE user_id=p_owner AND (p_ids IS NULL OR id=ANY(p_ids))
    UNION ALL
    SELECT s.id, s.title FROM public.study_sources s WHERE s.user_id=p_owner AND (p_ids IS NULL OR s.id=ANY(p_ids))
      AND NOT EXISTS (SELECT 1 FROM public.documents d WHERE d.id=s.id AND d.user_id=p_owner)
  ), ids AS (SELECT id FROM sources),
  plans AS (SELECT id, revision, jsonb_array_length(sessions) AS session_count FROM public.study_plans WHERE user_id=p_owner AND source_id IN (SELECT id FROM ids))
  SELECT jsonb_build_object(
    'owner', p_owner,
    'documents', COALESCE((SELECT jsonb_agg(jsonb_build_object('id',id,'title',title) ORDER BY id) FROM sources),'[]'::jsonb),
    'summaries', COALESCE((SELECT jsonb_agg(id ORDER BY id) FROM public.summaries WHERE user_id=p_owner AND document_id IN (SELECT id FROM ids)),'[]'::jsonb),
    'practice', COALESCE((SELECT jsonb_agg(id ORDER BY id) FROM public.learning_practice WHERE user_id=p_owner AND document_id IN (SELECT id FROM ids)),'[]'::jsonb),
    'plans', COALESCE((SELECT jsonb_agg(jsonb_build_object('id',id,'revision',revision,'session_count',session_count) ORDER BY id) FROM plans),'[]'::jsonb)
  );
$$;

CREATE OR REPLACE FUNCTION public.library_delete_confirmed(p_owner uuid, p_ids uuid[], p_expected jsonb)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE preview jsonb; affected uuid[];
BEGIN
  LOCK TABLE public.documents, public.summaries, public.learning_practice, public.study_sources, public.study_plans IN SHARE ROW EXCLUSIVE MODE;
  preview := public.library_deletion_preview(p_owner,p_ids);
  IF preview IS DISTINCT FROM p_expected THEN RETURN false; END IF;
  SELECT ARRAY(SELECT (value->>'id')::uuid FROM jsonb_array_elements(preview->'documents')) INTO affected;
  -- Refuse inconsistent cross-owner dependent records before any cascade.
  IF EXISTS (SELECT 1 FROM public.summaries WHERE document_id=ANY(affected) AND user_id IS DISTINCT FROM p_owner)
     OR EXISTS (SELECT 1 FROM public.learning_practice WHERE document_id=ANY(affected) AND user_id IS DISTINCT FROM p_owner)
     OR EXISTS (SELECT 1 FROM public.study_delivery_log l JOIN public.study_plans p ON p.id=l.plan_id WHERE p.user_id=p_owner AND p.source_id=ANY(affected) AND l.user_id IS DISTINCT FROM p_owner) THEN
    RAISE EXCEPTION 'Inconsistent document ownership';
  END IF;
  DELETE FROM public.study_plans WHERE user_id=p_owner AND source_id=ANY(affected);
  DELETE FROM public.study_sources WHERE user_id=p_owner AND id=ANY(affected);
  DELETE FROM public.learning_practice WHERE user_id=p_owner AND document_id=ANY(affected);
  DELETE FROM public.summaries WHERE user_id=p_owner AND document_id=ANY(affected);
  DELETE FROM public.documents WHERE user_id=p_owner AND id=ANY(affected);
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.library_deletion_preview(uuid,uuid[]), public.library_delete_confirmed(uuid,uuid[],jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.library_deletion_preview(uuid,uuid[]), public.library_delete_confirmed(uuid,uuid[],jsonb) TO service_role;
NOTIFY pgrst, 'reload schema';
COMMIT;
