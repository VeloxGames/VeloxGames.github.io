-- ============================================================================
-- VELOX GAMBLING: MEGA FIX & BALANCE SQL
-- 1) Full Clean Wipe in admin_reset_all_profiles (Vaults, Cases, Luxury, Companies, Mining, Crypto, Loans, Comeback)
-- 2) Server-Side Lockdown Enforcement (unbreakable even via F12)
-- 3) Casual Fun Game Balance (48% win chance on all non-slot/non-crate games)
--
-- Run in Supabase Dashboard -> SQL Editor (after ALL_IN_ONE_UPDATE.sql)
-- ============================================================================

BEGIN;

-- =========================================================
-- 1. FULL CLEAN WIPE FOR HARD RESET (admin_reset_all_profiles)
-- =========================================================
DROP FUNCTION IF EXISTS public.admin_reset_all_profiles(numeric);
CREATE OR REPLACE FUNCTION public.admin_reset_all_profiles(start_balance numeric DEFAULT 25000)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_bal numeric := GREATEST(0, COALESCE(start_balance, 25000));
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

  -- Clear vault / vault_balance / tresor on profiles
  SELECT column_name INTO v_col FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name IN ('vault', 'vault_balance', 'tresor') LIMIT 1;
  IF v_col IS NOT NULL THEN
    EXECUTE format('UPDATE public.profiles SET %I = 0 WHERE role <> ''admin''', v_col);
  END IF;

  -- Clear luxury items (owned) on profiles
  SELECT data_type INTO v_col FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name = 'owned' LIMIT 1;
  IF v_col IS NOT NULL THEN
    IF v_col = 'jsonb' THEN
      UPDATE public.profiles SET owned = '[]'::jsonb WHERE role <> 'admin';
    ELSIF v_col = 'ARRAY' THEN
      UPDATE public.profiles SET owned = '{}' WHERE role <> 'admin';
    END IF;
  END IF;

  -- Wipe all economy/inventory/company/loan/crypto/mining tables (keeps accounts, passwords, chat)
  FOREACH v_tbl IN ARRAY ARRAY[
    'case_inv', 'user_cases', 'companies', 'company_shares', 'company_bonds',
    'company_offers', 'company_workers', 'mining_rigs', 'crypto_positions',
    'bank_loans', 'loans', 'p2p_pawn_loans', 'market_listings', 'case_battles'
  ]
  LOOP
    IF to_regclass('public.' || v_tbl) IS NOT NULL THEN
      EXECUTE format('DELETE FROM public.%I', v_tbl);
    END IF;
  END LOOP;

  IF to_regclass('public.chat') IS NOT NULL THEN
    INSERT INTO public.chat (channel, user_id, username, message)
    VALUES ('global', v_uid, '🔄 System', format('Hard Reset durchgeführt! Alle Spielerkonten wurden sauber auf %s FC zurückgesetzt.', v_bal));
  END IF;

  RETURN jsonb_build_object('ok', true, 'count', v_cnt, 'start_balance', v_bal);
END;
$$;
GRANT EXECUTE ON FUNCTION public.admin_reset_all_profiles(numeric) TO authenticated;

-- =========================================================
-- 2. UNBREAKABLE LOCKDOWN (ADMIN TOGGLE + DB ENFORCEMENT)
-- =========================================================
DROP FUNCTION IF EXISTS public.admin_toggle_lockdown(boolean, text);
CREATE OR REPLACE FUNCTION public.admin_toggle_lockdown(enable_ld boolean, reason_txt text DEFAULT '')
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  INSERT INTO public.app_settings (key, value) VALUES ('lockdown', CASE WHEN enable_ld THEN 'true' ELSE 'false' END)
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

  INSERT INTO public.app_settings (key, value) VALUES ('lockdown_reason', COALESCE(NULLIF(trim(reason_txt), ''), 'Wartungsarbeiten / Anti-Glitch Schutz aktiv.'))
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

  RETURN jsonb_build_object('ok', true, 'lockdown', enable_ld);
END;
$$;
GRANT EXECUTE ON FUNCTION public.admin_toggle_lockdown(boolean, text) TO authenticated;

DROP TRIGGER IF EXISTS trg_lockdown_wins_feed ON public.wins_feed;
DROP TRIGGER IF EXISTS trg_lockdown_case_battles ON public.case_battles;
DROP FUNCTION IF EXISTS public.enforce_server_lockdown();
CREATE OR REPLACE FUNCTION public.enforce_server_lockdown()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_ld text;
  v_uid uuid := auth.uid();
BEGIN
  SELECT value INTO v_ld FROM public.app_settings WHERE key = 'lockdown' LIMIT 1;
  IF lower(COALESCE(v_ld, 'false')) = 'true' THEN
    IF v_uid IS NULL OR NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = v_uid AND role = 'admin') THEN
      RAISE EXCEPTION '🚨 Server-Lockdown aktiv! Spiele sind vorübergehend gesperrt.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF to_regclass('public.wins_feed') IS NOT NULL THEN
    CREATE TRIGGER trg_lockdown_wins_feed
      BEFORE INSERT ON public.wins_feed FOR EACH ROW EXECUTE FUNCTION public.enforce_server_lockdown();
  END IF;
  IF to_regclass('public.case_battles') IS NOT NULL THEN
    CREATE TRIGGER trg_lockdown_case_battles
      BEFORE INSERT ON public.case_battles FOR EACH ROW EXECUTE FUNCTION public.enforce_server_lockdown();
  END IF;
END $$;

-- =========================================================
-- 3. CASUAL FUN BALANCE (48% WIN CHANCE ON ALL OTHER GAMES)
-- =========================================================
INSERT INTO public.app_settings (key, value) VALUES
  ('chance_crash', '48'),
  ('chance_mines', '48'),
  ('chance_towers', '48'),
  ('chance_plinko', '48'),
  ('chance_limbo', '48'),
  ('chance_deal', '48'),
  ('chance_blackjack', '48'),
  ('chance_roulette', '48'),
  ('chance_poker', '48'),
  ('chance_baccarat', '48'),
  ('chance_dragon', '48'),
  ('chance_war', '48'),
  ('chance_sicbo', '48'),
  ('chance_hilo', '48'),
  ('chance_penalty', '48'),
  ('chance_coinflip', '48'),
  ('chance_dice', '48'),
  ('chance_cyberrace', '48'),
  ('chance_horses', '48'),
  ('chance_bomb', '48'),
  ('chance_darts', '48'),
  ('chance_wheel', '48'),
  ('chance_keno', '48'),
  ('chance_lucky7', '48'),
  ('chance_doors', '48'),
  ('chance_number', '48'),
  ('chance_rps', '48'),
  ('chance_double', '48'),
  ('chance_allin', '48')
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

COMMIT;
