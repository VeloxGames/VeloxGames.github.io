-- Velox Gambling: Strict Anti-Alt Hardening (Hardware Fingerprint + Real IP Lock, No Email Verification Required)
-- Run in Supabase Dashboard -> SQL Editor

BEGIN;

-- 1. Track real client IPs alongside device_registrations
CREATE TABLE IF NOT EXISTS public.ip_registrations (
  ip_addr text PRIMARY KEY,
  user_id uuid,
  created_at timestamptz DEFAULT now()
);
ALTER TABLE public.ip_registrations ENABLE ROW LEVEL SECURITY;

-- Helper to extract real client IP from Supabase request headers
DROP FUNCTION IF EXISTS public.get_req_ip();
CREATE OR REPLACE FUNCTION public.get_req_ip()
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
AS $$
DECLARE
  hdrs jsonb;
  ip text;
BEGIN
  hdrs := COALESCE(NULLIF(current_setting('request.headers', true), ''), '{}')::jsonb;
  ip := COALESCE(
    NULLIF(trim(split_part(COALESCE(hdrs->>'cf-connecting-ip', ''), ',', 1)), ''),
    NULLIF(trim(split_part(COALESCE(hdrs->>'x-forwarded-for', ''), ',', 1)), ''),
    NULLIF(trim(hdrs->>'x-real-ip'), '')
  );
  RETURN COALESCE(ip, '');
END;
$$;

-- 2. Strict check_reg_eligibility: blocks same device fingerprint, same IP, OR same canonical email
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
  -- Admin device bypass check
  IF dev_id IS NOT NULL AND dev_id <> '' AND position(dev_id IN v_bypass) > 0 THEN
    RETURN;
  END IF;

  IF p_canon_email IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.profiles WHERE lower(COALESCE(real_email, '')) = lower(p_canon_email)
  ) THEN
    RAISE EXCEPTION 'Diese E-Mail-Adresse ist bereits registriert!';
  END IF;

  IF dev_id IS NOT NULL AND dev_id <> '' AND EXISTS (
    SELECT 1 FROM public.device_registrations WHERE device_id = dev_id
  ) THEN
    RAISE EXCEPTION 'Nur 1 Account pro Gerät erlaubt! (Device Limit)';
  END IF;

  IF v_ip <> '' AND EXISTS (
    SELECT 1 FROM public.ip_registrations WHERE ip_addr = v_ip
  ) THEN
    RAISE EXCEPTION 'Nur 1 Account pro Netzwerk/IP erlaubt! (IP Limit)';
  END IF;
END;
$$;

-- 3. Record both device fingerprint AND client IP on registration
DROP FUNCTION IF EXISTS public.record_device_reg(text, uuid);
CREATE OR REPLACE FUNCTION public.record_device_reg(dev_id text, uid uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_ip text := public.get_req_ip();
BEGIN
  IF dev_id IS NOT NULL AND dev_id <> '' THEN
    INSERT INTO public.device_registrations (device_id, user_id)
    VALUES (dev_id, uid)
    ON CONFLICT DO NOTHING;
  END IF;

  IF v_ip <> '' THEN
    INSERT INTO public.ip_registrations (ip_addr, user_id)
    VALUES (v_ip, uid)
    ON CONFLICT (ip_addr) DO NOTHING;
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION public.check_reg_eligibility(text, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.record_device_reg(text, uuid) TO anon, authenticated;

-- 4. Server-side auth.users trigger: blocks F12/API bypasses of handleRegister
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
    IF EXISTS (SELECT 1 FROM public.ip_registrations WHERE ip_addr = v_ip) THEN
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

DROP TRIGGER IF EXISTS trg_record_auth_user_ip ON auth.users;
DROP FUNCTION IF EXISTS public.record_auth_user_ip();
CREATE OR REPLACE FUNCTION public.record_auth_user_ip()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_ip text := public.get_req_ip();
BEGIN
  IF v_ip <> '' THEN
    INSERT INTO public.ip_registrations (ip_addr, user_id)
    VALUES (v_ip, NEW.id)
    ON CONFLICT (ip_addr) DO NOTHING;
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER trg_record_auth_user_ip
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.record_auth_user_ip();

COMMIT;
