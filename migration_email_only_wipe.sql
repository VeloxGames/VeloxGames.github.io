-- Future Gambling: FULL Server-Wide Wipe (Accounts + All Game Data + Global Jackpot) + Auto-Admin for 'alo22122'
-- Run this in Supabase Dashboard -> SQL Editor
-- IMPORTANT: Also delete all users in Firebase Console -> Authentication -> Users!

BEGIN;

-- 1. Wipe all game, chat, support, clan, market, and user tables
DO $$
DECLARE
  tbl text;
BEGIN
  FOR tbl IN
    SELECT tablename FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename NOT IN ('app_settings')
  LOOP
    EXECUTE format('TRUNCATE TABLE public.%I RESTART IDENTITY CASCADE', tbl);
  END LOOP;
END $$;

-- 2. Reset Global Jackpot, Slot Pots, and transient server flags in app_settings
UPDATE public.app_settings
SET value = '100000'
WHERE key = 'global_jackpot';

UPDATE public.app_settings
SET value = '10000'
WHERE key LIKE 'slot_pot_%';

DELETE FROM public.app_settings
WHERE key IN ('server_lockdown', 'server_lockdown_reason', 'happy_hour_until', 'happy_hour_mult', 'live_drop', 'live_quiz', 'announcement');

-- 3. Delete all Supabase Auth users
DELETE FROM auth.users;

-- 4. Trigger: automatically grant 'admin' role to username 'alo22122' (case-insensitive)
CREATE OR REPLACE FUNCTION public.trg_auto_admin_alo22122()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF lower(trim(COALESCE(NEW.username, ''))) = 'alo22122' THEN
    NEW.role := 'admin';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS auto_admin_alo22122 ON public.profiles;
CREATE TRIGGER auto_admin_alo22122
  BEFORE INSERT OR UPDATE OF username ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.trg_auto_admin_alo22122();

COMMIT;
