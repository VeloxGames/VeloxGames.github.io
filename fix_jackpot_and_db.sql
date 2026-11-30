-- Future Gambling: Fix ALL 14 Slot Pots + Global Jackpot + Database Permissions
-- Run this in Supabase Dashboard -> SQL Editor

BEGIN;

-- 1. Seed / Restore ALL 14 Slot Pots & Global Jackpot with their proper values
INSERT INTO public.app_settings (key, value) VALUES
  ('global_jackpot', '100000'),
  ('slot_pot_globalpot', '100000'),
  ('slot_pot_classic', '15000'),
  ('slot_pot_fruit', '15000'),
  ('slot_pot_volcano', '25000'),
  ('slot_pot_mega', '50000'),
  ('slot_pot_jackpot', '25000'),
  ('slot_pot_scratch', '15000'),
  ('slot_pot_cyber', '20000'),
  ('slot_pot_pirate', '30000'),
  ('slot_pot_egypt', '20000'),
  ('slot_pot_space', '50000'),
  ('slot_pot_billionaire', '5000000'),
  ('slot_pot_monopoly', '15000000'),
  ('slot_pot_emperor', '50000000')
ON CONFLICT (key) DO UPDATE SET value = GREATEST(COALESCE(NULLIF(public.app_settings.value, '')::numeric, 0), EXCLUDED.value::numeric)::text;

-- 2. Ensure get_global_jackpot() always returns numeric value
CREATE OR REPLACE FUNCTION public.get_global_jackpot()
RETURNS numeric
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT COALESCE((SELECT NULLIF(value, '')::numeric FROM public.app_settings WHERE key = 'global_jackpot' LIMIT 1), 100000);
$$;

-- 3. Auto-increment Global Jackpot AND corresponding Slot Pot (+1% of every bet, min 1 FC)
CREATE OR REPLACE FUNCTION public.trg_inc_global_jackpot()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_add numeric;
  v_slot text;
BEGIN
  v_add := GREATEST(1, FLOOR(COALESCE(NEW.bet, 0) * 0.01));

  INSERT INTO public.app_settings (key, value)
  VALUES ('global_jackpot', (100000 + v_add)::text)
  ON CONFLICT (key) DO UPDATE
  SET value = (COALESCE(NULLIF(public.app_settings.value, '')::numeric, 100000) + v_add)::text;

  IF COALESCE(NEW.game, '') LIKE 'slot_%' THEN
    v_slot := replace(NEW.game, 'slot_', '');
    INSERT INTO public.app_settings (key, value)
    VALUES ('slot_pot_' || v_slot, (15000 + v_add)::text)
    ON CONFLICT (key) DO UPDATE
    SET value = (COALESCE(NULLIF(public.app_settings.value, '')::numeric, 15000) + v_add)::text;
  END IF;
  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'bets') THEN
    DROP TRIGGER IF EXISTS inc_global_jackpot_on_bet ON public.bets;
    CREATE TRIGGER inc_global_jackpot_on_bet
      AFTER INSERT ON public.bets
      FOR EACH ROW
      EXECUTE FUNCTION public.trg_inc_global_jackpot();
  END IF;
END $$;

-- 4. Grant execute permissions on public RPCs to authenticated & anon roles
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_global_jackpot() TO anon, authenticated;

COMMIT;
