-- Velox Gambling: Append-Only Balance Audit Log + Admin Session Check
-- Run in Supabase Dashboard -> SQL Editor

-- A. Inspect who currently has admin/mod privileges (check the Results tab after running!)
SELECT p.id, p.username, p.role, p.balance, au.email, p.last_seen
FROM public.profiles p
LEFT JOIN auth.users au ON au.id = p.id
WHERE p.role IN ('admin', 'mod')
ORDER BY p.role, p.balance DESC;

BEGIN;

-- B. Append-only audit table for EVERY balance change on public.profiles
CREATE TABLE IF NOT EXISTS public.balance_audit_log (
  id bigserial PRIMARY KEY,
  actor_uid uuid,
  actor_username text,
  target_uid uuid NOT NULL,
  target_username text,
  old_balance numeric NOT NULL,
  new_balance numeric NOT NULL,
  delta numeric NOT NULL,
  req_ip text,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.balance_audit_log ENABLE ROW LEVEL SECURITY;
-- No INSERT/UPDATE/DELETE policies for anon/authenticated -> strictly append-only via trigger!

CREATE INDEX IF NOT EXISTS idx_balance_audit_log_created_at ON public.balance_audit_log (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_balance_audit_log_target ON public.balance_audit_log (target_uid, created_at DESC);

-- C. Trigger on public.profiles: records EVERY balance change (admin_set_balance, admin_set_user_god, send_coins, games, etc.)
DROP TRIGGER IF EXISTS trg_audit_profile_balance ON public.profiles;
DROP FUNCTION IF EXISTS public.audit_profile_balance_change();
CREATE OR REPLACE FUNCTION public.audit_profile_balance_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_actor_name text;
  v_ip text := '';
BEGIN
  IF NEW.balance IS DISTINCT FROM OLD.balance THEN
    IF v_actor IS NOT NULL THEN
      SELECT username INTO v_actor_name FROM public.profiles WHERE id = v_actor LIMIT 1;
    END IF;
    BEGIN
      v_ip := public.get_req_ip();
    EXCEPTION WHEN OTHERS THEN
      v_ip := '';
    END;

    INSERT INTO public.balance_audit_log (
      actor_uid, actor_username,
      target_uid, target_username,
      old_balance, new_balance, delta, req_ip
    ) VALUES (
      v_actor, COALESCE(v_actor_name, CASE WHEN v_actor IS NULL THEN 'system/rpc' ELSE v_actor::text END),
      NEW.id, NEW.username,
      COALESCE(OLD.balance, 0), COALESCE(NEW.balance, 0),
      COALESCE(NEW.balance, 0) - COALESCE(OLD.balance, 0),
      v_ip
    );
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_audit_profile_balance
  AFTER UPDATE OF balance ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.audit_profile_balance_change();

-- D. Admin-only RPC so Master-Log can display all balance changes
DROP FUNCTION IF EXISTS public.admin_get_balance_audit_log(int);
CREATE OR REPLACE FUNCTION public.admin_get_balance_audit_log(limit_cnt int DEFAULT 200)
RETURNS TABLE (
  id bigint,
  actor_uid uuid,
  actor_username text,
  target_uid uuid,
  target_username text,
  old_balance numeric,
  new_balance numeric,
  delta numeric,
  req_ip text,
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
    b.id, b.actor_uid, b.actor_username,
    b.target_uid, b.target_username,
    b.old_balance, b.new_balance, b.delta,
    b.req_ip, b.created_at
  FROM public.balance_audit_log b
  ORDER BY b.created_at DESC
  LIMIT GREATEST(1, LEAST(COALESCE(limit_cnt, 200), 500));
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_get_balance_audit_log(int) TO authenticated;

COMMIT;
