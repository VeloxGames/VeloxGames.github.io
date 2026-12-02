-- ============================================================================
-- VELOX GAMBLING: GRAND OVERHAUL SQL
--   1) Grand Reset: Everyone starts with 10,000,000 FC (full clean item/vault/company wipe)
--   2) No Bet / Wagered / Money Limits
--   3) High-Win Fun Chances (62% across games, 58% Cases, boosted Case Battles)
--   4) Truly Random 50/50 Crypto Leverage Tick (unbiased Long vs Short)
--   5) +1,000,000 FC Free Refill whenever balance < 1,000 FC (claim_broke_million)
--
-- Run in Supabase Dashboard -> SQL Editor
-- ============================================================================

BEGIN;

-- =========================================================
-- 1. GRAND RESET TO 10,000,000 FC + FULL CLEAN WIPE
-- =========================================================
UPDATE public.profiles
SET balance = 10000000,
    wagered = 0,
    last_payout = 0,
    rig_mode = 'default',
    custom_payout_mult = 1.0,
    comeback_mult = 1.00,
    comeback_avg_bet = 0
WHERE role <> 'admin';

DO $$
DECLARE
  v_col text;
  v_tbl text;
BEGIN
  SELECT column_name INTO v_col FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name IN ('vault', 'vault_balance', 'tresor') LIMIT 1;
  IF v_col IS NOT NULL THEN
    EXECUTE format('UPDATE public.profiles SET %I = 0 WHERE role <> ''admin''', v_col);
  END IF;

  SELECT data_type INTO v_col FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name = 'owned' LIMIT 1;
  IF v_col IS NOT NULL THEN
    IF v_col = 'jsonb' THEN
      UPDATE public.profiles SET owned = '[]'::jsonb WHERE role <> 'admin';
    ELSIF v_col = 'ARRAY' THEN
      UPDATE public.profiles SET owned = '{}' WHERE role <> 'admin';
    END IF;
  END IF;

  FOREACH v_tbl IN ARRAY ARRAY[
    'case_inv', 'user_cases',
    'company_shares', 'company_bonds', 'company_offers', 'company_workers', 'companies',
    'mining_rigs', 'crypto_positions',
    'p2p_pawn_loans', 'bank_loans', 'loans',
    'market_listings', 'case_battles'
  ]
  LOOP
    IF to_regclass('public.' || v_tbl) IS NOT NULL THEN
      BEGIN
        EXECUTE format('DELETE FROM public.%I WHERE true', v_tbl);
      EXCEPTION WHEN OTHERS THEN
        NULL;
      END;
    END IF;
  END LOOP;
END $$;

-- Default admin_reset_all_profiles to 10,000,000 FC
DROP FUNCTION IF EXISTS public.admin_reset_all_profiles(numeric);
CREATE OR REPLACE FUNCTION public.admin_reset_all_profiles(start_balance numeric DEFAULT 10000000)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_bal numeric := GREATEST(0, COALESCE(start_balance, 10000000));
  v_cnt int := 0;
  v_col text;
  v_tbl text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = v_uid AND role = 'admin') THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  UPDATE public.profiles
  SET balance = v_bal,
      wagered = 0,
      last_payout = 0,
      rig_mode = 'default',
      custom_payout_mult = 1.0,
      comeback_mult = 1.00,
      comeback_avg_bet = 0
  WHERE role <> 'admin';
  GET DIAGNOSTICS v_cnt = ROW_COUNT;

  SELECT column_name INTO v_col FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name IN ('vault', 'vault_balance', 'tresor') LIMIT 1;
  IF v_col IS NOT NULL THEN
    EXECUTE format('UPDATE public.profiles SET %I = 0 WHERE role <> ''admin''', v_col);
  END IF;

  SELECT data_type INTO v_col FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name = 'owned' LIMIT 1;
  IF v_col IS NOT NULL THEN
    IF v_col = 'jsonb' THEN
      UPDATE public.profiles SET owned = '[]'::jsonb WHERE role <> 'admin';
    ELSIF v_col = 'ARRAY' THEN
      UPDATE public.profiles SET owned = '{}' WHERE role <> 'admin';
    END IF;
  END IF;

  FOREACH v_tbl IN ARRAY ARRAY[
    'case_inv', 'user_cases',
    'company_shares', 'company_bonds', 'company_offers', 'company_workers', 'companies',
    'mining_rigs', 'crypto_positions',
    'p2p_pawn_loans', 'bank_loans', 'loans',
    'market_listings', 'case_battles'
  ]
  LOOP
    IF to_regclass('public.' || v_tbl) IS NOT NULL THEN
      BEGIN
        EXECUTE format('DELETE FROM public.%I WHERE true', v_tbl);
      EXCEPTION WHEN OTHERS THEN
        NULL;
      END;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('ok', true, 'count', v_cnt, 'start_balance', v_bal);
END;
$$;
GRANT EXECUTE ON FUNCTION public.admin_reset_all_profiles(numeric) TO authenticated;

-- =========================================================
-- 2. NO BET / MONEY LIMITS + HIGH-WIN FUN CHANCES (62%)
-- =========================================================
INSERT INTO public.app_settings (key, value) VALUES
  ('start_balance', '10000000'),
  ('max_bet_limit', '999999999999'),
  ('global_win_chance', '62'),
  ('chance_cases', '58'),
  ('chance_slot_classic', '62'),
  ('chance_slot_fruit', '62'),
  ('chance_slot_volcano', '62'),
  ('chance_slot_mega', '62'),
  ('chance_slot_jackpot', '58'),
  ('chance_slot_scratch', '62'),
  ('chance_slot_cyber', '62'),
  ('chance_slot_pirate', '62'),
  ('chance_slot_egypt', '62'),
  ('chance_slot_space', '62'),
  ('chance_slot_billionaire', '60'),
  ('chance_slot_monopoly', '60'),
  ('chance_slot_emperor', '60'),
  ('chance_slot_globalpot', '58'),
  ('chance_crash', '62'),
  ('chance_mines', '62'),
  ('chance_towers', '62'),
  ('chance_plinko', '62'),
  ('chance_limbo', '62'),
  ('chance_deal', '62'),
  ('chance_blackjack', '62'),
  ('chance_roulette', '62'),
  ('chance_poker', '62'),
  ('chance_baccarat', '62'),
  ('chance_dragon', '62'),
  ('chance_war', '62'),
  ('chance_sicbo', '62'),
  ('chance_hilo', '62'),
  ('chance_penalty', '62'),
  ('chance_coinflip', '62'),
  ('chance_dice', '62'),
  ('chance_cyberrace', '62'),
  ('chance_horses', '62'),
  ('chance_bomb', '62'),
  ('chance_darts', '62'),
  ('chance_wheel', '62'),
  ('chance_keno', '62'),
  ('chance_lucky7', '62'),
  ('chance_doors', '62'),
  ('chance_number', '62'),
  ('chance_rps', '62'),
  ('chance_double', '62'),
  ('chance_allin', '62')
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- Boost Case Battles drop table for fun high-win feeling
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

  IF r < 0.18 THEN
    v_tier := 'gray'; v_mult := 0.30;
  ELSIF r < 0.43 THEN
    v_tier := 'blue'; v_mult := 0.75;
  ELSIF r < 0.75 THEN
    v_tier := 'purple'; v_mult := 1.40;
  ELSIF r < 0.91 THEN
    v_tier := 'pink'; v_mult := 2.50;
  ELSIF r < 0.98 THEN
    v_tier := 'red'; v_mult := 5.50;
  ELSE
    v_tier := 'gold'; v_mult := round((10.0 + random() * LEAST(10.0, GREATEST(2.0, v_max_m - 10.0)))::numeric, 2);
  END IF;

  v_val := round(v_cost * v_mult);
  RETURN jsonb_build_object('case_id', p_case_id, 'tier', v_tier, 'mult', v_mult, 'value', v_val);
END;
$$;

-- =========================================================
-- 3. TRULY RANDOM 50/50 CRYPTO LEVERAGE TICK
-- =========================================================
DO $$
BEGIN
  IF to_regclass('public.crypto_positions') IS NOT NULL THEN
    DROP FUNCTION IF EXISTS public.crypto_trade_tick(bigint);
    EXECUTE $fn$
      CREATE OR REPLACE FUNCTION public.crypto_trade_tick(pos_id bigint)
      RETURNS jsonb
      LANGUAGE plpgsql
      SECURITY DEFINER
      AS $body$
      DECLARE
        v_uid uuid := auth.uid();
        v_pos record;
        v_step numeric;
        v_new_mult numeric;
        v_bal numeric;
      BEGIN
        IF v_uid IS NULL THEN RAISE EXCEPTION 'Nicht eingeloggt'; END IF;
        SELECT * INTO v_pos FROM public.crypto_positions WHERE id = pos_id AND user_id = v_uid FOR UPDATE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Position nicht gefunden'; END IF;
        IF v_pos.status <> 'open' THEN
          SELECT balance INTO v_bal FROM public.profiles WHERE id = v_uid;
          RETURN jsonb_build_object('status', v_pos.status, 'cur_mult', v_pos.cur_mult, 'balance', v_bal);
        END IF;

        -- Truly unbiased 50/50 random move independent of Long/Short direction
        v_step := (random() - 0.5) * 0.08 * LEAST(15, GREATEST(2, COALESCE(v_pos.leverage, 10)));
        v_new_mult := round((COALESCE(v_pos.cur_mult, 1.0) + v_step)::numeric, 4);

        IF v_new_mult <= 0.05 THEN
          UPDATE public.crypto_positions SET status = 'liquidated', cur_mult = 0 WHERE id = pos_id;
          SELECT balance INTO v_bal FROM public.profiles WHERE id = v_uid;
          RETURN jsonb_build_object('status', 'liquidated', 'cur_mult', 0, 'balance', v_bal);
        END IF;

        UPDATE public.crypto_positions SET cur_mult = v_new_mult WHERE id = pos_id;
        RETURN jsonb_build_object('status', 'open', 'cur_mult', v_new_mult);
      END;
      $body$;
    $fn$;
    GRANT EXECUTE ON FUNCTION public.crypto_trade_tick(bigint) TO authenticated;
  END IF;
END $$;

-- =========================================================
-- 4. BROKE +1,000,000 FC FREE REFILL (WHEN BALANCE < 1,000)
-- =========================================================
DROP FUNCTION IF EXISTS public.claim_broke_million();
CREATE OR REPLACE FUNCTION public.claim_broke_million()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_p public.profiles%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Nicht eingeloggt'; END IF;
  SELECT * INTO v_p FROM public.profiles WHERE id = v_uid FOR UPDATE;
  IF v_p.banned THEN RAISE EXCEPTION 'Account gesperrt'; END IF;
  IF COALESCE(v_p.balance, 0) >= 1000 THEN
    RAISE EXCEPTION 'Du hast noch genug Coins! Nur verfügbar unter 1.000 FC.';
  END IF;

  UPDATE public.profiles
  SET balance = balance + 1000000
  WHERE id = v_uid
  RETURNING balance INTO v_p.balance;

  RETURN jsonb_build_object('balance', v_p.balance, 'added', 1000000);
END;
$$;
GRANT EXECUTE ON FUNCTION public.claim_broke_million() TO authenticated;

COMMIT;
