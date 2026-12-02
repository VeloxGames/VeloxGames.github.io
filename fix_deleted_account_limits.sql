-- Velox Gambling: Allow Deleted Accounts to Re-Register (Checks public.profiles + auth.users, Keeps Banned Accounts Blocked)
-- Run in Supabase Dashboard -> SQL Editor

BEGIN;

-- 1. Immediately remove orphaned device & IP locks where the profile OR auth user no longer exists (or user_id is NULL)
DELETE FROM public.device_registrations d
WHERE d.user_id IS NULL
   OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = d.user_id)
   OR NOT EXISTS (SELECT 1 FROM auth.users au WHERE au.id = d.user_id);

DELETE FROM public.ip_registrations i
WHERE i.user_id IS NULL
   OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = i.user_id)
   OR NOT EXISTS (SELECT 1 FROM auth.users au WHERE au.id = i.user_id);

-- 2. Auto-cleanup triggers on BOTH auth.users AND public.profiles
DROP TRIGGER IF EXISTS trg_cleanup_reg_locks_on_delete ON auth.users;
DROP TRIGGER IF EXISTS trg_cleanup_reg_locks_on_profile_delete ON public.profiles;
DROP FUNCTION IF EXISTS public.cleanup_reg_locks_on_delete();
CREATE OR REPLACE FUNCTION public.cleanup_reg_locks_on_delete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  DELETE FROM public.device_registrations WHERE user_id = OLD.id;
  DELETE FROM public.ip_registrations WHERE user_id = OLD.id;
  RETURN OLD;
END;
$$;

CREATE TRIGGER trg_cleanup_reg_locks_on_delete
  AFTER DELETE ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.cleanup_reg_locks_on_delete();

CREATE TRIGGER trg_cleanup_reg_locks_on_profile_delete
  AFTER DELETE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.cleanup_reg_locks_on_delete();

-- 3. Update check_reg_eligibility: only block if the linked profile AND auth.user still exist
DROP FUNCTION IF EXISTS public.check_reg_eligibility(text, text);
CREATE OR REPLACE FUNCTION public.check_reg_eligibility(dev_id text, p_canon_email text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_ip text := public.get_req_ip();
  v_bypass text := COALESCE((SELECT value FROM public.app_settings WHERE key = 'admin_bypass_devices' LIMIT 1), '');
BEGIN
  IF dev_id IS NOT NULL AND dev_id <> '' AND position(dev_id IN v_bypass) > 0 THEN
    RETURN;
  END IF;

  IF p_canon_email IS NOT NULL AND EXISTS (
    SELECT 1 FROM auth.users au
    JOIN public.profiles p ON p.id = au.id
    WHERE lower(COALESCE(au.email, '')) = lower(p_canon_email)
  ) THEN
    RAISE EXCEPTION 'Diese E-Mail-Adresse ist bereits registriert!';
  END IF;

  IF dev_id IS NOT NULL AND dev_id <> '' AND EXISTS (
    SELECT 1 FROM public.device_registrations d
    JOIN public.profiles p ON p.id = d.user_id
    WHERE d.device_id = dev_id
  ) THEN
    RAISE EXCEPTION 'Nur 1 Account pro Gerät erlaubt! (Device Limit)';
  END IF;

  IF v_ip <> '' AND EXISTS (
    SELECT 1 FROM public.ip_registrations i
    JOIN public.profiles p ON p.id = i.user_id
    WHERE i.ip_addr = v_ip
  ) THEN
    RAISE EXCEPTION 'Nur 1 Account pro Netzwerk/IP erlaubt! (IP Limit)';
  END IF;
END;
$$;

-- 4. Update auth.users IP trigger to also join public.profiles
DROP TRIGGER IF EXISTS trg_enforce_auth_user_ip_limit ON auth.users;
DROP FUNCTION IF EXISTS public.enforce_auth_user_ip_limit();
CREATE OR REPLACE FUNCTION public.enforce_auth_user_ip_limit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_ip text := public.get_req_ip();
  v_bypass_ips text := COALESCE((SELECT value FROM public.app_settings WHERE key = 'admin_bypass_ips' LIMIT 1), '');
BEGIN
  IF NEW.email ~* '(@future\.local|@future\.community|@mailinator\.|@tempmail\.|@10minutemail\.|@guerrillamail\.|@guerrillamailblock\.|@yopmail\.|@trashmail\.|@sharklasers\.|@dispostable\.|@getnada\.|@mohmal\.|@temp-mail\.|@throwaway\.|@fakemail\.|@maildrop\.|@mintemail\.|@emailondeck\.|@burnermail\.|@trash-mail\.|@inboxbear\.|@mailnesia\.|@tempr\.email|@discard\.email|@discardmail\.|@spambog\.|@byom\.de|@wegwerfemail\.|@sofort-mail\.|@spamgourmet\.|@mytemp\.email|@tempail\.|@tmpmail\.|@emailfake\.|@crazymailing\.|@generator\.email|@duck\.com|@simplelogin\.|@anonaddy\.|@mozmail\.com|@relay\.firefox\.com)' THEN
    RAISE EXCEPTION 'Wegwerf- oder Alias-E-Mails sind nicht erlaubt!';
  END IF;

  IF v_ip <> '' AND position(v_ip IN v_bypass_ips) = 0 THEN
    IF EXISTS (
      SELECT 1 FROM public.ip_registrations i
      JOIN public.profiles p ON p.id = i.user_id
      WHERE i.ip_addr = v_ip
    ) THEN
      RAISE EXCEPTION 'Nur 1 Account pro Netzwerk/IP erlaubt! (IP Limit)';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_enforce_auth_user_ip_limit
  BEFORE INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_auth_user_ip_limit();

GRANT EXECUTE ON FUNCTION public.check_reg_eligibility(text, text) TO anon, authenticated;

COMMIT;
