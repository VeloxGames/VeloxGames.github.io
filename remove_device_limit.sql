-- Velox Gambling: Remove Device & IP Registration Limits (Keep tracking for Admin visibility)
-- Run in Supabase Dashboard -> SQL Editor

BEGIN;

DROP TRIGGER IF EXISTS trg_enforce_auth_user_ip_limit ON auth.users;
DROP FUNCTION IF EXISTS public.enforce_auth_user_ip_limit();

DROP FUNCTION IF EXISTS public.check_reg_eligibility(text, text);
CREATE OR REPLACE FUNCTION public.check_reg_eligibility(dev_id text DEFAULT '', p_canon_email text DEFAULT '')
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Device and IP registration limits removed
  RETURN;
END;
$$;

GRANT EXECUTE ON FUNCTION public.check_reg_eligibility(text, text) TO anon, authenticated;

COMMIT;
