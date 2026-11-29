-- Future Gambling: Server-Wide Account Wipe + Auto-Admin for 'alo22122'
-- Run this in Supabase Dashboard -> SQL Editor

BEGIN;

-- 1. Delete all dependent user records & accounts server-wide
DELETE FROM public.support_messages;
DELETE FROM public.support_tickets;
DELETE FROM public.device_registrations;
DELETE FROM public.profiles;
DELETE FROM auth.users;

-- 2. Trigger: automatically grant 'admin' role to username 'alo22122' (case-insensitive)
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
