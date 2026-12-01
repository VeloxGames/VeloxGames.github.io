-- Velox Gambling: Full Activity & Admin Action Audit Log (Logins, Player Actions, Admin Actions)
-- Run in Supabase Dashboard -> SQL Editor

BEGIN;

-- 1. Append-only activity_logs table
CREATE TABLE IF NOT EXISTS public.activity_logs (
  id bigserial PRIMARY KEY,
  user_id uuid,
  username text,
  role text,
  category text NOT NULL DEFAULT 'player',
  action text NOT NULL,
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  device_id text,
  ip_addr text,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;

CREATE INDEX IF NOT EXISTS idx_activity_logs_created_at ON public.activity_logs (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_activity_logs_cat_created ON public.activity_logs (category, created_at DESC);

-- 2. RPC to record any client/admin/player action with IP + user identity
DROP FUNCTION IF EXISTS public.log_activity(text, text, jsonb, text);
CREATE OR REPLACE FUNCTION public.log_activity(
  p_category text,
  p_action text,
  p_details jsonb DEFAULT '{}'::jsonb,
  p_device_id text DEFAULT ''
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_user text;
  v_role text;
  v_ip text := '';
BEGIN
  IF v_uid IS NOT NULL THEN
    SELECT username, role INTO v_user, v_role FROM public.profiles WHERE id = v_uid LIMIT 1;
  END IF;
  BEGIN
    v_ip := public.get_req_ip();
  EXCEPTION WHEN OTHERS THEN
    v_ip := '';
  END;

  INSERT INTO public.activity_logs (
    user_id, username, role, category, action, details, device_id, ip_addr
  ) VALUES (
    v_uid,
    COALESCE(v_user, p_details->>'username', p_details->>'email', 'guest'),
    COALESCE(v_role, 'anon'),
    COALESCE(NULLIF(p_category, ''), 'player'),
    COALESCE(NULLIF(p_action, ''), 'unknown'),
    COALESCE(p_details, '{}'::jsonb),
    NULLIF(p_device_id, ''),
    NULLIF(v_ip, '')
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.log_activity(text, text, jsonb, text) TO anon, authenticated;

-- 3. Server-side trigger on auth.sessions: automatically logs EVERY login/session creation
DROP TRIGGER IF EXISTS trg_log_auth_session ON auth.sessions;
DROP FUNCTION IF EXISTS public.log_auth_session_insert();
CREATE OR REPLACE FUNCTION public.log_auth_session_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_user text;
  v_role text;
  v_email text;
  v_ip text := '';
BEGIN
  SELECT username, role INTO v_user, v_role FROM public.profiles WHERE id = NEW.user_id LIMIT 1;
  SELECT email INTO v_email FROM auth.users WHERE id = NEW.user_id LIMIT 1;
  BEGIN
    v_ip := COALESCE(NULLIF(NEW.ip::text, ''), public.get_req_ip());
  EXCEPTION WHEN OTHERS THEN
    v_ip := COALESCE(NEW.ip::text, '');
  END;

  INSERT INTO public.activity_logs (
    user_id, username, role, category, action, details, ip_addr
  ) VALUES (
    NEW.user_id,
    COALESCE(v_user, v_email, NEW.user_id::text),
    COALESCE(v_role, 'user'),
    'auth',
    'session_login',
    jsonb_build_object('email', COALESCE(v_email, ''), 'aal', COALESCE(NEW.aal::text, '')),
    NULLIF(v_ip, '')
  );
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_log_auth_session
  AFTER INSERT ON auth.sessions
  FOR EACH ROW
  EXECUTE FUNCTION public.log_auth_session_insert();

-- 4. Admin-only RPC to fetch all activity logs for Master-Log
DROP FUNCTION IF EXISTS public.admin_get_activity_logs(int);
CREATE OR REPLACE FUNCTION public.admin_get_activity_logs(limit_cnt int DEFAULT 300)
RETURNS TABLE (
  id bigint,
  user_id uuid,
  username text,
  role text,
  category text,
  action text,
  details jsonb,
  device_id text,
  ip_addr text,
  created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles WHERE profiles.id = auth.uid() AND profiles.role = 'admin'
  ) THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  RETURN QUERY
  SELECT
    a.id, a.user_id, a.username, a.role,
    a.category, a.action, a.details,
    a.device_id, a.ip_addr, a.created_at
  FROM public.activity_logs a
  ORDER BY a.created_at DESC
  LIMIT GREATEST(1, LEAST(COALESCE(limit_cnt, 300), 1000));
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_get_activity_logs(int) TO authenticated;

COMMIT;
