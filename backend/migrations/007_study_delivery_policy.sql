BEGIN;

CREATE TABLE IF NOT EXISTS public.study_delivery_preferences (
    user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    enabled boolean NOT NULL DEFAULT true,
    quiet_enabled boolean NOT NULL DEFAULT false,
    quiet_start integer NOT NULL DEFAULT 1320 CHECK (quiet_start BETWEEN 0 AND 1439),
    quiet_end integer NOT NULL DEFAULT 420 CHECK (quiet_end BETWEEN 0 AND 1439),
    daily_limit integer CHECK (daily_limit BETWEEN 1 AND 240),
    timezone text NOT NULL DEFAULT 'UTC',
    smart_revision boolean NOT NULL DEFAULT false,
    adaptive_difficulty boolean NOT NULL DEFAULT false,
    CHECK (NOT quiet_enabled OR quiet_start <> quiet_end)
);

CREATE TABLE IF NOT EXISTS public.study_delivery_log (
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    plan_id uuid NOT NULL REFERENCES public.study_plans(id) ON DELETE CASCADE,
    session_id uuid NOT NULL,
    scheduled_at timestamptz NOT NULL,
    attempted_at timestamptz NOT NULL DEFAULT now(),
    state text NOT NULL CHECK (state IN ('reserved','presented','failed','suppressed')),
    reason text,
    PRIMARY KEY (user_id, plan_id, session_id, scheduled_at)
);
CREATE INDEX IF NOT EXISTS study_delivery_log_daily ON public.study_delivery_log(user_id, attempted_at);
ALTER TABLE public.study_delivery_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_delivery_log ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.study_delivery_preferences, public.study_delivery_log FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public.study_delivery_preferences, public.study_delivery_log TO service_role;

-- One logical presentation reservation across all online clients. The account
-- row serializes competing plans/devices and preference updates.
CREATE OR REPLACE FUNCTION public.reserve_study_delivery(
    p_owner uuid, p_plan uuid, p_session uuid, p_due timestamptz,
    p_deadline timestamptz, p_zone text
) RETURNS text LANGUAGE plpgsql SET search_path = public, pg_temp AS $$
DECLARE
    pref public.study_delivery_preferences%ROWTYPE;
    study public.study_plans%ROWTYPE;
    clock_time timestamptz := clock_timestamp();
    local_time timestamp;
    day_start timestamptz;
    day_end timestamptz;
    local_minute integer;
    reason_text text;
    zone_name text;
    offset_minutes integer;
BEGIN
    INSERT INTO public.study_delivery_preferences(user_id, timezone)
        VALUES(p_owner, p_zone) ON CONFLICT DO NOTHING;
    SELECT * INTO pref FROM public.study_delivery_preferences WHERE user_id=p_owner FOR UPDATE;
    SELECT * INTO study FROM public.study_plans WHERE id=p_plan AND user_id=p_owner FOR SHARE;
    IF NOT FOUND OR study.status <> 'active' OR NOT COALESCE((study.config->>'reminders')::boolean,false)
        OR NOT EXISTS (SELECT 1 FROM jsonb_array_elements(study.sessions) AS item
            WHERE item->>'id'=p_session::text AND (item->>'at')::timestamptz=p_due
              AND item->>'mode'=COALESCE(study.config->>'content_type',study.config->'modes'->>0))
        OR COALESCE((study.progress->p_session::text->>'completed')::boolean,false)
        OR clock_time < p_due OR clock_time >= p_deadline THEN RETURN 'inactive'; END IF;
    IF EXISTS (SELECT 1 FROM public.study_delivery_log WHERE user_id=p_owner AND plan_id=p_plan
               AND session_id=p_session AND scheduled_at=p_due) THEN RETURN 'duplicate'; END IF;
    zone_name := pref.timezone;
    IF zone_name ~ '^UTC[+-][0-9]{2}:[0-9]{2}$' THEN
        offset_minutes := (substring(zone_name,5,2)::integer*60+substring(zone_name,8,2)::integer)
                          * CASE WHEN substring(zone_name,4,1)='-' THEN -1 ELSE 1 END;
        local_time := (clock_time AT TIME ZONE 'UTC')+make_interval(mins=>offset_minutes);
        day_start := (date_trunc('day',local_time)-make_interval(mins=>offset_minutes)) AT TIME ZONE 'UTC';
        day_end := day_start+interval '1 day';
    ELSE
        local_time := clock_time AT TIME ZONE zone_name;
        day_start := date_trunc('day',local_time) AT TIME ZONE zone_name;
        day_end := (date_trunc('day',local_time)+interval '1 day') AT TIME ZONE zone_name;
    END IF;
    local_minute := extract(hour FROM local_time)::integer*60+extract(minute FROM local_time)::integer;
    IF NOT pref.enabled THEN reason_text := 'disabled';
    ELSIF pref.quiet_enabled AND (CASE WHEN pref.quiet_start < pref.quiet_end
        THEN local_minute >= pref.quiet_start AND local_minute < pref.quiet_end
        ELSE local_minute >= pref.quiet_start OR local_minute < pref.quiet_end END) THEN reason_text := 'quiet_hours';
    ELSIF pref.daily_limit IS NOT NULL AND (SELECT count(*) FROM public.study_delivery_log
        WHERE user_id=p_owner AND attempted_at>=day_start AND attempted_at<day_end AND state<>'suppressed')>=pref.daily_limit
        THEN reason_text := 'daily_limit';
    END IF;
    INSERT INTO public.study_delivery_log(user_id,plan_id,session_id,scheduled_at,attempted_at,state,reason)
        VALUES(p_owner,p_plan,p_session,p_due,clock_time,
               CASE WHEN reason_text IS NULL THEN 'reserved' ELSE 'suppressed' END,reason_text);
    RETURN COALESCE(reason_text,'allowed');
END;
$$;
REVOKE ALL ON FUNCTION public.reserve_study_delivery(uuid,uuid,uuid,timestamptz,timestamptz,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reserve_study_delivery(uuid,uuid,uuid,timestamptz,timestamptz,text) TO service_role;
NOTIFY pgrst, 'reload schema';
COMMIT;
