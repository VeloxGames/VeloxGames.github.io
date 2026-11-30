-- Future Gambling: Fix ALL 14 Slot Pots + Global Jackpot (Trigger on profiles.wagered)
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

-- 2. Ensure get_global_jackpot() always returns numeric value
CREATE OR REPLACE FUNCTION public.get_global_jackpot()
RETURNS numeric
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT COALESCE((SELECT NULLIF(value, '')::numeric FROM public.app_settings WHERE key = 'global_jackpot' LIMIT 1), 100000);
$$;

-- 3. Auto-increment Global Jackpot AND corresponding Slot Pot whenever ANY player wagers
CREATE OR REPLACE FUNCTION public.trg_inc_jackpot_on_wager()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_diff numeric;
  v_add numeric;
  v_slot text;
BEGIN
  v_diff := COALESCE(NEW.wagered, 0) - COALESCE(OLD.wagered, 0);
  IF v_diff <= 0 THEN
    RETURN NEW;
  END IF;

  v_add := GREATEST(1, FLOOR(v_diff * 0.01));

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

-- 4. Grant execute permissions on public RPCs to authenticated & anon roles
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_global_jackpot() TO anon, authenticated;

COMMIT;
