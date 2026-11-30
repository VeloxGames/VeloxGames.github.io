-- Future Gambling: Unified Pot System (10% of ALL Wins + 1% of Bets) + Admin & Slot Menu Sync
-- Run this in Supabase Dashboard -> SQL Editor

BEGIN;

-- 1. Seed / Restore ALL 14 Slot Pots & Global Jackpot with exact default values
INSERT INTO public.app_settings (key, value) VALUES
  ('global_jackpot', '100000'),
  ('slot_pot_globalpot', '100000'),
  ('slot_pot_classic', '15000'),
  ('slot_pot_fruit', '35000'),
  ('slot_pot_volcano', '75000'),
  ('slot_pot_mega', '150000'),
  ('slot_pot_jackpot', '500000'),
  ('slot_pot_scratch', '25000'),
  ('slot_pot_cyber', '45000'),
  ('slot_pot_pirate', '90000'),
  ('slot_pot_egypt', '60000'),
  ('slot_pot_space', '250000'),
  ('slot_pot_billionaire', '5000000'),
  ('slot_pot_monopoly', '15000000'),
  ('slot_pot_emperor', '50000000')
ON CONFLICT (key) DO UPDATE SET value = GREATEST(COALESCE(NULLIF(public.app_settings.value, '')::numeric, 0), EXCLUDED.value::numeric)::text;

-- 2. Unified get_global_jackpot()
CREATE OR REPLACE FUNCTION public.get_global_jackpot()
RETURNS numeric
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT COALESCE((SELECT NULLIF(value, '')::numeric FROM public.app_settings WHERE key = 'global_jackpot' LIMIT 1), 100000);
$$;

-- 3. Unified get_slot_jackpots() reading directly from app_settings
CREATE OR REPLACE FUNCTION public.get_slot_jackpots()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
AS $$
DECLARE
  res jsonb := '{}'::jsonb;
  r record;
BEGIN
  FOR r IN
    SELECT key, value FROM public.app_settings
    WHERE key LIKE 'slot_pot_%' OR key IN ('global_jackpot', 'hot_pot_threshold')
  LOOP
    IF r.key = 'global_jackpot' THEN
      res := jsonb_set(res, '{globalpot}', to_jsonb(COALESCE(NULLIF(r.value, '')::numeric, 100000)));
    ELSIF r.key = 'hot_pot_threshold' THEN
      res := jsonb_set(res, '{hot_pot_threshold}', to_jsonb(COALESCE(NULLIF(r.value, '')::numeric, 500000000)));
    ELSE
      res := jsonb_set(res, ARRAY[replace(r.key, 'slot_pot_', '')], to_jsonb(COALESCE(NULLIF(r.value, '')::numeric, 15000)));
    END IF;
  END LOOP;
  RETURN res;
END;
$$;

-- 4. Unified Admin Set & Reset Global Jackpot (keeps global_jackpot & slot_pot_globalpot in sync)
CREATE OR REPLACE FUNCTION public.admin_set_global_jackpot(new_pool numeric)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_pool numeric := GREATEST(0, COALESCE(FLOOR(new_pool), 0));
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
    RAISE EXCEPTION 'Admin only';
  END IF;
  INSERT INTO public.app_settings (key, value) VALUES ('global_jackpot', v_pool::text)
  ON CONFLICT (key) DO UPDATE SET value = v_pool::text;
  INSERT INTO public.app_settings (key, value) VALUES ('slot_pot_globalpot', v_pool::text)
  ON CONFLICT (key) DO UPDATE SET value = v_pool::text;
  RETURN jsonb_build_object('pool', v_pool);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_reset_global_jackpot(seed_amount numeric DEFAULT 100000)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_pool numeric := GREATEST(0, COALESCE(FLOOR(seed_amount), 100000));
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
    RAISE EXCEPTION 'Admin only';
  END IF;
  INSERT INTO public.app_settings (key, value) VALUES ('global_jackpot', v_pool::text)
  ON CONFLICT (key) DO UPDATE SET value = v_pool::text;
  INSERT INTO public.app_settings (key, value) VALUES ('slot_pot_globalpot', v_pool::text)
  ON CONFLICT (key) DO UPDATE SET value = v_pool::text;
  RETURN jsonb_build_object('pool', v_pool);
END;
$$;

-- 5. Auto-increment Pots on EVERY wager: 10% of ALL wins + 1% of bets (min 1 FC)
CREATE OR REPLACE FUNCTION public.trg_inc_jackpot_on_wager()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_diff numeric;
  v_win numeric;
  v_add numeric;
  v_slot text;
BEGIN
  v_diff := COALESCE(NEW.wagered, 0) - COALESCE(OLD.wagered, 0);
  IF v_diff <= 0 THEN
    RETURN NEW;
  END IF;

  -- Payout = (new_balance - old_balance) + wagered_diff
  v_win := GREATEST(0, (COALESCE(NEW.balance, 0) - COALESCE(OLD.balance, 0)) + v_diff);
  v_add := GREATEST(1, FLOOR(v_win * 0.10) + FLOOR(v_diff * 0.01));

  INSERT INTO public.app_settings (key, value)
  VALUES ('global_jackpot', (100000 + v_add)::text)
  ON CONFLICT (key) DO UPDATE
  SET value = (COALESCE(NULLIF(public.app_settings.value, '')::numeric, 100000) + v_add)::text;

  INSERT INTO public.app_settings (key, value)
  VALUES ('slot_pot_globalpot', (100000 + v_add)::text)
  ON CONFLICT (key) DO UPDATE
  SET value = (COALESCE(NULLIF(public.app_settings.value, '')::numeric, 100000) + v_add)::text;

  v_slot := replace(replace(COALESCE(NEW.last_game, ''), 'slot:', ''), 'slot_', '');
  IF v_slot IN ('classic','fruit','volcano','mega','jackpot','scratch','cyber','pirate','egypt','space','billionaire','monopoly','emperor') THEN
    INSERT INTO public.app_settings (key, value)
    VALUES ('slot_pot_' || v_slot, (15000 + v_add)::text)
    ON CONFLICT (key) DO UPDATE
    SET value = (COALESCE(NULLIF(public.app_settings.value, '')::numeric, 15000) + v_add)::text;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS inc_global_jackpot_on_wager ON public.profiles;
CREATE TRIGGER inc_global_jackpot_on_wager
  AFTER UPDATE OF wagered ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.trg_inc_jackpot_on_wager();

-- 6. Permissions
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_global_jackpot() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_slot_jackpots() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_global_jackpot(numeric) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_reset_global_jackpot(numeric) TO authenticated;

COMMIT;
