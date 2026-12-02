-- Velox Gambling: New Economy Balance + Player Stocks Removal + Fresh Reset
-- Run in Supabase Dashboard -> SQL Editor

BEGIN;

-- =========================================================
-- 1. REMOVE PLAYER STOCKS COMPLETELY FROM DB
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
-- 2. FRESH ECONOMY RESET (25,000 FC + CLEAR VAULTS)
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
-- 3. NEW ECONOMY SETTINGS (25K START, 5K DAILY, 1K HOURLY, 10M MAX BET, NO PAYOUT CAP)
-- =========================================================
INSERT INTO public.app_settings (key, value) VALUES
  ('start_balance', '25000'),
  ('daily_reward', '5000'),
  ('hourly_drop_amount', '1000'),
  ('max_bet_limit', '10000000')
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- =========================================================
-- 4. SEND_COINS: 10% TAX, NO AMOUNT CAP, 60s COOLDOWN
-- =========================================================
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS last_send_coins_at timestamptz,
  ADD COLUMN IF NOT EXISTS last_daily_at timestamptz,
  ADD COLUMN IF NOT EXISTS daily_streak int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS last_hourly_drop_at timestamptz;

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
    INSERT INTO public.chat (channel, user_id, username, message)
    VALUES ('global', v_uid, '💸 Transfer', format('%s sandte %s FC an %s (10%% Steuer)', v_sender.username, v_net, v_recv.username));
  END IF;

  RETURN jsonb_build_object('balance', v_sender.balance, 'sent', v_amt, 'received', v_net, 'tax', v_tax);
END;
$$;

-- =========================================================
-- 5. CLAIM_DAILY (5,000 FC) & CLAIM_HOURLY_DROP (1,000 FC)
-- =========================================================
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
