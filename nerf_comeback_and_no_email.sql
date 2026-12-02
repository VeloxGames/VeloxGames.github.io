-- Velox Gambling:
-- 1) Username-only auth (allow @future.local) + Fix admin_delete / deleted-account device & IP lock
-- 2) Nerf Case Battles (~92% RTP) & Slots Jackpots (5M / 25M caps, 0.5% growth)
-- 3) 2.0x Comeback Multiplier (losses build +0.05x up to 2.00x, paid out & reset on win)
-- Run in Supabase Dashboard -> SQL Editor

BEGIN;

-- =========================================================
-- 1. FIX DELETED ACCOUNT DEVICE / IP LOCK + ALLOW NO-EMAIL
-- =========================================================
DELETE FROM public.device_registrations d
WHERE d.user_id IS NULL
   OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = d.user_id);

DELETE FROM public.ip_registrations i
WHERE i.user_id IS NULL
   OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = i.user_id);

-- Remove orphaned auth.users that have no profile (e.g. if admin_delete only deleted profile)
DELETE FROM auth.users au
WHERE NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = au.id);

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
  AFTER DELETE ON auth.users FOR EACH ROW EXECUTE FUNCTION public.cleanup_reg_locks_on_delete();

CREATE TRIGGER trg_cleanup_reg_locks_on_profile_delete
  AFTER DELETE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.cleanup_reg_locks_on_delete();

-- Ensure admin_delete deletes locks + profile + auth.users cleanly
DROP FUNCTION IF EXISTS public.admin_delete(uuid);
CREATE OR REPLACE FUNCTION public.admin_delete(target uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;
  DELETE FROM public.device_registrations WHERE user_id = target;
  DELETE FROM public.ip_registrations WHERE user_id = target;
  DELETE FROM public.profiles WHERE id = target;
  DELETE FROM auth.users WHERE id = target;
END;
$$;
GRANT EXECUTE ON FUNCTION public.admin_delete(uuid) TO authenticated;

-- Update check_reg_eligibility (no email block, only active profile device/IP lock)
DROP FUNCTION IF EXISTS public.check_reg_eligibility(text, text);
CREATE OR REPLACE FUNCTION public.check_reg_eligibility(dev_id text, p_canon_email text DEFAULT '')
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
GRANT EXECUTE ON FUNCTION public.check_reg_eligibility(text, text) TO anon, authenticated;

-- Update auth.users IP trigger (allow @future.local username accounts, still enforce IP limit)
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
  BEFORE INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.enforce_auth_user_ip_limit();

-- =========================================================
-- 2. NERF CASE BATTLES (~92% RTP BALANCED HOUSE EDGE)
-- =========================================================
DROP FUNCTION IF EXISTS public.cb_roll_drop(text);
CREATE OR REPLACE FUNCTION public.cb_roll_drop(p_case_id text)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
AS $$
DECLARE
  v_cost numeric;
  v_max_m numeric;
  r numeric := random();
  v_mult numeric;
  v_tier text;
  v_val numeric;
BEGIN
  SELECT cost, max_m INTO v_cost, v_max_m FROM public.cb_case_meta(p_case_id);
  IF v_cost IS NULL THEN RAISE EXCEPTION 'Unbekannte Kiste: %', p_case_id; END IF;

  IF r < 0.34 THEN
    v_tier := 'gray'; v_mult := 0.15;
  ELSIF r < 0.69 THEN
    v_tier := 'blue'; v_mult := 0.45;
  ELSIF r < 0.90 THEN
    v_tier := 'purple'; v_mult := 1.15;
  ELSIF r < 0.975 THEN
    v_tier := 'pink'; v_mult := 2.00;
  ELSIF r < 0.997 THEN
    v_tier := 'red'; v_mult := 4.50;
  ELSE
    v_tier := 'gold'; v_mult := round((8.0 + random() * LEAST(7.0, GREATEST(1.0, v_max_m - 8.0)))::numeric, 2);
  END IF;

  v_val := round(v_cost * v_mult);
  RETURN jsonb_build_object('case_id', p_case_id, 'tier', v_tier, 'mult', v_mult, 'value', v_val);
END;
$$;

-- =========================================================
-- 3. NERF SLOTS JACKPOTS (CAPPED AT 5M / 25M + SLOWER GROWTH)
-- =========================================================
UPDATE public.app_settings
SET value = LEAST(COALESCE(NULLIF(value, '')::numeric, 100000), 25000000)::text
WHERE key IN ('global_jackpot', 'slot_pot_globalpot');

UPDATE public.app_settings
SET value = LEAST(COALESCE(NULLIF(value, '')::numeric, 50000), 5000000)::text
WHERE key LIKE 'slot_pot_%' AND key <> 'slot_pot_globalpot';

CREATE OR REPLACE FUNCTION public.trg_inc_jackpot_on_wager()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_diff numeric;
  v_add numeric;
  v_slot text;
  v_cur numeric;
BEGIN
  v_diff := COALESCE(NEW.wagered, 0) - COALESCE(OLD.wagered, 0);
  IF v_diff <= 0 THEN RETURN NEW; END IF;

  -- Slowed growth: 0.5% of wager, capped at 25M Global Pot / 5M Slot Pot
  v_add := GREATEST(1, round(v_diff * 0.005));

  SELECT COALESCE(NULLIF(value, '')::numeric, 100000) INTO v_cur
  FROM public.app_settings WHERE key = 'global_jackpot' LIMIT 1;
  v_cur := LEAST(25000000, COALESCE(v_cur, 100000) + v_add);

  INSERT INTO public.app_settings (key, value) VALUES ('global_jackpot', v_cur::text)
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

  INSERT INTO public.app_settings (key, value) VALUES ('slot_pot_globalpot', v_cur::text)
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

  v_slot := lower(COALESCE(NEW.last_game, ''));
  IF v_slot IN ('classic','fruit','volcano','mega','jackpot','scratch','cyber','pirate','egypt','space','billionaire','monopoly','emperor') THEN
    SELECT COALESCE(NULLIF(value, '')::numeric, 50000) INTO v_cur
    FROM public.app_settings WHERE key = 'slot_pot_' || v_slot LIMIT 1;
    v_cur := LEAST(5000000, COALESCE(v_cur, 50000) + v_add);

    INSERT INTO public.app_settings (key, value) VALUES ('slot_pot_' || v_slot, v_cur::text)
    ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
  END IF;

  RETURN NEW;
END;
$$;

-- =========================================================
-- 4. 2.0x COMEBACK MULTIPLIER (LOSS PITY -> RESET ON WIN)
-- =========================================================
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS comeback_mult numeric NOT NULL DEFAULT 1.00,
  ADD COLUMN IF NOT EXISTS comeback_avg_bet numeric NOT NULL DEFAULT 0;

DROP TRIGGER IF EXISTS trg_comeback_on_wins_feed ON public.wins_feed;
DROP FUNCTION IF EXISTS public.process_comeback_on_win_log();
CREATE OR REPLACE FUNCTION public.process_comeback_on_win_log()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_mult numeric;
  v_avg numeric;
  v_profit numeric;
  v_cap_profit numeric;
  v_bonus numeric := 0;
BEGIN
  IF NEW.user_id IS NULL OR COALESCE(NEW.bet, 0) < 100 THEN
    RETURN NEW;
  END IF;

  SELECT COALESCE(comeback_mult, 1.00), COALESCE(comeback_avg_bet, 0)
  INTO v_mult, v_avg
  FROM public.profiles WHERE id = NEW.user_id FOR UPDATE;

  IF NOT FOUND THEN RETURN NEW; END IF;

  IF COALESCE(NEW.payout, 0) < NEW.bet THEN
    -- Loss: +0.05x up to 2.00x, track average losing bet to block 1 FC -> huge bet abuse
    v_mult := LEAST(2.00, round((v_mult + 0.05)::numeric, 2));
    v_avg := CASE WHEN v_avg <= 0 THEN NEW.bet ELSE round(((v_avg * 0.7) + (NEW.bet * 0.3))::numeric, 0) END;
    UPDATE public.profiles
    SET comeback_mult = v_mult, comeback_avg_bet = v_avg
    WHERE id = NEW.user_id;
  ELSIF COALESCE(NEW.payout, 0) > NEW.bet AND v_mult > 1.00 THEN
    -- Win: pay bonus profit up to 5x average losing bet, then reset to 1.00x
    v_profit := NEW.payout - NEW.bet;
    v_cap_profit := LEAST(v_profit, GREATEST(NEW.bet, v_avg) * 5);
    v_bonus := GREATEST(0, round((v_cap_profit * (v_mult - 1.00))::numeric, 0));

    UPDATE public.profiles
    SET balance = balance + v_bonus,
        comeback_mult = 1.00,
        comeback_avg_bet = 0
    WHERE id = NEW.user_id;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_comeback_on_wins_feed
  AFTER INSERT ON public.wins_feed
  FOR EACH ROW
  EXECUTE FUNCTION public.process_comeback_on_win_log();

COMMIT;
