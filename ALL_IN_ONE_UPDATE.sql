-- ============================================================================
-- VELOX GAMBLING: ALL-IN-ONE UPDATE SQL
-- Combines:
--   1) Remove Device & IP registration limits + fix admin_delete cleanup
--   2) Remove Player Stocks completely from DB
--   3) Fresh Economy Reset (25,000 FC + Vaults cleared to 0)
--   4) New Economy Balance (25k start, 5k daily, 1k hourly, 10M max bet, no payout cap)
--   5) send_coins: 10% tax, no amount cap, 60s cooldown
--   6) Balance Slots (42% win chance, 5M/25M jackpot caps, 0.5% growth) & Crates/Case Battles (~92% RTP)
--   7) 2.0x Comeback Multiplier (losses build +0.05x up to 2.00x, paid & reset on win)
--
-- Run this ONE file in Supabase Dashboard -> SQL Editor
-- ============================================================================

BEGIN;

-- =========================================================
-- 1. REMOVE DEVICE & IP LIMITS + CLEAN ADMIN_DELETE
-- =========================================================
DROP TRIGGER IF EXISTS trg_enforce_auth_user_ip_limit ON auth.users;
DROP FUNCTION IF EXISTS public.enforce_auth_user_ip_limit();

DROP FUNCTION IF EXISTS public.check_reg_eligibility(text, text);
CREATE OR REPLACE FUNCTION public.check_reg_eligibility(dev_id text DEFAULT '', p_canon_email text DEFAULT '')
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN;
END;
$$;
GRANT EXECUTE ON FUNCTION public.check_reg_eligibility(text, text) TO anon, authenticated;

-- Clean up any orphaned locks / auth users without profiles
DELETE FROM public.device_registrations d
WHERE d.user_id IS NULL OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = d.user_id);

DELETE FROM public.ip_registrations i
WHERE i.user_id IS NULL OR NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = i.user_id);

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

-- =========================================================
-- 2. REMOVE PLAYER STOCKS COMPLETELY FROM DB
-- =========================================================
DO $$
DECLARE
  r record;
  v_tbl text;
BEGIN
  FOR r IN
    SELECT oid::regprocedure AS sig
    FROM pg_proc
    WHERE pronamespace = 'public'::regnamespace
      AND proname IN ('stocks_buy', 'stocks_sell', 'stocks_market', 'stocks_list')
  LOOP
    EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated', r.sig);
  END LOOP;

  FOR v_tbl IN
    SELECT table_name FROM information_schema.tables
    WHERE table_schema = 'public'
      AND table_name IN ('player_stocks', 'stock_holdings', 'user_stocks', 'stocks_holdings', 'stocks')
  LOOP
    EXECUTE format('DELETE FROM public.%I', v_tbl);
  END LOOP;
END $$;

-- =========================================================
-- 3. 2.0x COMEBACK MULTIPLIER COLUMNS & TRIGGER
-- =========================================================
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS comeback_mult numeric NOT NULL DEFAULT 1.00,
  ADD COLUMN IF NOT EXISTS comeback_avg_bet numeric NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS last_send_coins_at timestamptz,
  ADD COLUMN IF NOT EXISTS last_daily_at timestamptz,
  ADD COLUMN IF NOT EXISTS daily_streak int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS last_hourly_drop_at timestamptz;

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
    v_mult := LEAST(2.00, round((v_mult + 0.05)::numeric, 2));
    v_avg := CASE WHEN v_avg <= 0 THEN NEW.bet ELSE round(((v_avg * 0.7) + (NEW.bet * 0.3))::numeric, 0) END;
    UPDATE public.profiles
    SET comeback_mult = v_mult, comeback_avg_bet = v_avg
    WHERE id = NEW.user_id;
  ELSIF COALESCE(NEW.payout, 0) > NEW.bet AND v_mult > 1.00 THEN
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

-- =========================================================
-- 4. FRESH ECONOMY RESET (25,000 FC + CLEAR VAULTS)
-- =========================================================
UPDATE public.profiles
SET balance = 25000,
    wagered = 0,
    comeback_mult = 1.00,
    comeback_avg_bet = 0
WHERE role <> 'admin';

DO $$
DECLARE
  v_col text;
BEGIN
  SELECT column_name INTO v_col FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name IN ('vault', 'vault_balance', 'tresor') LIMIT 1;
  IF v_col IS NOT NULL THEN
    EXECUTE format('UPDATE public.profiles SET %I = 0 WHERE role <> ''admin''', v_col);
  END IF;
END $$;

-- =========================================================
-- 5. BALANCE SLOTS, CRATES, JACKPOTS & ECONOMY SETTINGS
-- =========================================================
INSERT INTO public.app_settings (key, value) VALUES
  ('start_balance', '25000'),
  ('daily_reward', '5000'),
  ('hourly_drop_amount', '1000'),
  ('max_bet_limit', '10000000'),
  ('global_win_chance', '42'),
  ('chance_cases', '38'),
  ('chance_slot_classic', '42'),
  ('chance_slot_fruit', '42'),
  ('chance_slot_volcano', '42'),
  ('chance_slot_mega', '42'),
  ('chance_slot_jackpot', '38'),
  ('chance_slot_scratch', '42'),
  ('chance_slot_cyber', '42'),
  ('chance_slot_pirate', '42'),
  ('chance_slot_egypt', '42'),
  ('chance_slot_space', '42'),
  ('chance_slot_billionaire', '40'),
  ('chance_slot_monopoly', '40'),
  ('chance_slot_emperor', '40'),
  ('chance_slot_globalpot', '36')
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- Cap Slot & Global Jackpots (5M / 25M) + slow growth to 0.5%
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

-- Balance Case Battles (~92% RTP)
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
-- 6. SEND_COINS (10% TAX, NO CAP, 60s COOLDOWN) & REWARDS
-- =========================================================
DROP FUNCTION IF EXISTS public.send_coins(text, numeric);
CREATE OR REPLACE FUNCTION public.send_coins(to_user text, amount numeric)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_sender public.profiles%ROWTYPE;
  v_recv public.profiles%ROWTYPE;
  v_amt numeric := floor(COALESCE(amount, 0));
  v_tax numeric;
  v_net numeric;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Nicht eingeloggt'; END IF;
  IF v_amt < 10 THEN RAISE EXCEPTION 'Mindestbetrag zum Senden: 10 FC'; END IF;

  SELECT * INTO v_sender FROM public.profiles WHERE id = v_uid FOR UPDATE;
  IF v_sender.banned THEN RAISE EXCEPTION 'Account gesperrt'; END IF;

  IF v_sender.last_send_coins_at IS NOT NULL AND v_sender.last_send_coins_at > now() - interval '60 seconds' THEN
    RAISE EXCEPTION 'Cooldown aktiv! Bitte warte % Sekunden.', ceil(extract(epoch FROM (v_sender.last_send_coins_at + interval '60 seconds' - now())));
  END IF;

  IF v_sender.balance < v_amt THEN RAISE EXCEPTION 'Nicht genug Coins!'; END IF;

  SELECT * INTO v_recv FROM public.profiles WHERE lower(username) = lower(trim(to_user)) FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Empfänger nicht gefunden!'; END IF;
  IF v_recv.id = v_uid THEN RAISE EXCEPTION 'Du kannst dir nicht selbst Coins senden!'; END IF;
  IF v_recv.banned THEN RAISE EXCEPTION 'Empfänger ist gesperrt!'; END IF;

  v_tax := floor(v_amt * 0.10);
  v_net := v_amt - v_tax;

  UPDATE public.profiles
  SET balance = balance - v_amt,
      last_send_coins_at = now()
  WHERE id = v_uid
  RETURNING balance INTO v_sender.balance;

  UPDATE public.profiles
  SET balance = balance + v_net
  WHERE id = v_recv.id;

  IF to_regclass('public.chat') IS NOT NULL THEN
    BEGIN
      INSERT INTO public.chat (chan, user_id, username, m)
      VALUES ('global', v_uid, '💸 Transfer', format('%s sandte %s FC an %s (10%% Steuer)', v_sender.username, v_net, v_recv.username));
    EXCEPTION WHEN OTHERS THEN
      NULL;
    END;
  END IF;

  RETURN jsonb_build_object('balance', v_sender.balance, 'sent', v_amt, 'received', v_net, 'tax', v_tax);
END;
$$;

DROP FUNCTION IF EXISTS public.claim_daily();
CREATE OR REPLACE FUNCTION public.claim_daily()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_p public.profiles%ROWTYPE;
  v_reward numeric := 5000;
  v_streak int;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Nicht eingeloggt'; END IF;
  SELECT * INTO v_p FROM public.profiles WHERE id = v_uid FOR UPDATE;
  IF v_p.banned THEN RAISE EXCEPTION 'Account gesperrt'; END IF;

  IF v_p.last_daily_at IS NOT NULL AND v_p.last_daily_at > now() - interval '24 hours' THEN
    RAISE EXCEPTION 'Daily bereits abgeholt! Nächster in %h.', ceil(extract(epoch FROM (v_p.last_daily_at + interval '24 hours' - now())) / 3600);
  END IF;

  v_streak := CASE
    WHEN v_p.last_daily_at IS NOT NULL AND v_p.last_daily_at > now() - interval '48 hours' THEN COALESCE(v_p.daily_streak, 0) + 1
    ELSE 1
  END;

  UPDATE public.profiles
  SET balance = balance + v_reward,
      last_daily_at = now(),
      daily_streak = v_streak
  WHERE id = v_uid
  RETURNING balance INTO v_p.balance;

  RETURN jsonb_build_object('balance', v_p.balance, 'reward', v_reward, 'streak', v_streak);
END;
$$;

DROP FUNCTION IF EXISTS public.claim_hourly_drop();
CREATE OR REPLACE FUNCTION public.claim_hourly_drop()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_p public.profiles%ROWTYPE;
  v_reward numeric := 1000;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Nicht eingeloggt'; END IF;
  SELECT * INTO v_p FROM public.profiles WHERE id = v_uid FOR UPDATE;
  IF v_p.banned THEN RAISE EXCEPTION 'Account gesperrt'; END IF;

  IF v_p.last_hourly_drop_at IS NOT NULL AND v_p.last_hourly_drop_at > now() - interval '1 hour' THEN
    RAISE EXCEPTION 'Stündlicher Drop noch im Cooldown (%m verbleibend).', ceil(extract(epoch FROM (v_p.last_hourly_drop_at + interval '1 hour' - now())) / 60);
  END IF;

  UPDATE public.profiles
  SET balance = balance + v_reward,
      last_hourly_drop_at = now()
  WHERE id = v_uid
  RETURNING balance INTO v_p.balance;

  RETURN jsonb_build_object('balance', v_p.balance, 'reward', v_reward);
END;
$$;

GRANT EXECUTE ON FUNCTION public.send_coins(text, numeric) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_daily() TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_hourly_drop() TO authenticated;

COMMIT;
