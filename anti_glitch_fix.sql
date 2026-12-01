-- Velox Gambling: Emergency Economy Audit & Anti-Glitch Reset
-- Run in Supabase Dashboard -> SQL Editor

-- 1. AUDIT: See who has the most money vs how much they actually wagered
SELECT username, balance, wagered, role, banned, created_at
FROM public.profiles
ORDER BY balance DESC
LIMIT 30;

-- 2. OPTIONAL: Cap/Reset everyone's balance back to 10,000 FC (uncomment to run)
-- UPDATE public.profiles SET balance = 10000 WHERE role <> 'admin';
-- UPDATE public.app_settings SET value = '100000' WHERE key IN ('global_jackpot', 'slot_pot_globalpot');

-- 3. RECOMMENDED: Set a server-side max bet limit (e.g. 100,000 FC) & enable Anti-Bot
INSERT INTO public.app_settings (key, value) VALUES
  ('anti_bot_enabled', 'true'),
  ('max_bet_limit', '100000')
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
